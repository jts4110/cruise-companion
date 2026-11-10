//
//  PortDetailViewModel.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/27/26.
//

import SwiftUI
import MapKit

struct PortDetailView: View {
    let initialPort: Port
    let portsViewModel: PortsViewModel

    @State private var viewModel = PortDetailViewModel()
    @State private var excursionsViewModel: ExcursionsViewModel
    @State private var showEdit = false
    @State private var showAddExcursion = false

    init(port: Port, portsViewModel: PortsViewModel) {
        self.initialPort = port
        self.portsViewModel = portsViewModel
        _excursionsViewModel = State(initialValue: ExcursionsViewModel(port: port))
    }

    // The latest copy of this port, so an edit shows up right away
    private var port: Port {
        portsViewModel.ports.first { $0.id == initialPort.id } ?? initialPort
    }

    private var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: port.latitude, longitude: port.longitude)
    }

    private var currencyCode: String {
        Locale.current.currency?.identifier ?? "USD"
    }

    var body: some View {
        List {
            Section {
                Map(initialPosition: .region(MKCoordinateRegion(
                    center: coordinate,
                    span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)
                ))) {
                    Marker(port.name, coordinate: coordinate)
                }
                .allowsHitTesting(false)   // a static preview, so it does not fight the list's scrolling
                .frame(height: 220)
                .listRowInsets(EdgeInsets())

                NavigationLink {
                    PortExplorerView(port: port)
                } label: {
                    Label("Explore around the port", systemImage: "map")
                }
            }

            Section {
                timeRow("Arrives", port.arrivalAt.portTimeString(in: port.portTimeZone))
                timeRow("All aboard", port.allAboardAt.portTimeString(in: port.portTimeZone), emphasized: true)
                timeRow("All aboard on your phone", port.allAboardAt.portTimeString(in: .current))
            } header: {
                Text("Schedule (\(port.timeZone))")
            }

            Section {
                forecastContent
            } header: {
                Text("Forecast")
            } footer: {
                Text("For the day you arrive, at the port.")
            }

            Section {
                excursionsContent
                Button {
                    showAddExcursion = true
                } label: {
                    Label("Add Excursion", systemImage: "plus.circle")
                }
            } header: {
                Text("Excursions")
            } footer: {
                if excursionsViewModel.bookedTotal > 0 {
                    Text("Booked total: \(excursionsViewModel.bookedTotal, format: .currency(code: currencyCode))")
                }
            }

            if let notes = port.notes, !notes.isEmpty {
                Section("Notes") {
                    Text(notes)
                }
            }
        }
        .navigationTitle(port.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { showEdit = true }
            }
        }
        // Reloads on first appearance and again whenever the arrival time is edited
        .task(id: port.arrivalAt) { await viewModel.loadForecast(for: port) }
        .task { await excursionsViewModel.load() }
        .sheet(isPresented: $showEdit) {
            EditPortView(port: port, portsViewModel: portsViewModel)
        }
        .sheet(isPresented: $showAddExcursion) {
            AddExcursionView(viewModel: excursionsViewModel, port: port)
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(
                get: { excursionsViewModel.actionError != nil },
                set: { if !$0 { excursionsViewModel.actionError = nil } }
            )
        ) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(excursionsViewModel.actionError ?? "")
        }
    }

    private func timeRow(_ title: String, _ value: String, emphasized: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(emphasized ? .headline : .body)
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private var forecastContent: some View {
        switch viewModel.forecast {
        case .idle, .loading:
            HStack {
                ProgressView()
                Text("Loading forecast…").foregroundStyle(.secondary)
            }

        case .loaded(let forecast):
            HStack(spacing: 16) {
                Image(systemName: forecast.conditionSymbol)
                    .font(.largeTitle)
                    .symbolRenderingMode(.multicolor)
                VStack(alignment: .leading, spacing: 2) {
                    Text(forecast.conditionText)
                        .font(.headline)
                    Text("High \(Int(forecast.highF.rounded()))° / Low \(Int(forecast.lowF.rounded()))°F")
                    Text("\(forecast.rainChance)% chance of rain")
                        .foregroundStyle(.secondary)
                }
            }

        case .error(let error):
            let expected = PortDetailViewModel.isExpectedGap(error)
            VStack(alignment: .leading, spacing: 8) {
                Label(
                    PortDetailViewModel.message(for: error),
                    systemImage: expected ? "clock" : "wifi.exclamationmark"
                )
                .foregroundStyle(.secondary)
                if !expected {
                    Button("Try Again") {
                        Task { await viewModel.loadForecast(for: port) }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var excursionsContent: some View {
        switch excursionsViewModel.state {
        case .idle, .loading:
            HStack {
                ProgressView()
                Text("Loading excursions…").foregroundStyle(.secondary)
            }

        case .error(let error):
            VStack(alignment: .leading, spacing: 8) {
                Text(UserFacingError.message(for: error))
                    .foregroundStyle(.secondary)
                Button("Try Again") {
                    Task { await excursionsViewModel.load() }
                }
            }

        case .loaded(let excursions):
            if excursions.isEmpty {
                Text("No excursions planned yet").foregroundStyle(.secondary)
            } else {
                ForEach(excursions) { excursion in
                    excursionRow(excursion)
                }
            }
        }
    }

    private func excursionRow(_ excursion: Excursion) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Button {
                Task { await excursionsViewModel.toggleBooked(excursion) }
            } label: {
                Image(systemName: excursion.isBooked ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(excursion.isBooked ? Color.green : Color.secondary)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(excursion.title)
                    .font(.headline)
                if let startsAt = excursion.startsAt {
                    Text(startsAt.portTimeString(in: port.portTimeZone))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let cost = excursion.cost {
                    Text(cost, format: .currency(code: currencyCode))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let notes = excursion.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Text(excursion.isBooked ? "Booked" : "Not booked")
                .font(.caption)
                .foregroundStyle(excursion.isBooked ? Color.green : Color.secondary)
        }
        .padding(.vertical, 2)
        .swipeActions {
            Button(role: .destructive) {
                Task { await excursionsViewModel.delete(excursion) }
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }
}
