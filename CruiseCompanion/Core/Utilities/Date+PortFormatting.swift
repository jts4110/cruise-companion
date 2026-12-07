//
//  Date+PortFormatting.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/23/26.
//

import Foundation

extension Date {
    // Formats this moment in a specific time zone, for example "Oct 25, 2026 at 5:00 PM GMT+11"
    func portTimeString(in zone: TimeZone) -> String {
        let style = Date.FormatStyle(date: .abbreviated, time: .shortened, timeZone: zone)
            .timeZone(.specificName(.short))
        return formatted(style)
    }

    // Just the clock time on the port's clock, for example "5:00 PM"
    func portClockString(in zone: TimeZone) -> String {
        formatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: zone))
    }

    // Just the day on the port's calendar, for example "Mon, Dec 7"
    func portDayString(in zone: TimeZone) -> String {
        formatted(Date.FormatStyle(timeZone: zone).weekday(.abbreviated).month(.abbreviated).day())
    }
}
