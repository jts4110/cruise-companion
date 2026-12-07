//
//  PortsViewModel.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/23/26.
//

import Foundation
import Observation

enum PortsLoadError: LocalizedError {
    case timedOut(step: String)

    var errorDescription: String? {
        switch self {
        case .timedOut(let step):
            return "Loading took too long (stopped while: \(step))."
        }
    }
}

@MainActor
@Observable
final class PortsViewModel {
    // Coming back to a screen within this many seconds reuses what is already loaded
    static let reloadInterval: TimeInterval = 30
    // If a first load takes longer than this, stop waiting and show an error with a retry button
    static let loadTimeout: Duration = .seconds(15)

    private(set) var state: LoadingState<[Port]> = .idle
    private(set) var notificationsDenied = false
    var actionError: String?

    let trip: Trip
    private let service: any PortServiceProtocol
    private let notificationService: any NotificationServiceProtocol
    private let onPortsChanged: (() async -> Void)?   // refreshes the widget and Lock Screen countdown
    @ObservationIgnored private var lastLoadedAt: Date?
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var loadStep = "starting"

    // The default services are created here, inside the initializer, which runs on the main actor
    init(
        trip: Trip,
        service: (any PortServiceProtocol)? = nil,
        notificationService: (any NotificationServiceProtocol)? = nil,
        onPortsChanged: (() async -> Void)? = nil
    ) {
        self.trip = trip
        self.service = service ?? CachingPortService()
        self.notificationService = notificationService ?? LocalNotificationService()
        self.onPortsChanged = onPortsChanged
    }

    var ports: [Port] { state.value ?? [] }

    // Starts the first load without tying it to a view's lifetime, so SwiftUI cancelling a
    // view's task can never leave the screen stuck on "Loading". Safe to call repeatedly.
    func startLoading() {
        guard loadTask == nil else { return }

        loadTask = Task { [weak self] in
            await self?.loadPorts()
            self?.loadTask = nil
        }

        // A safety net: if nothing has loaded after 15 seconds, show an error instead of spinning forever
        Task { [weak self] in
            try? await Task.sleep(for: Self.loadTimeout)
            guard let self, self.loadTask != nil, self.state.value == nil else { return }
            self.loadTask?.cancel()
            self.loadTask = nil
            self.state = .error(PortsLoadError.timedOut(step: self.loadStep))
        }
    }

    // Checks the notification permission without making the ports wait for the answer
    func refreshNotificationStatus() {
        Task { [weak self] in
            guard let self else { return }
            self.notificationsDenied = await self.notificationService.isDenied()
        }
    }

    // force: true always goes to the network. Pull to refresh and every edit use it.
    func loadPorts(force: Bool = false) async {
        refreshNotificationStatus()

        if !force, state.value != nil, let last = lastLoadedAt,
           Date().timeIntervalSince(last) < Self.reloadInterval {
            return   // still fresh, so skip the network call
        }

        if state.value == nil { state = .loading }
        loadStep = "asking the server for ports"
        do {
            let ports = try await service.fetchPorts(tripId: trip.id)
            loadStep = "showing the ports"
            state = .loaded(ports)
            lastLoadedAt = Date()
            loadStep = "done"
        } catch is CancellationError {
            if state.isLoading { state = .idle }
            return
        } catch let urlError as URLError where urlError.code == .cancelled {
            if state.isLoading { state = .idle }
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
        await onPortsChanged?()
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
        await onPortsChanged?()
    }

    func deletePort(_ port: Port) async {
        do {
            try await service.deletePort(id: port.id)
            await notificationService.cancel(portId: port.id)
            state = .loaded((state.value ?? []).filter { $0.id != port.id })
            await onPortsChanged?()
        } catch {
            actionError = UserFacingError.message(for: error)
        }
    }
}
