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
    @State private var failedCoverPath: String?
    @Environment(\.displayScale) private var displayScale
    @ScaledMetric(relativeTo: .largeTitle) private var placeholderIconSize: CGFloat = 44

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
                LabeledContent("Status", value: trip.countdownText())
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
        .animation(.default, value: portsViewModel.ports.map(\.id))
        .animation(.default, value: portsViewModel.notificationsDenied)
        .refreshable { await portsViewModel.loadPorts(force: true) }
        .navigationTitle(trip.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                shareButton
            }
        }
        .navigationDestination(for: Port.self) { port in
            PortDetailView(port: port, portsViewModel: portsViewModel)
        }
        .task { await portsViewModel.loadPorts() }
        .sensoryFeedback(.success, trigger: coverViewModel.coverPath)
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

    @ViewBuilder
    private var shareButton: some View {
        if !portsViewModel.ports.isEmpty {
            ShareLink(item: ItineraryFormatter.text(for: trip, ports: portsViewModel.ports)) {
                Image(systemName: "square.and.arrow.up")
            }
            .accessibilityLabel("Share itinerary")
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

    private var coverFailed: Bool {
        coverViewModel.coverURL != nil && failedCoverPath == coverViewModel.coverPath
    }

    private var coverHeader: some View {
        ZStack(alignment: .bottomTrailing) {
            coverImage
                .frame(height: 180)
                .frame(maxWidth: .infinity)
                .clipped()

            photoPickerButton(
                isUploading: coverViewModel.isUploading,
                hasCover: coverViewModel.coverURL != nil
            )
        }
    }

    // The values arrive as plain Booleans, so the picker's label closure never reads the view model
    private func photoPickerButton(isUploading: Bool, hasCover: Bool) -> some View {
        PhotosPicker(selection: coverSelection, matching: .images) {
            if isUploading {
                ProgressView()
            } else {
                Label(hasCover ? "Change Photo" : "Add Cover Photo", systemImage: "photo")
            }
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.small)
        .disabled(isUploading)
        .padding(10)
    }

    @ViewBuilder
    private var coverImage: some View {
        if let url = coverViewModel.coverURL, !coverFailed {
            KFImage(url)
                .placeholder { ProgressView() }
                .setProcessor(DownsamplingImageProcessor(size: CGSize(width: 800, height: 360)))
                .scaleFactor(displayScale)
                .cacheOriginalImage()
                .onFailure { _ in failedCoverPath = coverViewModel.coverPath }
                .resizable()
                .scaledToFill()
                .accessibilityLabel("Cover photo for \(trip.name)")
        } else {
            ZStack {
                Color(.secondarySystemBackground)
                VStack(spacing: 4) {
                    Image(systemName: coverFailed ? "photo.badge.exclamationmark" : "ferry")
                        .font(.system(size: placeholderIconSize))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    if coverFailed {
                        Text("Couldn't load the photo")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var portsSection: some View {
        Section("Ports") {
            switch portsViewModel.state {
            case .idle, .loading:
                LoadingRow(text: "Loading ports…")

            case .error(let error):
                ErrorRow(message: UserFacingError.message(for: error)) {
                    Task { await portsViewModel.loadPorts() }
                }

            case .loaded(let ports):
                if ports.isEmpty {
                    EmptyRow(
                        systemImage: "mappin.and.ellipse",
                        title: "No ports yet",
                        message: "Add the ports your ship will visit."
                    )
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
        .accessibilityElement(children: .combine)
    }
}
