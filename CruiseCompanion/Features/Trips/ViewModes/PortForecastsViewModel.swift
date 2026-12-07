//
//  PortForecastsViewModel.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/7/26.
//

import Foundation
import Observation

@MainActor
@Observable
final class PortForecastsViewModel {
    private(set) var forecasts: [UUID: DailyForecast] = [:]

    private let weatherService: any WeatherServiceProtocol

    // The default service is created here, inside the initializer, which runs on the main actor
    init(weatherService: (any WeatherServiceProtocol)? = nil) {
        self.weatherService = weatherService ?? OpenMeteoWeatherService()
    }

    // Only ports inside the forecast window get one. Failures are quietly skipped, since the
    // chips are a bonus and the port screen explains any problem in detail.
    func load(for ports: [Port]) async {
        let earliest = Date().addingTimeInterval(-86_400)
        let latest = Date().addingTimeInterval(15 * 86_400)

        for port in ports where forecasts[port.id] == nil {
            guard port.arrivalAt > earliest, port.arrivalAt < latest else { continue }
            if Task.isCancelled { return }
            if let forecast = try? await weatherService.forecast(
                latitude: port.latitude,
                longitude: port.longitude,
                on: port.arrivalAt,
                timeZone: port.portTimeZone
            ) {
                forecasts[port.id] = forecast
            }
        }
    }
}
