//
//  ConfirmationReaderTests.swift
//  CruiseCompanionTests
//
//  Created by Jonathan Smith on 12/9/26.
//

import XCTest
@testable import CruiseCompanion

@MainActor
final class ConfirmationReaderTests: XCTestCase {

    private let sample = """
    SHIP: NORWEGIAN AQUA SAILING: 18-Jan-2026 to 25-Jan-2026 CATEGORY / STATEROOM: B4 / 15130
    ITINERARY: 7-DAY CARIBBEAN ROUND-TRIP MIAMI: BAHAMAS & DOMINICAN REPUBLIC
    EMBARKATION: MIAMI DISEMBARKATION: MIAMI
    INCLUDED
    2 x More at Sea™ Specialty Dining: 3 Meals
    3 x More at Sea™ Wi-Fi Package: 150 mins
    1 x Excursion Credit
    2 x More at Sea™ Beverage Package
    2 x US $37.50 On-Board Credit Certificate per cabin - Non-Refundable
    Full promotional terms and conditions can be reviewed at www.ncl.com/termsandconditions/promotions.
    Final Boarding Time Policy:
    Please be advised that on embarkation day, all guests must be onboard the ship no later than two (2) hours prior to the departure time noted on their cruise documents or they will not be permitted to sail.
    ITINERARY
    Day Date Arrive Time Day Date Depart Time Dock/Tender Port Guest(s)
    Sun 18-Jan 5:30 pm SHIP DEPARTS MIAMI, FLORIDA, US 1;2;3
    Mon 19-Jan AT SEA 1;2;3
    Tue 20-Jan 7:00 am Tue 20-Jan 4:00 pm Dock PUERTO PLATA, DOMINICAN REPUBLIC 1;2;3
    Wed 21-Jan 11:00 am Wed 21-Jan 7:00 pm Dock ST THOMAS 1;2;3
    Thu 22-Jan 6:00 am Thu 22-Jan 1:00 pm Dock TORTOLA, BRITISH VIRGIN ISLANDS 1;2;3
    Fri 23-Jan AT SEA 1;2;3
    Sat 24-Jan 9:00 am Sat 24-Jan 5:00 pm Tender GREAT STIRRUP CAY, BAHAMAS 1;2;3
    Sun 25-Jan 7:00 am SHIP ARRIVES AT MIAMI, FLORIDA, US 1;2;3
    """

    func testReadsShipAndTripTitle() throws {
        let result = try XCTUnwrap(ConfirmationReader.read(sample))
        XCTAssertEqual(result.shipName, "Norwegian Aqua")
        XCTAssertEqual(result.tripTitle?.lowercased(), "7-day caribbean round-trip miami")
    }

    func testReadsFiveStopsAndSkipsSeaDaysAndTheFinalArrival() throws {
        let result = try XCTUnwrap(ConfirmationReader.read(sample))
        XCTAssertEqual(result.stops.map(\.name), [
            "Miami, Florida, US",
            "Puerto Plata, Dominican Republic",
            "St Thomas",
            "Tortola, British Virgin Islands",
            "Great Stirrup Cay, Bahamas"
        ])
    }

    func testReadsTimesAndPortTypes() throws {
        let result = try XCTUnwrap(ConfirmationReader.read(sample))

        XCTAssertTrue(result.stops[0].isEmbarkation)
        XCTAssertNil(result.stops[0].arrivalMinutes)
        XCTAssertEqual(result.stops[0].departureMinutes, 17 * 60 + 30)

        XCTAssertEqual(result.stops[1].arrivalMinutes, 7 * 60)
        XCTAssertEqual(result.stops[1].departureMinutes, 16 * 60)
        XCTAssertEqual(result.stops[2].arrivalMinutes, 11 * 60)

        XCTAssertFalse(result.stops[1].isTender)
        XCTAssertTrue(result.stops[4].isTender)
    }

    func testTakesTheYearFromTheSailingDates() throws {
        let result = try XCTUnwrap(ConfirmationReader.read(sample))
        XCTAssertEqual(result.sailingStart, RawDay(year: 2026, month: 1, day: 18))
        XCTAssertEqual(result.sailingEnd, RawDay(year: 2026, month: 1, day: 25))
        XCTAssertTrue(result.stops.allSatisfy { $0.year == 2026 && $0.month == 1 })
    }

    func testReadsTheBoardingRule() throws {
        let result = try XCTUnwrap(ConfirmationReader.read(sample))
        XCTAssertEqual(result.boardingLeadMinutes, 120)
    }

    func testReadsTheIncludedList() throws {
        let perks = try XCTUnwrap(ConfirmationReader.read(sample)).perks
        XCTAssertEqual(perks.count, 5)

        XCTAssertEqual(perks[0].title, "More at Sea Specialty Dining")
        XCTAssertEqual(perks[0].detail, "3 Meals")
        XCTAssertEqual(perks[0].quantity, 2)

        XCTAssertEqual(perks[1].detail, "150 mins")
        XCTAssertEqual(perks[1].quantity, 3)

        XCTAssertEqual(perks[2].title, "Excursion Credit")
        XCTAssertNil(perks[2].detail)
        XCTAssertEqual(perks[2].quantity, 1)
    }

    func testIgnoresTextThatIsNotAConfirmation() {
        XCTAssertNil(ConfirmationReader.read("Hello, this is not an itinerary."))
        XCTAssertTrue(ConfirmationReader.perks(in: "Nothing included here").isEmpty)
    }

    func testEmbarkationUsesTheCruiseLinesBoardingRule() throws {
        let result = try XCTUnwrap(ConfirmationReader.read(sample))
        let zone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))

        let times = try XCTUnwrap(ImportItineraryViewModel.times(
            for: result.stops[0],
            in: zone,
            leadMinutes: 30,
            embarkLeadMinutes: result.boardingLeadMinutes
        ))

        // Departure is 5:30 PM, so everyone must be onboard by 3:30 PM, not 5:00 PM
        XCTAssertEqual(times.allAboard.formatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: zone).locale(Locale(identifier: "en_US"))), "3:30 PM")
    }
}
