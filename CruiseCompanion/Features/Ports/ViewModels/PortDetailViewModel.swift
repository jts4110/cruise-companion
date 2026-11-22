//
//  PortDetailViewModel.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/27/26.
//

import Foundation
import Observation

@MainActor
@Observable
final class PortDetailViewModel {
    private(set) var forecast: LoadingState<DailyForecast> = .idle

    private let weatherService: any WeatherServiceProtocol

    // The default service is created here, inside the initializer, which runs on the main actor
    init(weatherService: (any WeatherServiceProtocol)? = nil) {
        self.weatherService = weatherService ?? OpenMeteoWeatherService()
    }

    func loadForecast(for port: Port) async {
        forecast = .loading
        do {
            // The forecast is for the arrival day on the PORT's calendar
            let result = try await weatherService.forecast(
                latitude: port.latitude,
                longitude: port.longitude,
                on: port.arrivalAt,
                timeZone: port.portTimeZone
            )
            forecast = .loaded(result)
        } catch is CancellationError {
            return
        } catch let urlError as URLError where urlError.code == .cancelled {
            return
        } catch {
            forecast = .error(error)
        }
    }

    // "Too far ahead" and "date has passed" are expected, not failures, so no retry button
    static func isExpectedGap(_ error: Error) -> Bool {
        guard let weatherError = error as? WeatherError else { return false }
        return weatherError != .invalidResponse
    }

    static func message(for error: Error) -> String {
        if let weatherError = error as? WeatherError {
            return weatherError.localizedDescription
        }
        return UserFacingError.message(for: error)
    }
}
