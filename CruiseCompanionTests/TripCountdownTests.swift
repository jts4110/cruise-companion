//
//  TripCountdownTests.swift
//  CruiseCompanionTests
//
import XCTest
@testable import CruiseCompanion

@MainActor
final class TripCountdownTests: XCTestCase {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? Date()
    }

    // A trip that sails December 1 and returns December 8
    private func makeTrip() -> Trip {
        Trip(
            id: UUID(),
            userId: UUID(),
            name: "Test Cruise",
            shipName: nil,
            startDate: date(2026, 12, 1),
            endDate: date(2026, 12, 8),
            coverPhotoPath: nil,
            createdAt: date(2026, 11, 1)
        )
    }

    func testDaysUntilDeparture() {
        XCTAssertEqual(makeTrip().countdownText(now: date(2026, 11, 19), calendar: calendar), "Departs in 12 days")
    }

    func testDayBeforeDeparture() {
        XCTAssertEqual(makeTrip().countdownText(now: date(2026, 11, 30), calendar: calendar), "Departs tomorrow")
    }

    func testDepartureDay() {
        XCTAssertEqual(makeTrip().countdownText(now: date(2026, 12, 1), calendar: calendar), "Departs today")
    }

    func testWhileSailing() {
        XCTAssertEqual(makeTrip().countdownText(now: date(2026, 12, 5), calendar: calendar), "Sailing now")
    }

    func testAfterReturning() {
        XCTAssertEqual(makeTrip().countdownText(now: date(2026, 12, 9), calendar: calendar), "Completed")
    }
}
