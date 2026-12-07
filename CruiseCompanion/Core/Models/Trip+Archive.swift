//
//  Trip+Archive.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/4/26.
//

import Foundation

extension Trip {
    // A trip is archived automatically once its last day has passed
    func isCompleted(now: Date = Date(), calendar: Calendar = .current) -> Bool {
        calendar.startOfDay(for: now) > calendar.startOfDay(for: endDate)
    }
}
