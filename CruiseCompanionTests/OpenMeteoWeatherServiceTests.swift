//
//  OpenMeteoWeatherServiceTests.swift
//  CruiseCompanionTests
//
import XCTest
@testable import CruiseCompanion

// Replaces the real network so these tests never leave the machine
nonisolated final class StubURLProtocol: URLProtocol {
    nonisolated(unsafe) static var statusCode = 200
    nonisolated(unsafe) static var body = Data()
    nonisolated(unsafe) static var lastURL: URL?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.lastURL = request.url
        let response = HTTPURLResponse(
            url: request.url ?? URL(fileURLWithPath: "/"),
            statusCode: Self.statusCode,
            httpVersion: nil,
            headerFields: nil
        )
        if let response {
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        }
        client?.urlProtocol(self, didLoad: Self.body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() { }
}

private let sampleForecastJSON = Data("""
{
  "daily": {
    "time": ["2026-11-07", "2026-11-08", "2026-11-09"],
    "temperature_2m_max": [80.1, 83.5, 79.0],
    "temperature_2m_min": [72.0, 73.2, 71.5],
    "precipitation_probability_max": [10, 95, 40],
    "weather_code": [1, 81, 3]
  }
}
""".utf8)

@MainActor
final class OpenMeteoWeatherServiceTests: XCTestCase {

    private func makeService() -> OpenMeteoWeatherService {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return OpenMeteoWeatherService(session: URLSession(configuration: configuration))
    }

    private func utcDate(_ iso: String) -> Date {
        ISO8601DateFormatter().date(from: iso) ?? Date()
    }

    private var utc: TimeZone {
        TimeZone(secondsFromGMT: 0) ?? .current
    }

    private func assertForecastThrows(
        _ expected: WeatherError,
        on day: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        do {
            _ = try await makeService().forecast(latitude: 0, longitude: 0, on: utcDate(day), timeZone: utc)
            XCTFail("Expected \(expected) to be thrown", file: file, line: line)
        } catch let error as WeatherError {
            XCTAssertEqual(error, expected, file: file, line: line)
        } catch {
            XCTFail("Unexpected error: \(error)", file: file, line: line)
        }
    }

    func testForecastReturnsTheMatchingDay() async throws {
        StubURLProtocol.statusCode = 200
        StubURLProtocol.body = sampleForecastJSON

        let forecast = try await makeService().forecast(
            latitude: 18.4,
            longitude: -77.1,
            on: utcDate("2026-11-08T12:00:00Z"),
            timeZone: utc
        )

        XCTAssertEqual(forecast.highF, 83.5, accuracy: 0.001)
        XCTAssertEqual(forecast.lowF, 73.2, accuracy: 0.001)
        XCTAssertEqual(forecast.rainChance, 95)
        XCTAssertEqual(forecast.conditionCode, 81)
    }

    func testDateBeforeTheForecastWindowThrowsDateInPast() async {
        StubURLProtocol.statusCode = 200
        StubURLProtocol.body = sampleForecastJSON

        await assertForecastThrows(.dateInPast, on: "2026-11-01T12:00:00Z")
    }

    func testDateAfterTheForecastWindowThrowsOutOfRange() async {
        StubURLProtocol.statusCode = 200
        StubURLProtocol.body = sampleForecastJSON

        await assertForecastThrows(.outOfRange, on: "2026-12-30T12:00:00Z")
    }

    func testServerErrorThrowsInvalidResponse() async {
        StubURLProtocol.statusCode = 500
        StubURLProtocol.body = Data()

        await assertForecastThrows(.invalidResponse, on: "2026-11-08T12:00:00Z")
    }

    func testRequestAsksForFahrenheitAndTheLocalTimeZone() async throws {
        StubURLProtocol.statusCode = 200
        StubURLProtocol.body = sampleForecastJSON

        _ = try await makeService().forecast(
            latitude: 18.4,
            longitude: -77.1,
            on: utcDate("2026-11-08T12:00:00Z"),
            timeZone: utc
        )

        let url = try XCTUnwrap(StubURLProtocol.lastURL?.absoluteString)
        XCTAssertTrue(url.contains("temperature_unit=fahrenheit"))
        XCTAssertTrue(url.contains("timezone=auto"))
        XCTAssertTrue(url.contains("latitude=18.4"))
    }
}
