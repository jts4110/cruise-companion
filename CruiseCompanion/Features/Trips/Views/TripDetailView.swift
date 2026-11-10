//
//  TripDetailView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/19/26.
//
import SwiftUI
import PhotosUI
import Kingfisher

struct TripDetailView: View {
    let trip: Trip
    @State private var portsViewModel: PortsViewModel
    @State private var coverViewModel: TripCoverViewModel
    @State private var showAddPort = false
    @State private var portToDelete: Port?

    init(trip: Trip) {
        self.trip = trip
        _portsViewModel = State(initialValue: PortsViewModel(trip: trip))
        _coverViewModel = State(initialValue: TripCoverViewModel(trip: trip))
    }

    var body: some View {
        List {
            Section {
                coverHeader
                    .listRowInsets(EdgeInsets())
                if let message = coverViewModel.errorMessage {
                    Label(message, systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }

            Section("Trip") {
                if let ship = trip.shipName {
                    LabeledContent("Ship", value: ship)
                }
                LabeledContent("Departs", value: trip.startDate.formatted(date: .abbreviated, time: .omitted))
                LabeledContent("Returns", value: trip.endDate.formatted(date: .abbreviated, time: .omitted))
            }

            if portsViewModel.notificationsDenied {
                Section {
                    Label("Notifications are off, so you won't get all-aboard alerts.", systemImage: "bell.slash")
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                }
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
            PortDetailView(port: port, portsViewModel: portsViewModel)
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
            Text("Its excursions and its all-aboard alert will be deleted too.")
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

    // Starts the upload as soon as a photo is chosen. The picker always starts empty.
    private var coverSelection: Binding<PhotosPickerItem?> {
        Binding(
            get: { nil },
            set: { item in
                guard let item else { return }
                Task {
                    let data = try? await item.loadTransferable(type: Data.self)
                    await coverViewModel.setPhoto(data: data)
                }
            }
        )
    }

    private var coverHeader: some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let url = coverViewModel.coverURL {
                    KFImage(url)
                        .placeholder { ProgressView() }
                        .resizable()
                        .scaledToFill()
                } else {
                    ZStack {
                        Color(.secondarySystemBackground)
                        Image(systemName: "ferry")
                            .font(.system(size: 44))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(height: 180)
            .frame(maxWidth: .infinity)
            .clipped()

            PhotosPicker(selection: coverSelection, matching: .images) {
                if coverViewModel.isUploading {
                    ProgressView()
                } else {
                    Label(
                        coverViewModel.coverURL == nil ? "Add Cover Photo" : "Change Photo",
                        systemImage: "photo"
                    )
                }
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .disabled(coverViewModel.isUploading)
            .padding(10)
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
