//
//  WeatherServiceProtocol.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import Foundation

// Weather sits behind a protocol so the provider can be swapped later
// The time zone is the port's, so "on date" means the port's local calendar day.
protocol WeatherServiceProtocol {
    func forecast(latitude: Double, longitude: Double, on date: Date, timeZone: TimeZone) async throws -> DailyForecast
}
