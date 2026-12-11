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
    let access: TripAccess
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onLeave: () -> Void

    @State private var portsViewModel: PortsViewModel
    @State private var coverViewModel: TripCoverViewModel
    @State private var forecasts = PortForecastsViewModel()
    @State private var showAddPort = false
    @State private var showShareTrip = false
    @State private var portToDelete: Port?
    @State private var failedCoverPath: String?
    @Environment(\.displayScale) private var displayScale

    init(
        trip: Trip,
        access: TripAccess,
        onEdit: @escaping () -> Void,
        onDelete: @escaping () -> Void,
        onLeave: @escaping () -> Void
    ) {
        self.trip = trip
        self.access = access
        self.onEdit = onEdit
        self.onDelete = onDelete
        self.onLeave = onLeave
        _portsViewModel = State(initialValue: PortsViewModel(
            trip: trip,
            onPortsChanged: { await LiveStatusRefresher.refresh() }
        ))
        _coverViewModel = State(initialValue: TripCoverViewModel(trip: trip))
    }

    var body: some View {
        List {
            hero
                .cardRow(top: 0, bottom: 8, horizontal: 0)

            if !access.isOwner {
                accessBanner
                    .cardRow()
            }

            if portsViewModel.notificationsDenied {
                notificationsBanner
                    .cardRow()
            }

            statsCard
                .cardRow()

            SectionTitle(text: "Route")
                .cardRow(top: 14, bottom: 6)

            routeRows

            if access.canEdit {
                addPortButton
                    .cardRow(top: 10, bottom: 6)
            }

            if let ship = trip.shipName, !ship.trimmingCharacters(in: .whitespaces).isEmpty {
                ShipTrackingCard(shipName: ship)
                    .cardRow(top: 14, bottom: 6)
            }

            includedLink
                .cardRow(top: 14, bottom: 6)

            packingLink
                .cardRow(top: 6, bottom: 24)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .animation(.snappy, value: portsViewModel.ports.map(\.id))
        .animation(.default, value: portsViewModel.notificationsDenied)
        .refreshable { await portsViewModel.loadPorts(force: true) }
        .navigationTitle(trip.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                tripMenu
            }
            ToolbarItem(placement: .topBarTrailing) {
                shareButton
            }
        }
        .navigationDestination(for: Port.self) { port in
            PortDetailView(port: port, portsViewModel: portsViewModel, access: access)
        }
        .onAppear { portsViewModel.startLoading() }
        .task(id: portsViewModel.ports.map(\.id)) {
            await forecasts.load(for: portsViewModel.ports)
        }
        .sensoryFeedback(.success, trigger: coverViewModel.coverPath)
        .sheet(isPresented: $showAddPort) {
            AddPortView(trip: trip, portsViewModel: portsViewModel)
        }
        .sheet(isPresented: $showShareTrip) {
            ShareTripView(trip: trip)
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

    // MARK: - Hero

    private var heroSubtitle: String {
        let start = trip.startDate.formatted(.dateTime.month(.abbreviated).day())
        let end = trip.endDate.formatted(.dateTime.month(.abbreviated).day().year())
        let dates = "\(start) – \(end)"
        if let ship = trip.shipName, !ship.isEmpty {
            return "\(ship) · \(dates)"
        }
        return dates
    }

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            coverImage

            LinearGradient(
                colors: [.clear, .black.opacity(0.72)],
                startPoint: .center,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 6) {
                Pill(text: trip.countdownText(), systemImage: "clock.fill", background: Theme.sunsetBadge)
                Text(trip.name)
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(3)
                Text(heroSubtitle)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.92))
            }
            .padding(Theme.Spacing.medium)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 280)
        .frame(maxWidth: .infinity)
        .clipShape(UnevenRoundedRectangle(cornerRadii: RectangleCornerRadii(bottomLeading: 28, bottomTrailing: 28), style: .continuous))
        .overlay(alignment: .topTrailing) {
            // Only the owner can change the cover photo
            if access.isOwner {
                photoPickerButton(
                    isUploading: coverViewModel.isUploading,
                    hasCover: coverViewModel.coverURL != nil
                )
            }
        }
        .overlay(alignment: .topLeading) {
            if let message = coverViewModel.errorMessage {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption.weight(.semibold))
                    .padding(8)
                    .background(.regularMaterial, in: Capsule())
                    .padding(12)
            }
        }
    }

    private var coverFailed: Bool {
        coverViewModel.coverURL != nil && failedCoverPath == coverViewModel.coverPath
    }

    @ViewBuilder
    private var coverImage: some View {
        if let url = coverViewModel.coverURL, !coverFailed {
            Color.clear
                .overlay {
                    KFImage(url)
                        .placeholder { Theme.oceanGradient }
                        .setProcessor(DownsamplingImageProcessor(size: CGSize(width: 1000, height: 600)))
                        .scaleFactor(displayScale)
                        .cacheOriginalImage()
                        .onFailure { _ in failedCoverPath = coverViewModel.coverPath }
                        .resizable()
                        .scaledToFill()
                        .accessibilityLabel("Cover photo for \(trip.name)")
                }
                .clipped()
        } else {
            ZStack(alignment: .topTrailing) {
                OceanBackdrop()
                Image(systemName: coverFailed ? "photo.badge.exclamationmark" : "ferry.fill")
                    .font(.system(size: 110))
                    .foregroundStyle(.white.opacity(0.18))
                    .padding(28)
                    .offset(y: 40)
                    .accessibilityHidden(true)
            }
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
        .padding(12)
    }

    // MARK: - Cards

    private var statsCard: some View {
        HStack(spacing: 0) {
            StatTile(title: "DEPARTS", value: trip.startDate.formatted(.dateTime.month(.abbreviated).day()))
            Divider().frame(height: 32)
            StatTile(title: "RETURNS", value: trip.endDate.formatted(.dateTime.month(.abbreviated).day()))
            Divider().frame(height: 32)
            StatTile(title: "PORTS", value: "\(portsViewModel.ports.count)")
        }
        .padding(.vertical, 14)
        .cardStyle()
    }

    private var accessBanner: some View {
        Label(
            access == .editor ? "You can edit this trip" : "You can view this trip",
            systemImage: access == .editor ? "pencil.circle.fill" : "eye.circle.fill"
        )
        .font(.subheadline.weight(.semibold))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .cardStyle()
    }

    private var notificationsBanner: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.small) {
            Label("Notifications are off, so you won't get all-aboard alerts.", systemImage: "bell.slash.fill")
                .font(.subheadline.weight(.semibold))
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderless)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .cardStyle()
    }

    private var addPortButton: some View {
        Button {
            showAddPort = true
        } label: {
            Label("Add Port", systemImage: "plus.circle.fill")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(14)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.accentColor)
        .cardStyle()
    }

    private var includedLink: some View {
        ZStack {
            HStack(spacing: Theme.Spacing.medium) {
                Image(systemName: "gift.fill")
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Included with Your Cruise")
                        .font(.headline)
                    Text("Packages and credits from your booking")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(14)
            .cardStyle()
            .accessibilityElement(children: .combine)

            NavigationLink {
                PerksView(trip: trip, access: access)
            } label: {
                EmptyView()
            }
            .opacity(0)
            .accessibilityHidden(true)
        }
    }

    private var packingLink: some View {
        ZStack {
            HStack(spacing: Theme.Spacing.medium) {
                Image(systemName: "checklist")
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Packing List")
                        .font(.headline)
                    Text("Check off what you’ve packed")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(14)
            .cardStyle()
            .accessibilityElement(children: .combine)

            NavigationLink {
                PackingListView(trip: trip, access: access)
            } label: {
                EmptyView()
            }
            .opacity(0)
            .accessibilityHidden(true)
        }
    }

    // MARK: - Route

    @ViewBuilder
    private var routeRows: some View {
        switch portsViewModel.state {
        case .idle, .loading:
            LoadingRow(text: "Loading ports…")
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardStyle()
                .cardRow()

        case .error(let error):
            ErrorRow(
                message: UserFacingError.message(for: error),
                details: UserFacingError.details(for: error)
            ) {
                portsViewModel.startLoading()
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardStyle()
            .cardRow()

        case .loaded(let ports):
            if ports.isEmpty {
                EmptyRow(
                    systemImage: "mappin.and.ellipse",
                    title: "No ports yet",
                    message: access.canEdit ? "Add the ports your ship will visit." : "The trip’s owner hasn’t added any ports yet."
                )
                .padding(14)
                .cardStyle()
                .cardRow()
            } else {
                ForEach(Array(ports.enumerated()), id: \.element.id) { index, port in
                    routeRow(port, index: index, count: ports.count)
                }
            }
        }
    }

    private func routeRow(_ port: Port, index: Int, count: Int) -> some View {
        ZStack {
            PortTimelineRow(
                port: port,
                dayNumber: dayNumber(for: port, fallback: index + 1),
                isFirst: index == 0,
                isLast: index == count - 1,
                forecast: forecasts.forecasts[port.id]
            )

            // The link covers the whole row but stays invisible, which hides the default arrow
            NavigationLink(value: port) {
                EmptyView()
            }
            .opacity(0)
            .accessibilityHidden(true)
        }
        .cardRow(top: 0, bottom: 0)
        .swipeActions {
            if access.canEdit {
                Button(role: .destructive) {
                    portToDelete = port
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }

    private func dayNumber(for port: Port, fallback: Int) -> Int {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: trip.startDate)
        let arrival = calendar.startOfDay(for: port.arrivalAt)
        let days = calendar.dateComponents([.day], from: start, to: arrival).day ?? 0
        return (0..<100).contains(days) ? days + 1 : fallback
    }

    // MARK: - Toolbar

    // Edit, share with companions, and delete for the owner. Companions can only leave.
    private var tripMenu: some View {
        Menu {
            if access.isOwner {
                Button {
                    onEdit()
                } label: {
                    Label("Edit Trip", systemImage: "pencil")
                }
                Button {
                    showShareTrip = true
                } label: {
                    Label("Share with Travel Companions", systemImage: "person.badge.plus")
                }
                Divider()
                Button(role: .destructive) {
                    onDelete()
                } label: {
                    Label("Delete Trip", systemImage: "trash")
                }
            } else {
                Button(role: .destructive) {
                    onLeave()
                } label: {
                    Label("Leave Trip", systemImage: "rectangle.portrait.and.arrow.right")
                }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("Trip options")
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
}
