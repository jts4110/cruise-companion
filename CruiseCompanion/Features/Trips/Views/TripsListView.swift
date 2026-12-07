//
//  TripsListView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/19/26.
//

import SwiftUI

struct TripsListView: View {
    @Environment(AuthService.self) private var authService
    @Environment(DeepLinkRouter.self) private var router
    @Environment(AdsManager.self) private var ads
    @Environment(NetworkMonitor.self) private var network
    @Environment(\.horizontalSizeClass) private var sizeClass

    @State private var viewModel = TripsViewModel()
    @State private var selectedTripID: UUID?
    @State private var showArchive = false
    @State private var showAddTrip = false
    @State private var showJoin = false
    @State private var showImport = false
    @State private var showSettings = false
    @State private var tripToEdit: Trip?
    @State private var tripToDelete: Trip?
    @State private var tripToLeave: Trip?

    private var allTrips: [Trip] { viewModel.state.value ?? [] }
    private var upcomingTrips: [Trip] { allTrips.filter { !$0.isCompleted() } }
    private var archivedTrips: [Trip] {
        allTrips.filter { $0.isCompleted() }.sorted { $0.endDate > $1.endDate }
    }

    private var selectedTrip: Trip? {
        guard let id = selectedTripID else { return nil }
        return allTrips.first { $0.id == id }
    }

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detail
        }
        .navigationSplitViewStyle(.balanced)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            adBanner
        }
        // Sheets and dialogs are attached here, to the whole screen, and not to the trip list.
        // On iPhone the list is off screen while a trip is open, so anything attached to it
        // would wait until you went back.
        .sheet(isPresented: $showAddTrip) {
            AddTripView(viewModel: viewModel)
        }
        .sheet(item: $tripToEdit) { trip in
            EditTripView(trip: trip, viewModel: viewModel)
        }
        .sheet(isPresented: $showJoin, onDismiss: { router.pendingInviteCode = nil }) {
            JoinTripView(viewModel: viewModel, prefilledCode: router.pendingInviteCode)
        }
        .sheet(isPresented: $showImport) {
            ImportItineraryView {
                Task { await viewModel.refreshAfterImport() }
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .confirmationDialog(
            "Delete this trip?",
            isPresented: Binding(
                get: { tripToDelete != nil },
                set: { if !$0 { tripToDelete = nil } }
            ),
            titleVisibility: .visible,
            presenting: tripToDelete
        ) { trip in
            Button("Delete \"\(trip.name)\"", role: .destructive) {
                if selectedTripID == trip.id { selectedTripID = nil }
                Task { await viewModel.deleteTrip(trip) }
            }
        } message: { _ in
            Text("Its ports, excursions, packing list, and alerts will be deleted for everyone it is shared with.")
        }
        .confirmationDialog(
            "Leave this trip?",
            isPresented: Binding(
                get: { tripToLeave != nil },
                set: { if !$0 { tripToLeave = nil } }
            ),
            titleVisibility: .visible,
            presenting: tripToLeave
        ) { trip in
            Button("Leave \"\(trip.name)\"", role: .destructive) {
                if selectedTripID == trip.id { selectedTripID = nil }
                if let userId = authService.currentUserId {
                    Task { await viewModel.leaveTrip(trip, userId: userId) }
                }
            }
        } message: { _ in
            Text("The trip stays for everyone else. You can rejoin with a new invite code.")
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(
                get: { viewModel.actionError != nil },
                set: { if !$0 { viewModel.actionError = nil } }
            )
        ) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(viewModel.actionError ?? "")
        }
        .task {
            if router.pendingInviteCode != nil { showJoin = true }
            // Give the screen a moment to settle before asking for ad consent
            try? await Task.sleep(for: .seconds(1))
            await ads.start()
        }
        .onChange(of: router.pendingInviteCode) { _, code in
            if code != nil { showJoin = true }
        }
        .onChange(of: showArchive) { _, _ in
            selectedTripID = nil
        }
    }

    // MARK: - Ads

    // A small banner at the bottom of the trips screen only, and never while offline
    @ViewBuilder
    private var adBanner: some View {
        if ads.canShowAds && network.isOnline {
            BannerAdView(adUnitID: AdConfig.bannerUnitID)
                .frame(width: 320, height: 50)
                .frame(maxWidth: .infinity)
                .background(.bar)
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        content
            .screenBackground()
            .navigationTitle("My Trips")
            .safeAreaInset(edge: .top, spacing: 0) {
                archivePicker
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    accountMenu
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddTrip = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Add trip")
                }
            }
            .onAppear {
                viewModel.startLoading()
            }
    }

    @ViewBuilder
    private var archivePicker: some View {
        if viewModel.state.value != nil {
            Picker("Trips", selection: $showArchive) {
                Text("Upcoming").tag(false)
                Text("Archive (\(archivedTrips.count))").tag(true)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.vertical, 8)
            .background(.bar)
        }
    }

    private var accountMenu: some View {
        Menu {
            if let email = authService.currentUserEmail {
                Text(email)
            }
            Button {
                showImport = true
            } label: {
                Label("Import an Itinerary", systemImage: "square.and.arrow.down")
            }
            Button {
                showJoin = true
            } label: {
                Label("Join a Trip", systemImage: "person.badge.plus")
            }
            Button {
                showSettings = true
            } label: {
                Label("Settings", systemImage: "gearshape")
            }
            Button("Sign Out", role: .destructive) {
                Task {
                    do {
                        try await authService.signOut()
                    } catch {
                        viewModel.actionError = TripsViewModel.friendlyMessage(for: error)
                    }
                }
            }
        } label: {
            Image(systemName: "person.circle")
        }
        .accessibilityLabel("Account")
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle, .loading:
            ProgressView("Loading trips…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .error(let error):
            EmptyStateView(
                systemImage: "wifi.exclamationmark",
                title: "Couldn’t load trips",
                message: TripsViewModel.friendlyMessage(for: error)
            ) {
                Button("Try Again") {
                    Task { await viewModel.loadTrips() }
                }
                .buttonStyle(PrimaryButtonStyle())
            }

        case .loaded:
            let trips = showArchive ? archivedTrips : upcomingTrips
            if trips.isEmpty {
                emptyState
            } else {
                List(selection: $selectedTripID) {
                    if !showArchive, let nextUp = viewModel.nextUp {
                        NextUpCard(nextUp: nextUp)
                            .cardRow(top: 8, bottom: 6)
                    }
                    ForEach(trips) { trip in
                        tripRow(trip)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .animation(.snappy, value: trips.map(\.id))
                .refreshable { await viewModel.loadTrips() }
            }
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if showArchive {
            EmptyStateView(
                systemImage: "archivebox.fill",
                title: "No archived trips",
                message: "Trips move here automatically after they end."
            )
        } else if allTrips.isEmpty {
            EmptyStateView(
                systemImage: "ferry.fill",
                title: "Plan your first cruise",
                message: "Add a trip, import an itinerary, or join a trip with an invite code."
            ) {
                Button("Add a Trip") { showAddTrip = true }
                    .buttonStyle(PrimaryButtonStyle())
                Button("Import an Itinerary") { showImport = true }
                Button("Join a Trip") { showJoin = true }
            }
        } else {
            EmptyStateView(
                systemImage: "sun.max.fill",
                title: "No upcoming trips",
                message: "Your finished trips are in the Archive."
            )
        }
    }

    private func tripRow(_ trip: Trip) -> some View {
        let access = viewModel.access(for: trip, userId: authService.currentUserId)
        return TripCard(
            trip: trip,
            coverURL: viewModel.coverURL(for: trip),
            isShared: !access.isOwner,
            isSelected: sizeClass == .regular && selectedTripID == trip.id
        )
        .tag(trip.id)
        .cardRow()
        .swipeActions {
            if access.isOwner {
                Button(role: .destructive) {
                    tripToDelete = trip
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            } else {
                Button(role: .destructive) {
                    tripToLeave = trip
                } label: {
                    Label("Leave", systemImage: "rectangle.portrait.and.arrow.right")
                }
            }
        }
        .contextMenu {
            if access.isOwner {
                Button {
                    tripToEdit = trip
                } label: {
                    Label("Edit Trip", systemImage: "pencil")
                }
                Button(role: .destructive) {
                    tripToDelete = trip
                } label: {
                    Label("Delete Trip", systemImage: "trash")
                }
            } else {
                Button(role: .destructive) {
                    tripToLeave = trip
                } label: {
                    Label("Leave Trip", systemImage: "rectangle.portrait.and.arrow.right")
                }
            }
        }
    }

    // MARK: - Detail

    @ViewBuilder
    private var detail: some View {
        if let trip = selectedTrip {
            NavigationStack {
                TripDetailView(
                    trip: trip,
                    access: viewModel.access(for: trip, userId: authService.currentUserId),
                    onEdit: { tripToEdit = trip },
                    onDelete: { tripToDelete = trip },
                    onLeave: { tripToLeave = trip }
                )
            }
            .id(trip.id)
        } else {
            EmptyStateView(
                systemImage: "map.fill",
                title: "Select a trip",
                message: "Choose a trip to see its route, forecasts, and packing list."
            )
            .screenBackground()
        }
    }
}
