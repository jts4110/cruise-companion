//
//  TripsViewModelTests.swift
//  CruiseCompanionTests
//
import XCTest
@testable import CruiseCompanion

@MainActor
final class TripsViewModelTests: XCTestCase {

    private struct Fixture {
        let viewModel: TripsViewModel
        let tripService: MockTripService
        let portService: MockPortService
        let notifications: MockNotificationService
    }

    private func makeFixture(trips: [Trip] = [], ports: [AppPort] = [], authorized: Bool = true) -> Fixture {
        let tripService = MockTripService()
        tripService.tripsToReturn = trips
        let portService = MockPortService()
        portService.portsToReturn = ports
        let notifications = MockNotificationService()
        notifications.authorized = authorized
        let viewModel = TripsViewModel(
            service: tripService,
            portService: portService,
            notificationService: notifications,
            sharingService: MockSharingService()
        )
        return Fixture(
            viewModel: viewModel,
            tripService: tripService,
            portService: portService,
            notifications: notifications
        )
    }

    // MARK: - Initial state

    func testInitialStateHasNoDataAndNoError() {
        let fixture = makeFixture()

        XCTAssertNil(fixture.viewModel.state.value)
        XCTAssertNil(fixture.viewModel.state.error)
        XCTAssertFalse(fixture.viewModel.state.isLoading)
    }

    // MARK: - Loading

    func testLoadTripsPopulatesState() async {
        let fixture = makeFixture(trips: [TestData.trip(name: "Alaska"), TestData.trip(name: "Bahamas")])

        await fixture.viewModel.loadTrips()

        XCTAssertEqual(fixture.viewModel.state.value?.count, 2)
    }

    func testLoadTripsFailureSetsErrorState() async {
        let fixture = makeFixture()
        fixture.tripService.fetchError = URLError(.notConnectedToInternet)

        await fixture.viewModel.loadTrips()

        XCTAssertNotNil(fixture.viewModel.state.error)
        XCTAssertNil(fixture.viewModel.state.value)
    }

    // MARK: - Alert sync

    func testLoadTripsSyncsAlertsWhenAuthorized() async {
        let port = TestData.port()
        let fixture = makeFixture(trips: [TestData.trip()], ports: [port])

        await fixture.viewModel.loadTrips()

        XCTAssertEqual(fixture.notifications.replaceAllPortIds, [[port.id]])
    }

    func testLoadTripsSkipsAlertSyncWhenNotAuthorized() async {
        let fixture = makeFixture(trips: [TestData.trip()], ports: [TestData.port()], authorized: false)

        await fixture.viewModel.loadTrips()

        XCTAssertTrue(fixture.notifications.replaceAllPortIds.isEmpty)
    }

    // MARK: - Adding

    func testAddTripTrimsNameAndDropsEmptyShipName() async throws {
        let fixture = makeFixture()

        try await fixture.viewModel.addTrip(
            name: "  Alaska  ",
            shipName: "   ",
            startDate: TestData.baseDate,
            endDate: TestData.baseDate.addingTimeInterval(86_400)
        )

        let sent = try XCTUnwrap(fixture.tripService.addedTrips.first)
        XCTAssertEqual(sent.name, "Alaska")
        XCTAssertNil(sent.shipName)
    }

    func testAddTripNormalizesDatesToStartOfDay() async throws {
        let fixture = makeFixture()
        let calendar = Calendar.current
        let startWithTime = try XCTUnwrap(calendar.date(bySettingHour: 15, minute: 30, second: 0, of: TestData.baseDate))
        let endWithTime = try XCTUnwrap(calendar.date(bySettingHour: 9, minute: 0, second: 0, of: TestData.baseDate.addingTimeInterval(7 * 86_400)))

        try await fixture.viewModel.addTrip(name: "Alaska", shipName: "", startDate: startWithTime, endDate: endWithTime)

        let sent = try XCTUnwrap(fixture.tripService.addedTrips.first)
        XCTAssertEqual(sent.startDate, calendar.startOfDay(for: startWithTime))
        XCTAssertEqual(sent.endDate, calendar.startOfDay(for: endWithTime))
    }

    // MARK: - Deleting

    func testDeleteTripRemovesItAndCancelsItsAlerts() async {
        let keep = TestData.trip(name: "Keep")
        let remove = TestData.trip(name: "Remove")
        let fixture = makeFixture(trips: [keep, remove])
        await fixture.viewModel.loadTrips()

        await fixture.viewModel.deleteTrip(remove)

        XCTAssertEqual(fixture.viewModel.state.value?.map(\.id), [keep.id])
        XCTAssertEqual(fixture.tripService.deletedIds, [remove.id])
        XCTAssertEqual(fixture.notifications.cancelledTripIds, [remove.id])
    }

    func testDeleteTripFailureKeepsTheListAndSetsActionError() async {
        let trip = TestData.trip()
        let fixture = makeFixture(trips: [trip])
        await fixture.viewModel.loadTrips()
        fixture.tripService.deleteError = URLError(.notConnectedToInternet)

        await fixture.viewModel.deleteTrip(trip)

        XCTAssertEqual(fixture.viewModel.state.value?.count, 1)
        XCTAssertNotNil(fixture.viewModel.actionError)
        XCTAssertTrue(fixture.notifications.cancelledTripIds.isEmpty)
    }
}
