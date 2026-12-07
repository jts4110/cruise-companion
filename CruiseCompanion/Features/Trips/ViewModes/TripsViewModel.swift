//
//  TripsViewModel.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/19/26.
//

import Foundation
import Observation

// The next all-aboard moment across all of the user's trips, for the card at the top of the list
struct NextUp {
    let portName: String
    let tripName: String
    let allAboard: Date
    let timeZoneIdentifier: String
}

@MainActor
@Observable
final class TripsViewModel {
    // The alert sync fetches every port, so it runs at most this often
    static let alertSyncInterval: TimeInterval = 60

    private(set) var state: LoadingState<[Trip]> = .idle
    private(set) var memberships: [UUID: String] = [:]   // trip id -> "viewer" or "editor"
    private(set) var nextUp: NextUp?
    var actionError: String?   // shown in an alert when something fails

    private let service: any TripServiceProtocol
    private let portService: any PortServiceProtocol
    private let notificationService: any NotificationServiceProtocol
    private let coverService: any CoverPhotoServiceProtocol
    private let sharingService: any SharingServiceProtocol
    @ObservationIgnored private var lastAlertSyncAt: Date?
    @ObservationIgnored private var loadTask: Task<Void, Never>?

    // The default services are created here, inside the initializer, which runs on the main actor
    init(
        service: (any TripServiceProtocol)? = nil,
        portService: (any PortServiceProtocol)? = nil,
        notificationService: (any NotificationServiceProtocol)? = nil,
        coverService: (any CoverPhotoServiceProtocol)? = nil,
        sharingService: (any SharingServiceProtocol)? = nil
    ) {
        self.service = service ?? CachingTripService()
        self.portService = portService ?? CachingPortService()
        self.notificationService = notificationService ?? LocalNotificationService()
        self.coverService = coverService ?? CoverPhotoService()
        self.sharingService = sharingService ?? SharingService()
    }

    // Starts the first load without tying it to a view's lifetime, so SwiftUI cancelling a
    // view's task can never leave the screen stuck on "Loading". Safe to call repeatedly.
    func startLoading() {
        guard loadTask == nil else { return }
        loadTask = Task { [weak self] in
            await self?.loadTrips()
            self?.loadTask = nil
        }
    }

    // The thumbnail address for a trip, or nil if it has no cover photo
    func coverURL(for trip: Trip) -> URL? {
        guard let path = trip.coverPhotoPath else { return nil }
        return coverService.publicURL(for: path)
    }

    // What the signed-in user may do on a trip
    func access(for trip: Trip, userId: UUID?) -> TripAccess {
        if let userId, trip.userId == userId { return .owner }
        return memberships[trip.id] == "editor" ? .editor : .viewer
    }

    func loadTrips() async {
        // Keep the list on screen during a pull-to-refresh instead of flashing a spinner
        if state.value == nil { state = .loading }
        do {
            state = .loaded(try await service.fetchTrips())
        } catch is CancellationError {
            if state.isLoading { state = .idle }
            return
        } catch let urlError as URLError where urlError.code == .cancelled {
            if state.isLoading { state = .idle }
            return
        } catch {
            state = .error(error)
            return
        }

        if let mine = try? await sharingService.fetchMyMemberships() {
            memberships = Dictionary(mine.map { ($0.tripId, $0.role) }, uniquingKeysWith: { first, _ in first })
        }
        await syncAlerts()
    }

    func addTrip(name: String, shipName: String, startDate: Date, endDate: Date) async throws {
        let calendar = Calendar.current
        let ship = shipName.trimmingCharacters(in: .whitespaces)
        let newTrip = NewTrip(
            name: name.trimmingCharacters(in: .whitespaces),
            shipName: ship.isEmpty ? nil : ship,
            startDate: calendar.startOfDay(for: startDate),
            endDate: calendar.startOfDay(for: endDate)
        )
        try await service.addTrip(newTrip)
        await loadTrips()
    }

    func updateTrip(_ trip: Trip, name: String, shipName: String, startDate: Date, endDate: Date) async throws {
        let calendar = Calendar.current
        let ship = shipName.trimmingCharacters(in: .whitespaces)
        let update = TripUpdate(
            name: name.trimmingCharacters(in: .whitespaces),
            shipName: ship.isEmpty ? nil : ship,
            startDate: calendar.startOfDay(for: startDate),
            endDate: calendar.startOfDay(for: endDate)
        )
        try await service.updateTrip(id: trip.id, update: update)
        lastAlertSyncAt = nil   // the widget shows the trip name, so refresh it
        await loadTrips()
    }

    func deleteTrip(_ trip: Trip) async {
        do {
            try await service.deleteTrip(id: trip.id)
            // The database deletes the trip's ports, so its alerts and cover file must go too
            await notificationService.cancelAll(forTrip: trip.id)
            if let path = trip.coverPhotoPath {
                await coverService.delete(path: path)
            }
            state = .loaded((state.value ?? []).filter { $0.id != trip.id })
            lastAlertSyncAt = nil
        } catch {
            actionError = Self.friendlyMessage(for: error)
        }
    }

    // A companion leaves a shared trip. The trip itself stays for everyone else.
    func leaveTrip(_ trip: Trip, userId: UUID) async {
        do {
            try await sharingService.removeMember(tripId: trip.id, userId: userId)
            await notificationService.cancelAll(forTrip: trip.id)
            state = .loaded((state.value ?? []).filter { $0.id != trip.id })
            lastAlertSyncAt = nil
        } catch {
            actionError = Self.friendlyMessage(for: error)
        }
    }

    func joinTrip(code: String, displayName: String) async throws {
        let cleaned = code.trimmingCharacters(in: .whitespaces).uppercased()
        guard !cleaned.isEmpty else { return }
        _ = try await sharingService.joinTrip(code: cleaned, displayName: displayName)
        lastAlertSyncAt = nil   // the shared trip's ports need alerts too
        await loadTrips()
    }

    // Called after an itinerary import, so the new trip's alerts and widget are set up
    func refreshAfterImport() async {
        lastAlertSyncAt = nil
        await loadTrips()
    }

    // Rebuilds every pending alert, the widget, the Lock Screen countdown, and the "next up" card
    // from the database. It is throttled because it fetches every port.
    private func syncAlerts() async {
        if let last = lastAlertSyncAt, Date().timeIntervalSince(last) < Self.alertSyncInterval {
            return
        }
        guard let ports = try? await portService.fetchAllPorts() else { return }
        let trips = state.value ?? []

        nextUp = Self.nextUp(from: ports, trips: trips)
        if await notificationService.isAuthorized() {
            await notificationService.replaceAll(with: ports)
        }
        WidgetSnapshotStore.update(ports: ports, trips: trips)
        await LiveActivityManager.sync(ports: ports, trips: trips)
        lastAlertSyncAt = Date()
    }

    static func nextUp(from ports: [Port], trips: [Trip]) -> NextUp? {
        let names = Dictionary(trips.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        let upcoming = ports.filter { $0.allAboardAt > Date() }
        guard let next = upcoming.min(by: { $0.allAboardAt < $1.allAboardAt }) else { return nil }
        return NextUp(
            portName: next.name,
            tripName: names[next.tripId] ?? "Your cruise",
            allAboard: next.allAboardAt,
            timeZoneIdentifier: next.timeZone
        )
    }

    static func friendlyMessage(for error: Error) -> String {
        UserFacingError.message(for: error)
    }
}
