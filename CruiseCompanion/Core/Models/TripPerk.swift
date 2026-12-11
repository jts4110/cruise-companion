//
//  TripPerk.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/9/26.
//

import Foundation

// One thing included with a cruise, such as "2 × Specialty Dining", with a count of how many are used
struct TripPerk: Codable, Identifiable, Hashable {
    let id: UUID
    let tripId: UUID
    var title: String
    var detail: String?
    var quantity: Int
    var usedCount: Int

    enum CodingKeys: String, CodingKey {
        case id, title, detail, quantity
        case tripId = "trip_id"
        case usedCount = "used_count"
    }
}

struct NewTripPerk: Encodable {
    let tripId: UUID
    let title: String
    let detail: String?
    let quantity: Int

    enum CodingKeys: String, CodingKey {
        case title, detail, quantity
        case tripId = "trip_id"
    }
}
