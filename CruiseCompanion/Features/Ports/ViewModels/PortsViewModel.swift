//
//  PortsViewModel.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/23/26.
//

import Foundation
import Observation

@MainActor
@Observable
final class PortsViewModel {
    private(set) var state: LoadingState<[Port]> = .idle
    var actionError: String?

    let trip: Trip
    private let service: any PortServiceProtocol

    init(trip: Trip, service: any PortServiceProtocol = PortService()) {
        self.trip = trip
        self.service = service
    }

    func loadPorts() async {
        if state.value == nil { state = .loading }
        do {
            state = .loaded(try await service.fetchPorts(tripId: trip.id))
        } catch is CancellationError {
            return
        } catch let urlError as URLError where urlError.code == .cancelled {
            return
        } catch {
            state = .error(error)
        }
    }

    func addPort(
        name: String,
        country: String?,
        latitude: Double,
        longitude: Double,
        timeZone: TimeZone,
        arrivalAt: Date,
        allAboardAt: Date,
        notes: String
    ) async throws {
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let newPort = NewPort(
            tripId: trip.id,
            name: name.trimmingCharacters(in: .whitespaces),
            country: country,
            latitude: latitude,
            longitude: longitude,
            timeZone: timeZone.identifier,
            arrivalAt: arrivalAt,
            allAboardAt: allAboardAt,
            notes: trimmedNotes.isEmpty ? nil : trimmedNotes
        )
        try await service.addPort(newPort)
        await loadPorts()
    }

    func deletePort(_ port: Port) async {
        do {
            try await service.deletePort(id: port.id)
            state = .loaded((state.value ?? []).filter { $0.id != port.id })
        } catch {
            actionError = UserFacingError.message(for: error)
        }
    }
}
