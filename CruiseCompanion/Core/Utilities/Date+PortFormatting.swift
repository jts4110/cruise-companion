//
//  Date+PortFormatting.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/23/26.
//

import Foundation

extension Date {
    // Formats this in a specific time zone, for example Oct 25, 2026 at 5:00 PM GMT+11
    func portTimeString(in zone: TimeZone) -> String {
        let style = Date.FormatStyle(date: .abbreviated, time: .shortened, timeZone: zone)
            .timeZone(.specificName(.short))
        return formatted(style)
    }
}
