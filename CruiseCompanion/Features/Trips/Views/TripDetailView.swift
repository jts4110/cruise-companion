//
//  TripDetailView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/19/26.
//

import SwiftUI

struct TripDetailView: View {
    let trip: Trip
    @State private var portsViewModel: PortsViewModel
    @State private var showAddPort = false
    @State private var portToDelete: Port?

    init(trip: Trip) {
        self.trip = trip
        _portsViewModel = State(initialValue: PortsViewModel(trip: trip))
    }

    var body: some View {
        List {
            Section("Trip") {
                if let ship = trip.shipName {
                    LabeledContent("Ship", value: ship)
                }
                LabeledContent("Departs", value: trip.startDate.formatted(date: .abbreviated, time: .omitted))
                LabeledContent("Returns", value: trip.endDate.formatted(date: .abbreviated, time: .omitted))
            }

            portsSection

            Section {
                NavigationLink {
                    PackingListView(trip: trip)
                } label: {
                    Label("Packing List", systemImage: "checklist")
                }
            }
        }
        .navigationTitle(trip.name)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: Port.self) { port in
            PortDetailView(port: port)
        }
        .task { await portsViewModel.loadPorts() }
        .sheet(isPresented: $showAddPort) {
            AddPortView(trip: trip, portsViewModel: portsViewModel)
        }
        .confirmationDialog(
            "Delete this port?",
            isPresented: Binding(
                get: { portToDelete != nil },
                set: { if !$0 { portToDelete = nil } }
            ),
            titleVisibility: .visible,
            presenting: portToDelete
        ) { port in
            Button("Delete \"\(port.name)\"", role: .destructive) {
                Task { await portsViewModel.deletePort(port) }
            }
        } message: { _ in
            Text("Its excursions will be deleted too.")
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(
                get: { portsViewModel.actionError != nil },
                set: { if !$0 { portsViewModel.actionError = nil } }
            )
        ) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(portsViewModel.actionError ?? "")
        }
    }

    @ViewBuilder
    private var portsSection: some View {
        Section("Ports") {
            switch portsViewModel.state {
            case .idle, .loading:
                HStack {
                    ProgressView()
                    Text("Loading ports…").foregroundStyle(.secondary)
                }

            case .error(let error):
                VStack(alignment: .leading, spacing: 8) {
                    Text(UserFacingError.message(for: error))
                        .foregroundStyle(.secondary)
                    Button("Try Again") {
                        Task { await portsViewModel.loadPorts() }
                    }
                }

            case .loaded(let ports):
                if ports.isEmpty {
                    Text("No ports yet").foregroundStyle(.secondary)
                } else {
                    ForEach(ports) { port in
                        NavigationLink(value: port) {
                            PortRow(port: port)
                        }
                            .swipeActions {
                                Button(role: .destructive) {
                                    portToDelete = port
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                    }
                }
            }

            Button {
                showAddPort = true
            } label: {
                Label("Add Port", systemImage: "plus.circle")
            }
        }
    }
}

struct PortRow: View {
    let port: Port

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(port.name)
                .font(.headline)
            if let country = port.country {
                Text(country)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Text("Arrives \(port.arrivalAt.portTimeString(in: port.portTimeZone))")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("All aboard \(port.allAboardAt.portTimeString(in: port.portTimeZone))")
                .font(.caption.weight(.semibold))
        }
        .padding(.vertical, 2)
    }
}
