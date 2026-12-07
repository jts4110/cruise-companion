//
//  ShipPosition.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import Foundation

struct ShipPosition: Codable, Hashable {
    let name: String
    let mmsi: String?
    let latitude: Double
    let longitude: Double
    let speedKnots: Double?
    let course: Double?
    let navStatus: String?
    let updatedAt: Date?     // the Edge Function sends seconds since 1970
    let cached: Bool?        // true when the server reused a saved lookup
    let stale: Bool?         // true when this is the last known position, not a live one

    enum CodingKeys: String, CodingKey {
        case name, mmsi, latitude, longitude, course, cached, stale
        case speedKnots = "speed_knots"
        case navStatus = "nav_status"
        case updatedAt = "updated_at"
    }
}
