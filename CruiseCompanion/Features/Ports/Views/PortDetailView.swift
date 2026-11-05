//
//  PortDetailView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/27/26.
//

import SwiftUI
import MapKit

struct PortDetailView: View {
    let port: Port
    @State private var viewModel: PortDetailViewModel

    init(port: Port) {
        self.port = port
        _viewModel = State(initialValue: PortDetailViewModel(port: port))
    }

    private var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: port.latitude, longitude: port.longitude)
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
                .allowsHitTesting(false)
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

            if let notes = port.notes {
                Section("Notes") {
                    Text(notes)
                }
            }
        }
        .navigationTitle(port.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { await viewModel.loadForecast() }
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
                        Task { await viewModel.loadForecast() }
                    }
                }
            }
        }
    }
}
