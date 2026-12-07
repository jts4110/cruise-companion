//
//  Mocks.swift
//  CruiseCompanionTests
//
import Foundation
@testable import CruiseCompanion

typealias AppPort = CruiseCompanion.Port

// MARK: - Test data

// Builds model objects with sensible defaults, so each test only states what it cares about
@MainActor
enum TestData {
    static let userId = UUID()
    static let baseDate = Date(timeIntervalSince1970: 1_800_000_000)

    static func trip(
        id: UUID = UUID(),
        name: String = "Caribbean Escape",
        coverPhotoPath: String? = nil
    ) -> Trip {
        Trip(
            id: id,
            userId: TestData.userId,
            name: name,
            shipName: nil,
            startDate: TestData.baseDate,
            endDate: TestData.baseDate.addingTimeInterval(7 * 86_400),
            coverPhotoPath: coverPhotoPath,
            createdAt: TestData.baseDate
        )
    }

    static func port(
        id: UUID = UUID(),
        tripId: UUID = UUID(),
        name: String = "Cozumel",
        timeZone: String = "America/Cancun",
        arrivalAt: Date = TestData.baseDate,
        allAboardAt: Date = TestData.baseDate.addingTimeInterval(9 * 3_600)
    ) -> AppPort {
        Port(
            id: id,
            userId: TestData.userId,
            tripId: tripId,
            name: name,
            country: "Mexico",
            latitude: 20.42,
            longitude: -86.92,
            timeZone: timeZone,
            arrivalAt: arrivalAt,
            allAboardAt: allAboardAt,
            notes: nil,
            createdAt: TestData.baseDate
        )
    }

    static func excursion(
        id: UUID = UUID(),
        portId: UUID = UUID(),
        title: String = "Snorkeling",
        cost: Double? = nil,
        isBooked: Bool = false
    ) -> Excursion {
        Excursion(
            id: id,
            userId: TestData.userId,
            portId: portId,
            title: title,
            startsAt: nil,
            cost: cost,
            isBooked: isBooked,
            notes: nil
        )
    }

    static func packingItem(
        id: UUID = UUID(),
        tripId: UUID = UUID(),
        title: String = "Passport",
        category: String? = "Documents",
        isPacked: Bool = false
    ) -> PackingItem {
        PackingItem(
            id: id,
            userId: TestData.userId,
            tripId: tripId,
            title: title,
            category: category,
            isPacked: isPacked
        )
    }
}

// MARK: - Mock services

@MainActor
final class MockTripService: TripServiceProtocol {
    var tripsToReturn: [Trip] = []
    var fetchError: Error?
    var deleteError: Error?
    private(set) var addedTrips: [NewTrip] = []
    private(set) var deletedIds: [UUID] = []

    func fetchTrips() async throws -> [Trip] {
        if let fetchError { throw fetchError }
        return tripsToReturn
    }

    func addTrip(_ trip: NewTrip) async throws {
        addedTrips.append(trip)
    }

    func deleteTrip(id: UUID) async throws {
        if let deleteError { throw deleteError }
        deletedIds.append(id)
    }

    func updateCoverPhotoPath(tripId: UUID, path: String) async throws { }
    
    private(set) var updatedTrips: [TripUpdate] = []

    func updateTrip(id: UUID, update: TripUpdate) async throws {
        updatedTrips.append(update)
    }
}

@MainActor
final class MockPortService: PortServiceProtocol {
    var portsToReturn: [AppPort] = []
    var fetchError: Error?
    var deleteError: Error?
    private(set) var addedPorts: [NewPort] = []

    func fetchPorts(tripId: UUID) async throws -> [AppPort] {
        if let fetchError { throw fetchError }
        return portsToReturn.filter { $0.tripId == tripId }
    }

    func fetchAllPorts() async throws -> [AppPort] {
        if let fetchError { throw fetchError }
        return portsToReturn
    }

    func addPort(_ port: NewPort) async throws -> AppPort {
        addedPorts.append(port)
        let saved = TestData.port(
            tripId: port.tripId,
            name: port.name,
            timeZone: port.timeZone,
            arrivalAt: port.arrivalAt,
            allAboardAt: port.allAboardAt
        )
        portsToReturn.append(saved)
        return saved
    }

    func updatePort(id: UUID, update: PortUpdate) async throws -> AppPort {
        guard let index = portsToReturn.firstIndex(where: { $0.id == id }) else {
            throw URLError(.fileDoesNotExist)
        }
        portsToReturn[index].name = update.name
        portsToReturn[index].arrivalAt = update.arrivalAt
        portsToReturn[index].allAboardAt = update.allAboardAt
        portsToReturn[index].notes = update.notes
        return portsToReturn[index]
    }

    func deletePort(id: UUID) async throws {
        if let deleteError { throw deleteError }
        portsToReturn.removeAll { $0.id == id }
    }
}

@MainActor
final class MockExcursionService: ExcursionServiceProtocol {
    var excursionsToReturn: [Excursion] = []
    var fetchError: Error?
    var setBookedError: Error?
    private(set) var addedExcursions: [NewExcursion] = []

    func fetchExcursions(portId: UUID) async throws -> [Excursion] {
        if let fetchError { throw fetchError }
        return excursionsToReturn
    }

    func addExcursion(_ excursion: NewExcursion) async throws {
        addedExcursions.append(excursion)
    }

    func setBooked(id: UUID, isBooked: Bool) async throws {
        if let setBookedError { throw setBookedError }
    }

    func deleteExcursion(id: UUID) async throws { }
}

@MainActor
final class MockPackingService: PackingServiceProtocol {
    var itemsToReturn: [PackingItem] = []
    var setPackedError: Error?
    private(set) var addedSingles: [NewPackingItem] = []
    private(set) var addedBatches: [[NewPackingItem]] = []

    func fetchItems(tripId: UUID) async throws -> [PackingItem] {
        itemsToReturn
    }

    func addItem(_ item: NewPackingItem) async throws {
        addedSingles.append(item)
    }

    func addItems(_ items: [NewPackingItem]) async throws {
        addedBatches.append(items)
    }

    func setPacked(id: UUID, isPacked: Bool) async throws {
        if let setPackedError { throw setPackedError }
    }

    func deleteItem(id: UUID) async throws { }
}

// Records every call so tests can check which alerts were scheduled or cancelled
@MainActor
final class MockNotificationService: NotificationServiceProtocol {
    var authorized = true
    var denied = false
    private(set) var authorizationRequests = 0
    private(set) var scheduledPortIds: [UUID] = []
    private(set) var replaceAllPortIds: [[UUID]] = []
    private(set) var cancelledPortIds: [UUID] = []
    private(set) var cancelledTripIds: [UUID] = []

    func requestAuthorizationIfNeeded() async -> Bool {
        authorizationRequests += 1
        return authorized
    }

    func isAuthorized() async -> Bool { authorized }
    func isDenied() async -> Bool { denied }

    func schedule(for port: AppPort) async {
        scheduledPortIds.append(port.id)
    }

    func replaceAll(with ports: [AppPort]) async {
        replaceAllPortIds.append(ports.map(\.id))
    }

    func cancel(portId: UUID) async {
        cancelledPortIds.append(portId)
    }

    func cancelAll(forTrip tripId: UUID) async {
        cancelledTripIds.append(tripId)
    }

    func cancelEverything() async { }
}

@MainActor
final class MockSharingService: SharingServiceProtocol {
    var memberships: [TripMember] = []

    func fetchMyMemberships() async throws -> [TripMember] { memberships }
    func fetchMembers(tripId: UUID) async throws -> [TripMember] { [] }
    func createInvite(tripId: UUID, role: String) async throws -> TripInvite { throw URLError(.badURL) }
    func removeMember(tripId: UUID, userId: UUID) async throws { }
    func joinTrip(code: String, displayName: String) async throws -> UUID { UUID() }
}
