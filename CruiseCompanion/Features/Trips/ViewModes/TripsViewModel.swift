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
    private(set) var state: LoadingState<[Trip]> = .idle
    var actionError: String?   // shown in an alert when add or delete fails

    private let service: any TripServiceProtocol

    init(service: any TripServiceProtocol = TripService()) {
        self.service = service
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
        }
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
            state = .loaded((state.value ?? []).filter { $0.id != trip.id })
        } catch {
            actionError = Self.friendlyMessage(for: error)
        }
    }

    static func friendlyMessage(for error: Error) -> String {
        #if DEBUG
        print("TripsViewModel error: \(error)")
        #endif
        if error is URLError {
            return "Network error. Check your connection and try again."
        }
        return "Something went wrong. Please try again."
    }
}
