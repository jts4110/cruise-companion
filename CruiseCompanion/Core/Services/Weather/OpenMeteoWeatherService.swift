//
//  OpenMeteoWeatherService.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/22/26.
//

import Foundation

enum WeatherError: LocalizedError {
    case dateInPast
    case outOfRange
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .dateInPast:
            return "No forecast is available for past dates."
        case .outOfRange:
            return "Forecast available closer to the date."
        case .invalidResponse:
            return "The weather service returned an unexpected response."
        }
    }
}

// The only class that talks to Open-Meteo. No API key needed.
final class OpenMeteoWeatherService: WeatherServiceProtocol {
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func forecast(latitude: Double, longitude: Double, on date: Date, timeZone: TimeZone) async throws -> DailyForecast {
        // The port's local calendar day
        let targetDay = Self.dayString(for: date, in: timeZone)

        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(latitude)),
            URLQueryItem(name: "longitude", value: String(longitude)),
            URLQueryItem(name: "daily", value: "temperature_2m_max,temperature_2m_min,precipitation_probability_max,weather_code"),
            URLQueryItem(name: "temperature_unit", value: "fahrenheit"),
            URLQueryItem(name: "timezone", value: "auto"),   // daily dates come back in the port's local time
            URLQueryItem(name: "forecast_days", value: "16")
        ]
        guard let url = components.url else { throw WeatherError.invalidResponse }

        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw WeatherError.invalidResponse
        }

        let daily = try JSONDecoder().decode(Response.self, from: data).daily

        guard let index = daily.time.firstIndex(of: targetDay) else {
            // yyyy-MM-dd strings sort in date order, so a plain comparison works
            if let first = daily.time.first, targetDay < first {
                throw WeatherError.dateInPast
            }
            throw WeatherError.outOfRange
        }

        guard index < daily.highs.count, index < daily.lows.count, index < daily.codes.count,
              let high = daily.highs[index],
              let low = daily.lows[index],
              let code = daily.codes[index] else {
            throw WeatherError.outOfRange
        }
        let rain = index < daily.rain.count ? (daily.rain[index] ?? 0) : 0

        return DailyForecast(
            date: date,
            highF: high,
            lowF: low,
            rainChance: Int(rain.rounded()),
            conditionCode: code
        )
    }

    // Builds yyyy-MM-dd from the calendar day in the given time zone
    static func dayString(for date: Date, in timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    // Matches Open-Meteo's JSON. Values can be null, so the arrays hold optionals.
    private struct Response: Decodable {
        let daily: Daily

        struct Daily: Decodable {
            let time: [String]
            let highs: [Double?]
            let lows: [Double?]
            let rain: [Double?]
            let codes: [Int?]

            enum CodingKeys: String, CodingKey {
                case time
                case highs = "temperature_2m_max"
                case lows = "temperature_2m_min"
                case rain = "precipitation_probability_max"
                case codes = "weather_code"
            }
        }
    }
}
