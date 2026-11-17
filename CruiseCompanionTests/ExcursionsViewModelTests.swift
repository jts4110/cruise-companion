//
//  ExcursionsViewModelTests.swift
//  CruiseCompanionTests
//
import XCTest
@testable import CruiseCompanion

@MainActor
final class ExcursionsViewModelTests: XCTestCase {

    private func makeViewModel(port: AppPort, excursions: [Excursion] = []) -> (viewModel: ExcursionsViewModel, service: MockExcursionService) {
        let service = MockExcursionService()
        service.excursionsToReturn = excursions
        return (ExcursionsViewModel(port: port, service: service), service)
    }

    func testBookedTotalCountsOnlyBookedExcursionsWithACost() async {
        let port = TestData.port()
        let (viewModel, _) = makeViewModel(port: port, excursions: [
            TestData.excursion(portId: port.id, title: "Booked A", cost: 50, isBooked: true),
            TestData.excursion(portId: port.id, title: "Not booked", cost: 100, isBooked: false),
            TestData.excursion(portId: port.id, title: "Booked, free", cost: nil, isBooked: true),
            TestData.excursion(portId: port.id, title: "Booked B", cost: 25.5, isBooked: true)
        ])

        await viewModel.load()

        XCTAssertEqual(viewModel.bookedTotal, 75.5, accuracy: 0.001)
    }

    func testToggleBookedRevertsWhenTheSaveFails() async {
        let port = TestData.port()
        let excursion = TestData.excursion(portId: port.id, isBooked: false)
        let (viewModel, service) = makeViewModel(port: port, excursions: [excursion])
        await viewModel.load()
        service.setBookedError = URLError(.notConnectedToInternet)

        await viewModel.toggleBooked(excursion)

        XCTAssertEqual(viewModel.excursions.first?.isBooked, false)
        XCTAssertNotNil(viewModel.actionError)
    }

    func testAddTrimsTitleAndTurnsBlankNotesIntoNil() async throws {
        let port = TestData.port()
        let (viewModel, service) = makeViewModel(port: port)

        try await viewModel.add(title: "  Snorkeling  ", startsAt: nil, cost: 49.99, notes: "   ")

        let sent = try XCTUnwrap(service.addedExcursions.first)
        XCTAssertEqual(sent.title, "Snorkeling")
        XCTAssertNil(sent.notes)
        XCTAssertEqual(sent.portId, port.id)
    }

    func testLoadFailureSetsErrorState() async {
        let (viewModel, service) = makeViewModel(port: TestData.port())
        service.fetchError = URLError(.notConnectedToInternet)

        await viewModel.load()

        XCTAssertNotNil(viewModel.state.error)
    }
}
