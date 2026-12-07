//
//  CachingServices.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import Foundation

// Keys for the saved copies, one per screen's worth of data
enum CacheKey {
    static let trips = "trips"
    static let allPorts = "ports:all"
    static let memberships = "memberships"
    static func ports(_ tripId: UUID) -> String { "ports:\(tripId.uuidString)" }
    static func excursions(_ portId: UUID) -> String { "excursions:\(portId.uuidString)" }
    static func packing(_ tripId: UUID) -> String { "packing:\(tripId.uuidString)" }
}

// Tries the network first and saves the answer. If the network is down, returns the saved copy.
func cachedFetch<T: Codable>(
    key: String,
    cache: CacheStore,
    fetch: () async throws -> T
) async throws -> T {
    do {
        let value = try await fetch()
        if let data = try? JSONEncoder().encode(value) {
            // Saved in the background, so a slow cache write can never delay what's on screen
            Task { await cache.save(data, forKey: key) }
        }
        return value
    } catch {
        guard let urlError = error as? URLError, urlError.code != .cancelled,
              let data = await cache.data(forKey: key),
              let saved = try? JSONDecoder().decode(T.self, from: data) else {
            throw error
        }
        return saved
    }
}

final class CachingTripService: TripServiceProtocol {
    private let remote: any TripServiceProtocol
    private let cache: CacheStore

    init(remote: (any TripServiceProtocol)? = nil, cache: CacheStore? = nil) {
        self.remote = remote ?? TripService()
        self.cache = cache ?? CacheStore.shared
    }

    func fetchTrips() async throws -> [Trip] {
        try await cachedFetch(key: CacheKey.trips, cache: cache) {
            try await remote.fetchTrips()
        }
    }

    func addTrip(_ trip: NewTrip) async throws {
        try await remote.addTrip(trip)
    }
    
    func updateTrip(id: UUID, update: TripUpdate) async throws {
        try await remote.updateTrip(id: id, update: update)
    }

    func deleteTrip(id: UUID) async throws {
        try await remote.deleteTrip(id: id)
    }

    func updateCoverPhotoPath(tripId: UUID, path: String) async throws {
        try await remote.updateCoverPhotoPath(tripId: tripId, path: path)
    }
}

final class CachingPortService: PortServiceProtocol {
    private let remote: any PortServiceProtocol
    private let cache: CacheStore

    init(remote: (any PortServiceProtocol)? = nil, cache: CacheStore? = nil) {
        self.remote = remote ?? PortService()
        self.cache = cache ?? CacheStore.shared
    }

    func fetchPorts(tripId: UUID) async throws -> [Port] {
        try await cachedFetch(key: CacheKey.ports(tripId), cache: cache) {
            try await remote.fetchPorts(tripId: tripId)
        }
    }

    func fetchAllPorts() async throws -> [Port] {
        try await cachedFetch(key: CacheKey.allPorts, cache: cache) {
            try await remote.fetchAllPorts()
        }
    }

    func addPort(_ port: NewPort) async throws -> Port {
        try await remote.addPort(port)
    }

    func updatePort(id: UUID, update: PortUpdate) async throws -> Port {
        try await remote.updatePort(id: id, update: update)
    }

    func deletePort(id: UUID) async throws {
        try await remote.deletePort(id: id)
    }
}

final class CachingExcursionService: ExcursionServiceProtocol {
    private let remote: any ExcursionServiceProtocol
    private let cache: CacheStore

    init(remote: (any ExcursionServiceProtocol)? = nil, cache: CacheStore? = nil) {
        self.remote = remote ?? ExcursionService()
        self.cache = cache ?? CacheStore.shared
    }

    func fetchExcursions(portId: UUID) async throws -> [Excursion] {
        try await cachedFetch(key: CacheKey.excursions(portId), cache: cache) {
            try await remote.fetchExcursions(portId: portId)
        }
    }

    func addExcursion(_ excursion: NewExcursion) async throws {
        try await remote.addExcursion(excursion)
    }

    func setBooked(id: UUID, isBooked: Bool) async throws {
        try await remote.setBooked(id: id, isBooked: isBooked)
    }

    func deleteExcursion(id: UUID) async throws {
        try await remote.deleteExcursion(id: id)
    }
}

final class CachingPackingService: PackingServiceProtocol {
    private let remote: any PackingServiceProtocol
    private let cache: CacheStore

    init(remote: (any PackingServiceProtocol)? = nil, cache: CacheStore? = nil) {
        self.remote = remote ?? PackingService()
        self.cache = cache ?? CacheStore.shared
    }

    func fetchItems(tripId: UUID) async throws -> [PackingItem] {
        try await cachedFetch(key: CacheKey.packing(tripId), cache: cache) {
            try await remote.fetchItems(tripId: tripId)
        }
    }

    func addItem(_ item: NewPackingItem) async throws {
        try await remote.addItem(item)
    }

    func addItems(_ items: [NewPackingItem]) async throws {
        try await remote.addItems(items)
    }

    func setPacked(id: UUID, isPacked: Bool) async throws {
        try await remote.setPacked(id: id, isPacked: isPacked)
    }

    func deleteItem(id: UUID) async throws {
        try await remote.deleteItem(id: id)
    }
}
