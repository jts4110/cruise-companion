//
//  UtilityTests.swift
//  CruiseCompanionTests
//
import XCTest
@testable import CruiseCompanion

@MainActor
final class UtilityTests: XCTestCase {

    private func utcDate(_ iso: String) -> Date {
        ISO8601DateFormatter().date(from: iso) ?? Date()
    }

    // MARK: - Time zones

    func testDayStringUsesThePortsCalendarDay() throws {
        // The same instant is a different calendar day depending on where you stand
        let moment = utcDate("2026-11-08T03:00:00Z")
        let sydney = try XCTUnwrap(TimeZone(identifier: "Australia/Sydney"))
        let honolulu = try XCTUnwrap(TimeZone(identifier: "Pacific/Honolulu"))
        let utc = try XCTUnwrap(TimeZone(secondsFromGMT: 0))

        XCTAssertEqual(OpenMeteoWeatherService.dayString(for: moment, in: sydney), "2026-11-08")
        XCTAssertEqual(OpenMeteoWeatherService.dayString(for: moment, in: honolulu), "2026-11-07")
        XCTAssertEqual(OpenMeteoWeatherService.dayString(for: moment, in: utc), "2026-11-08")
    }

    func testPortTimeZoneFallsBackToCurrentForUnknownIdentifier() {
        let port = TestData.port(timeZone: "Not/AZone")

        XCTAssertEqual(port.portTimeZone.identifier, TimeZone.current.identifier)
    }

    func testPortTimeZoneUsesTheStoredIdentifier() {
        let port = TestData.port(timeZone: "America/Cancun")

        XCTAssertEqual(port.portTimeZone.identifier, "America/Cancun")
    }

    // MARK: - Forecast display

    func testForecastConditionTextAndSymbolForKnownCodes() {
        let clear = DailyForecast(date: TestData.baseDate, highF: 80, lowF: 70, rainChance: 0, conditionCode: 0)
        let showers = DailyForecast(date: TestData.baseDate, highF: 80, lowF: 70, rainChance: 90, conditionCode: 81)

        XCTAssertEqual(clear.conditionText, "Clear sky")
        XCTAssertEqual(clear.conditionSymbol, "sun.max")
        XCTAssertEqual(showers.conditionText, "Rain showers")
        XCTAssertEqual(showers.conditionSymbol, "cloud.heavyrain")
    }

    func testForecastConditionFallsBackForUnknownCode() {
        let unknown = DailyForecast(date: TestData.baseDate, highF: 80, lowF: 70, rainChance: 0, conditionCode: 999)

        XCTAssertEqual(unknown.conditionText, "Unknown conditions")
        XCTAssertEqual(unknown.conditionSymbol, "questionmark.circle")
    }

    // MARK: - Encoding

    func testPortUpdateAlwaysSendsNotesSoTheyCanBeCleared() throws {
        let update = PortUpdate(name: "Cozumel", arrivalAt: TestData.baseDate, allAboardAt: TestData.baseDate, notes: nil)

        let data = try JSONEncoder().encode(update)
        let json = try XCTUnwrap(String(data: data, encoding: .utf8))

        XCTAssertTrue(json.contains("\"notes\":null"))
        XCTAssertTrue(json.contains("\"all_aboard_at\""))
    }

    // MARK: - Error handling

    func testExpectedWeatherGapsDoNotOfferRetry() {
        XCTAssertTrue(PortDetailViewModel.isExpectedGap(WeatherError.outOfRange))
        XCTAssertTrue(PortDetailViewModel.isExpectedGap(WeatherError.dateInPast))
    }

    func testRealFailuresOfferRetry() {
        XCTAssertFalse(PortDetailViewModel.isExpectedGap(WeatherError.invalidResponse))
        XCTAssertFalse(PortDetailViewModel.isExpectedGap(URLError(.notConnectedToInternet)))
    }

    func testNetworkErrorsGetAFriendlyMessage() {
        let message = UserFacingError.message(for: URLError(.notConnectedToInternet))

        XCTAssertEqual(message, "Network error. Check your connection and try again.")
    }

    func testUnknownErrorsGetAGenericMessage() {
        let message = UserFacingError.message(for: NSError(domain: "test", code: 1))

        XCTAssertEqual(message, "Something went wrong. Please try again.")
    }
}
