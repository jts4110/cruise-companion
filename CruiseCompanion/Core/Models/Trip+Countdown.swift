//
//  Trip+Countdown.swift
//  CruiseCompanion
//
import Foundation

extension Trip {
    // A short status for the trips list, such as "Departs in 12 days" or "Sailing now"
    func countdownText(now: Date = Date(), calendar: Calendar = .current) -> String {
        let today = calendar.startOfDay(for: now)
        let start = calendar.startOfDay(for: startDate)
        let end = calendar.startOfDay(for: endDate)

        if today > end { return "Completed" }
        if today > start { return "Sailing now" }
        if today == start { return "Departs today" }

        let days = calendar.dateComponents([.day], from: today, to: start).day ?? 0
        return days == 1 ? "Departs tomorrow" : "Departs in \(days) days"
    }
}
