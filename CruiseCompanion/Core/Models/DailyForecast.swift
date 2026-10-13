//
//  DailyForecast.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import Foundation

// A single day's forecast, kept simple so any weather provider can fill it in
struct DailyForecast {
    let date: Date
    let highF: Double
    let lowF: Double
    let rainChance: Int      // percent
    let conditionCode: Int   // weather code, mapped to an icon in the view
}
