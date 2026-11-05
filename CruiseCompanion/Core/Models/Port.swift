//
//  Port.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import Foundation

// One port day on a trip.
struct Port: Codable, Identifiable, Hashable {
    let id: UUID
    let userId: UUID
    let tripId: UUID
    var name: String
    var country: String?
    var latitude: Double
    var longitude: Double
    var timeZone: String        // identifier
    var arrivalAt: Date
    var allAboardAt: Date
    var notes: String?
    let createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case tripId = "trip_id"
        case name
        case country
        case latitude
        case longitude
        case timeZone = "time_zone"
        case arrivalAt = "arrival_at"
        case allAboardAt = "all_aboard_at"
        case notes
        case createdAt = "created_at"
    }
}

extension Port {
    // The port's own time zone. All-aboard times must be shown and entered in this zone.
    var portTimeZone: TimeZone {
        TimeZone(identifier: timeZone) ?? .current
    }
}

// What is sent when adding a port. No id, userId, or createdAt because the
// database fills those in. tripId is needed so it knows which trip it belongs to.
struct NewPort: Codable {
    var tripId: UUID
    var name: String
    var country: String?
    var latitude: Double
    var longitude: Double
    var timeZone: String
    var arrivalAt: Date
    var allAboardAt: Date
    var notes: String?

    enum CodingKeys: String, CodingKey {
        case tripId = "trip_id"
        case name
        case country
        case latitude
        case longitude
        case timeZone = "time_zone"
        case arrivalAt = "arrival_at"
        case allAboardAt = "all_aboard_at"
        case notes
    }
}
