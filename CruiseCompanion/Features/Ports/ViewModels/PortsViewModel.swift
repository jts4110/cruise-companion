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
    // Coming back to a screen within this many seconds reuses what is already loaded
    static let reloadInterval: TimeInterval = 30

    private(set) var state: LoadingState<[Port]> = .idle
    private(set) var notificationsDenied = false
    var actionError: String?

    let trip: Trip
    private let service: any PortServiceProtocol
    private let notificationService: any NotificationServiceProtocol
    @ObservationIgnored private var lastLoadedAt: Date?

    // The default services are created here, inside the initializer, which runs on the main actor
    init(
        trip: Trip,
        service: (any PortServiceProtocol)? = nil,
        notificationService: (any NotificationServiceProtocol)? = nil
    ) {
        self.trip = trip
        self.service = service ?? PortService()
        self.notificationService = notificationService ?? LocalNotificationService()
    }

    var ports: [Port] { state.value ?? [] }

    // force: true always goes to the network. Pull to refresh and every edit use it.
    func loadPorts(force: Bool = false) async {
        notificationsDenied = await notificationService.isDenied()

        if !force, state.value != nil, let last = lastLoadedAt,
           Date().timeIntervalSince(last) < Self.reloadInterval {
            return   // still fresh, so skip the network call
        }

        if state.value == nil { state = .loading }
        do {
            state = .loaded(try await service.fetchPorts(tripId: trip.id))
            lastLoadedAt = Date()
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
        let saved = try await service.addPort(newPort)

        // Ask for permission the first time a port is saved, when the reason is obvious
        if await notificationService.requestAuthorizationIfNeeded() {
            await notificationService.schedule(for: saved)
        }
        notificationsDenied = await notificationService.isDenied()

        await loadPorts(force: true)
    }

    func updatePort(
        _ port: Port,
        name: String,
        arrivalAt: Date,
        allAboardAt: Date,
        notes: String
    ) async throws {
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let update = PortUpdate(
            name: name.trimmingCharacters(in: .whitespaces),
            arrivalAt: arrivalAt,
            allAboardAt: allAboardAt,
            notes: trimmedNotes.isEmpty ? nil : trimmedNotes
        )
        let saved = try await service.updatePort(id: port.id, update: update)

        // schedule(for:) replaces the old alert, or just removes it if the new time is already past
        if await notificationService.isAuthorized() {
            await notificationService.schedule(for: saved)
        }
        await loadPorts(force: true)
    }

    func deletePort(_ port: Port) async {
        do {
            try await service.deletePort(id: port.id)
            await notificationService.cancel(portId: port.id)
            state = .loaded((state.value ?? []).filter { $0.id != port.id })
        } catch {
            actionError = UserFacingError.message(for: error)
        }
    }
}
