//
//  PortDetailView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/27/26.
//

import SwiftUI
import MapKit

struct PortDetailView: View {
    let initialPort: Port
    let portsViewModel: PortsViewModel
    let access: TripAccess

    @State private var viewModel = PortDetailViewModel()
    @State private var excursionsViewModel: ExcursionsViewModel
    @State private var showEdit = false
    @State private var showAddExcursion = false
    @State private var isTrackingOnLockScreen = false

    init(port: Port, portsViewModel: PortsViewModel, access: TripAccess) {
        self.initialPort = port
        self.portsViewModel = portsViewModel
        self.access = access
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
                .accessibilityHidden(true)   // the Explore link below is the accessible way in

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

                if port.allAboardAt > Date() {
                    Button {
                        LiveActivityManager.start(for: port, tripName: portsViewModel.trip.name)
                        isTrackingOnLockScreen = LiveActivityManager.isTracking(portId: port.id)
                    } label: {
                        Label(
                            isTrackingOnLockScreen ? "Counting down on your Lock Screen" : "Count down on my Lock Screen",
                            systemImage: "lock.iphone"
                        )
                    }
                    .disabled(isTrackingOnLockScreen)
                }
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
                if access.canEdit {
                    Button {
                        showAddExcursion = true
                    } label: {
                        Label("Add Excursion", systemImage: "plus.circle")
                    }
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
        .animation(.default, value: excursionsViewModel.excursions.map(\.id))
        .animation(.default, value: excursionsViewModel.bookedTotal)
        .refreshable {
            await portsViewModel.loadPorts(force: true)
            await viewModel.loadForecast(for: port)
            await excursionsViewModel.load()
        }
        .navigationTitle(port.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if access.canEdit {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Edit") { showEdit = true }
                }
            }
        }
        // Reloads on first appearance and again whenever the arrival time is edited
        .task(id: port.arrivalAt) { await viewModel.loadForecast(for: port) }
        .task {
            await excursionsViewModel.load()
            isTrackingOnLockScreen = LiveActivityManager.isTracking(portId: port.id)
        }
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

    private func reloadExcursions() {
        Task { await excursionsViewModel.load() }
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
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var forecastContent: some View {
        switch viewModel.forecast {
        case .idle, .loading:
            LoadingRow(text: "Loading forecast…")

        case .loaded(let forecast):
            ForecastSummaryView(forecast: forecast)

        case .error(let error):
            forecastErrorRow(error)
        }
    }

    // "Too far ahead" and "date has passed" are not failures, so they get no retry button
    @ViewBuilder
    private func forecastErrorRow(_ error: Error) -> some View {
        if PortDetailViewModel.isExpectedGap(error) {
            ErrorRow(message: PortDetailViewModel.message(for: error), systemImage: "clock")
        } else {
            ErrorRow(message: PortDetailViewModel.message(for: error)) {
                Task { await viewModel.loadForecast(for: port) }
            }
        }
    }

    @ViewBuilder
    private var excursionsContent: some View {
        switch excursionsViewModel.state {
        case .idle, .loading:
            LoadingRow(text: "Loading excursions…")

        case .error(let error):
            ErrorRow(message: UserFacingError.message(for: error)) {
                reloadExcursions()
            }

        case .loaded(let excursions):
            if excursions.isEmpty {
                EmptyRow(
                    systemImage: "figure.hiking",
                    title: "No excursions planned yet",
                    message: access.canEdit ? "Add tours and activities for this port." : nil
                )
            } else {
                ForEach(excursions) { excursion in
                    excursionRow(excursion)
                }
            }
        }
    }

    private func excursionRow(_ excursion: Excursion) -> some View {
        HStack(alignment: .top, spacing: Theme.Spacing.medium) {
            Button {
                Task { await excursionsViewModel.toggleBooked(excursion) }
            } label: {
                Image(systemName: excursion.isBooked ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(excursion.isBooked ? Color.green : Color.secondary)
            }
            .buttonStyle(.plain)
            .disabled(!access.canEdit)
            .accessibilityLabel(excursion.isBooked ? "Booked" : "Not booked")
            .accessibilityHint(access.canEdit ? "Double tap to change" : "")
            .sensoryFeedback(.selection, trigger: excursion.isBooked)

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

            // Text next to the icon, so status never depends on color alone
            Text(excursion.isBooked ? "Booked" : "Not booked")
                .font(.caption)
                .foregroundStyle(excursion.isBooked ? Color.green : Color.secondary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 2)
        .swipeActions {
            if access.canEdit {
                Button(role: .destructive) {
                    Task { await excursionsViewModel.delete(excursion) }
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }
}

// The loaded forecast, in its own view so the compiler has less to work out at once
private struct ForecastSummaryView: View {
    let forecast: DailyForecast

    var body: some View {
        HStack(spacing: Theme.Spacing.medium) {
            Image(systemName: forecast.conditionSymbol)
                .font(.largeTitle)
                .symbolRenderingMode(.multicolor)
            VStack(alignment: .leading, spacing: 2) {
                Text(forecast.conditionText)
                    .font(.headline)
                Text(forecast.temperatureSummary)
                Text(forecast.rainSummary)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(forecast.accessibilityDescription)
    }
}
