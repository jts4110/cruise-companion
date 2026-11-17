//
//  PackingViewModelTests.swift
//  CruiseCompanionTests
//
import XCTest
@testable import CruiseCompanion

@MainActor
final class PackingViewModelTests: XCTestCase {

    private func makeViewModel(trip: Trip, items: [PackingItem] = []) -> (viewModel: PackingViewModel, service: MockPackingService) {
        let service = MockPackingService()
        service.itemsToReturn = items
        return (PackingViewModel(trip: trip, service: service), service)
    }

    // MARK: - Grouping

    func testGroupsAreSortedAlphabeticallyWithOtherLast() async {
        let trip = TestData.trip()
        let (viewModel, _) = makeViewModel(trip: trip, items: [
            TestData.packingItem(tripId: trip.id, title: "Tote bag", category: "Other"),
            TestData.packingItem(tripId: trip.id, title: "Swimsuit", category: "Clothing"),
            TestData.packingItem(tripId: trip.id, title: "Passport", category: "Documents"),
            TestData.packingItem(tripId: trip.id, title: "Mystery item", category: nil)
        ])

        await viewModel.load()

        XCTAssertEqual(viewModel.groups.map(\.category), ["Clothing", "Documents", "Other"])
        XCTAssertEqual(viewModel.groups.last?.items.count, 2)   // the nil category falls into Other
    }

    func testItemsWithinAGroupAreSortedByTitle() async {
        let trip = TestData.trip()
        let (viewModel, _) = makeViewModel(trip: trip, items: [
            TestData.packingItem(tripId: trip.id, title: "banana", category: "Other"),
            TestData.packingItem(tripId: trip.id, title: "Apple", category: "Other")
        ])

        await viewModel.load()

        XCTAssertEqual(viewModel.groups.first?.items.map(\.title), ["Apple", "banana"])
    }

    func testPackedCountCountsOnlyPackedItems() async {
        let trip = TestData.trip()
        let (viewModel, _) = makeViewModel(trip: trip, items: [
            TestData.packingItem(tripId: trip.id, title: "A", isPacked: true),
            TestData.packingItem(tripId: trip.id, title: "B", isPacked: false),
            TestData.packingItem(tripId: trip.id, title: "C", isPacked: true)
        ])

        await viewModel.load()

        XCTAssertEqual(viewModel.packedCount, 2)
        XCTAssertEqual(viewModel.items.count, 3)
    }

    // MARK: - Toggling

    func testTogglePackedUpdatesTheItem() async throws {
        let trip = TestData.trip()
        let item = TestData.packingItem(tripId: trip.id, isPacked: false)
        let (viewModel, _) = makeViewModel(trip: trip, items: [item])
        await viewModel.load()

        await viewModel.togglePacked(item)

        XCTAssertEqual(viewModel.items.first?.isPacked, true)
        XCTAssertNil(viewModel.actionError)
    }

    func testTogglePackedRevertsWhenTheSaveFails() async {
        let trip = TestData.trip()
        let item = TestData.packingItem(tripId: trip.id, isPacked: false)
        let (viewModel, service) = makeViewModel(trip: trip, items: [item])
        await viewModel.load()
        service.setPackedError = URLError(.notConnectedToInternet)

        await viewModel.togglePacked(item)

        XCTAssertEqual(viewModel.items.first?.isPacked, false)
        XCTAssertNotNil(viewModel.actionError)
    }

    // MARK: - Adding

    func testAddStarterListSendsOneBatchForThisTrip() async {
        let trip = TestData.trip()
        let (viewModel, service) = makeViewModel(trip: trip)

        await viewModel.addStarterList()

        XCTAssertEqual(service.addedBatches.count, 1)
        let batch = service.addedBatches.first ?? []
        XCTAssertGreaterThan(batch.count, 5)
        XCTAssertTrue(batch.allSatisfy { $0.tripId == trip.id })
    }

    func testAddItemTrimsTheTitle() async throws {
        let trip = TestData.trip()
        let (viewModel, service) = makeViewModel(trip: trip)

        try await viewModel.addItem(title: "  Sunglasses ", category: "Clothing")

        XCTAssertEqual(service.addedSingles.first?.title, "Sunglasses")
        XCTAssertEqual(service.addedSingles.first?.category, "Clothing")
    }
}
