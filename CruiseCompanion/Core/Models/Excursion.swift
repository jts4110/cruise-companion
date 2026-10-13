//
//  Excursion.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import Foundation

// A planned activity at a port. Matches the excursions table.
struct Excursion: Codable, Identifiable {
    let id: UUID
    let userId: UUID
    let portId: UUID
    var title: String
    var startsAt: Date?
    var cost: Double?
    var isBooked: Bool
    var notes: String?

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case portId = "port_id"
        case title
        case startsAt = "starts_at"
        case cost
        case isBooked = "is_booked"
        case notes
    }
}

struct NewExcursion: Codable {
    var portId: UUID
    var title: String
    var startsAt: Date?
    var cost: Double?
    var isBooked: Bool = false
    var notes: String?

    enum CodingKeys: String, CodingKey {
        case portId = "port_id"
        case title
        case startsAt = "starts_at"
        case cost
        case isBooked = "is_booked"
        case notes
    }
}
