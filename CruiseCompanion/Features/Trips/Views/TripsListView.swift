//
//  TripsListView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/19/26.
//

import SwiftUI

struct TripsListView: View {
    @Environment(AuthService.self) private var authService
    @State private var viewModel = TripsViewModel()
    @State private var showAddTrip = false
    @State private var tripToDelete: Trip?

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("My Trips")
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Menu {
                            if let email = authService.currentUserEmail {
                                Text(email)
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
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            showAddTrip = true
                        } label: {
                            Image(systemName: "plus")
                        }
                    }
                }
                .navigationDestination(for: Trip.self) { trip in
                    TripDetailView(trip: trip)
                }
                .sheet(isPresented: $showAddTrip) {
                    AddTripView(viewModel: viewModel)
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
                        Task { await viewModel.deleteTrip(trip) }
                    }
                } message: { _ in
                    Text("Its ports, excursions, and packing list will be deleted too.")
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
                .task { await viewModel.loadTrips() }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle, .loading:
            ProgressView("Loading trips…")

        case .error(let error):
            ContentUnavailableView {
                Label("Couldn't load trips", systemImage: "wifi.exclamationmark")
            } description: {
                Text(TripsViewModel.friendlyMessage(for: error))
            } actions: {
                Button("Try Again") {
                    Task { await viewModel.loadTrips() }
                }
            }

        case .loaded(let trips):
            if trips.isEmpty {
                ContentUnavailableView {
                    Label("No trips yet", systemImage: "ferry")
                } description: {
                    Text("Tap + to plan your first cruise.")
                } actions: {
                    Button("Add a Trip") { showAddTrip = true }
                }
            } else {
                List {
                    ForEach(trips) { trip in
                        NavigationLink(value: trip) {
                            TripRow(trip: trip)
                        }
                        .swipeActions {
                            Button(role: .destructive) {
                                tripToDelete = trip
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
                .refreshable { await viewModel.loadTrips() }
            }
        }
    }
}

struct TripRow: View {
    let trip: Trip

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(trip.name)
                .font(.headline)
            if let ship = trip.shipName {
                Text(ship)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Text("\(trip.startDate.formatted(date: .abbreviated, time: .omitted)) – \(trip.endDate.formatted(date: .abbreviated, time: .omitted))")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}
