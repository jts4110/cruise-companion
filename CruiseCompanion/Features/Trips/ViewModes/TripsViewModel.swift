//
//  TripsViewModel.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/19/26.
//

import Foundation
import Observation

@MainActor
@Observable
final class TripsViewModel {
    // The alert sync fetches every port, so it runs at most this often
    static let alertSyncInterval: TimeInterval = 60

    private(set) var state: LoadingState<[Trip]> = .idle
    var actionError: String?   // shown in an alert when add or delete fails

    private let service: any TripServiceProtocol
    private let portService: any PortServiceProtocol
    private let notificationService: any NotificationServiceProtocol
    private let coverService: any CoverPhotoServiceProtocol
    @ObservationIgnored private var lastAlertSyncAt: Date?

    // The default services are created here, inside the initializer, which runs on the main actor
    init(
        service: (any TripServiceProtocol)? = nil,
        portService: (any PortServiceProtocol)? = nil,
        notificationService: (any NotificationServiceProtocol)? = nil,
        coverService: (any CoverPhotoServiceProtocol)? = nil
    ) {
        self.service = service ?? TripService()
        self.portService = portService ?? PortService()
        self.notificationService = notificationService ?? LocalNotificationService()
        self.coverService = coverService ?? CoverPhotoService()
    }

    // The thumbnail address for a trip, or nil if it has no cover photo
    func coverURL(for trip: Trip) -> URL? {
        guard let path = trip.coverPhotoPath else { return nil }
        return coverService.publicURL(for: path)
    }

    func loadTrips() async {
        // Keep the list on screen during a pull-to-refresh instead of flashing a spinner
        if state.value == nil { state = .loading }
        do {
            state = .loaded(try await service.fetchTrips())
        } catch is CancellationError {
            return
        } catch let urlError as URLError where urlError.code == .cancelled {
            return
        } catch {
            state = .error(error)
            return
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

    func deleteTrip(_ trip: Trip) async {
        do {
            try await service.deleteTrip(id: trip.id)
            // The database deletes the trip's ports, so its alerts and cover file must go too
            await notificationService.cancelAll(forTrip: trip.id)
            if let path = trip.coverPhotoPath {
                await coverService.delete(path: path)
            }
            state = .loaded((state.value ?? []).filter { $0.id != trip.id })
        } catch {
            actionError = Self.friendlyMessage(for: error)
        }
    }

    // Rebuilds every pending alert from the database. This restores alerts for ports saved
    // earlier or after signing back in. It is throttled because it fetches every port.
    private func syncAlerts() async {
        if let last = lastAlertSyncAt, Date().timeIntervalSince(last) < Self.alertSyncInterval {
            return
        }
        guard await notificationService.isAuthorized() else { return }
        guard let ports = try? await portService.fetchAllPorts() else { return }
        await notificationService.replaceAll(with: ports)
        lastAlertSyncAt = Date()
    }

    static func friendlyMessage(for error: Error) -> String {
        UserFacingError.message(for: error)
    }
}
