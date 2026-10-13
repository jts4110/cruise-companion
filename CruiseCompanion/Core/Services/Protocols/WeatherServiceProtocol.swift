//
//  WeatherServiceProtocol.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import Foundation

// Weather sits behind a protocol so the provider can be swapped later
// (Open-Meteo now, WeatherKit maybe later) without touching any view model.
protocol WeatherServiceProtocol {
    func forecast(latitude: Double, longitude: Double, on date: Date) async throws -> DailyForecast
}
