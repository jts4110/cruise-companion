//
//  TripArchiveTests.swift
//  CruiseCompanionTests
//
//  Created by Jonathan Smith on 12/4/26.
//

import XCTest
@testable import CruiseCompanion

@MainActor
final class TripArchiveTests: XCTestCase {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    private func date(_ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12)) ?? Date()
    }

    private func trip(ending end: Date) -> Trip {
        TestData.trip().withDates(start: date(12, 1), end: end)
    }

    func testTripIsNotCompletedOnItsLastDay() {
        XCTAssertFalse(trip(ending: date(12, 8)).isCompleted(now: date(12, 8), calendar: calendar))
    }

    func testTripIsCompletedTheDayAfterItEnds() {
        XCTAssertTrue(trip(ending: date(12, 8)).isCompleted(now: date(12, 9), calendar: calendar))
    }

    func testTripThatHasNotStartedIsNotCompleted() {
        XCTAssertFalse(trip(ending: date(12, 8)).isCompleted(now: date(11, 20), calendar: calendar))
    }
}

private extension Trip {
    func withDates(start: Date, end: Date) -> Trip {
        var copy = self
        copy.startDate = start
        copy.endDate = end
        return copy
    }
}
