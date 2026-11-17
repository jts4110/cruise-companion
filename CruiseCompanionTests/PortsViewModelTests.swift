//
//  PortsViewModelTests.swift
//  CruiseCompanionTests
//
import XCTest
@testable import CruiseCompanion

@MainActor
final class PortsViewModelTests: XCTestCase {

    private struct Fixture {
        let viewModel: PortsViewModel
        let portService: MockPortService
        let notifications: MockNotificationService
    }

    private func makeFixture(trip: Trip, ports: [AppPort] = [], authorized: Bool = true, denied: Bool = false) -> Fixture {
        let portService = MockPortService()
        portService.portsToReturn = ports
        let notifications = MockNotificationService()
        notifications.authorized = authorized
        notifications.denied = denied
        let viewModel = PortsViewModel(trip: trip, service: portService, notificationService: notifications)
        return Fixture(viewModel: viewModel, portService: portService, notifications: notifications)
    }

    private func addSamplePort(to viewModel: PortsViewModel, name: String = "Cozumel", notes: String = "") async throws {
        try await viewModel.addPort(
            name: name,
            country: "Mexico",
            latitude: 20.42,
            longitude: -86.92,
            timeZone: try XCTUnwrap(TimeZone(identifier: "America/Cancun")),
            arrivalAt: TestData.baseDate,
            allAboardAt: TestData.baseDate.addingTimeInterval(9 * 3_600),
            notes: notes
        )
    }

    // MARK: - Adding

    func testAddPortSchedulesAnAlertWhenNotificationsAreAllowed() async throws {
        let fixture = makeFixture(trip: TestData.trip())

        try await addSamplePort(to: fixture.viewModel)

        XCTAssertEqual(fixture.notifications.authorizationRequests, 1)
        XCTAssertEqual(fixture.notifications.scheduledPortIds.count, 1)
        XCTAssertFalse(fixture.viewModel.notificationsDenied)
    }

    func testAddPortSkipsAlertAndFlagsDeniedWhenPermissionRefused() async throws {
        let fixture = makeFixture(trip: TestData.trip(), authorized: false, denied: true)

        try await addSamplePort(to: fixture.viewModel)

        XCTAssertTrue(fixture.notifications.scheduledPortIds.isEmpty)
        XCTAssertTrue(fixture.viewModel.notificationsDenied)
    }

    func testAddPortTrimsNameAndTurnsBlankNotesIntoNil() async throws {
        let fixture = makeFixture(trip: TestData.trip())

        try await addSamplePort(to: fixture.viewModel, name: "  Cozumel  ", notes: "  \n ")

        let sent = try XCTUnwrap(fixture.portService.addedPorts.first)
        XCTAssertEqual(sent.name, "Cozumel")
        XCTAssertNil(sent.notes)
        XCTAssertEqual(sent.timeZone, "America/Cancun")
    }

    // MARK: - Editing

    func testUpdatePortReschedulesItsAlertAndRefreshesTheList() async throws {
        let trip = TestData.trip()
        let port = TestData.port(tripId: trip.id, name: "Cozumel")
        let fixture = makeFixture(trip: trip, ports: [port])

        try await fixture.viewModel.updatePort(
            port,
            name: "Renamed",
            arrivalAt: TestData.baseDate,
            allAboardAt: TestData.baseDate.addingTimeInterval(10 * 3_600),
            notes: "Meet at the pier"
        )

        XCTAssertEqual(fixture.notifications.scheduledPortIds, [port.id])
        XCTAssertEqual(fixture.viewModel.ports.first?.name, "Renamed")
        XCTAssertEqual(fixture.viewModel.ports.first?.notes, "Meet at the pier")
    }

    // MARK: - Deleting

    func testDeletePortCancelsItsAlertAndRemovesIt() async {
        let trip = TestData.trip()
        let port = TestData.port(tripId: trip.id)
        let fixture = makeFixture(trip: trip, ports: [port])
        await fixture.viewModel.loadPorts()

        await fixture.viewModel.deletePort(port)

        XCTAssertEqual(fixture.notifications.cancelledPortIds, [port.id])
        XCTAssertEqual(fixture.viewModel.ports.count, 0)
    }

    func testDeletePortFailureKeepsThePortAndSetsActionError() async {
        let trip = TestData.trip()
        let port = TestData.port(tripId: trip.id)
        let fixture = makeFixture(trip: trip, ports: [port])
        await fixture.viewModel.loadPorts()
        fixture.portService.deleteError = URLError(.notConnectedToInternet)

        await fixture.viewModel.deletePort(port)

        XCTAssertEqual(fixture.viewModel.ports.count, 1)
        XCTAssertNotNil(fixture.viewModel.actionError)
        XCTAssertTrue(fixture.notifications.cancelledPortIds.isEmpty)
    }

    // MARK: - Loading

    func testLoadPortsFailureSetsErrorState() async {
        let fixture = makeFixture(trip: TestData.trip())
        fixture.portService.fetchError = URLError(.notConnectedToInternet)

        await fixture.viewModel.loadPorts()

        XCTAssertNotNil(fixture.viewModel.state.error)
    }
}
