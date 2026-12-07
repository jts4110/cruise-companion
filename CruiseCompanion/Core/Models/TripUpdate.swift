//
//  TripUpdate.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/4/26.
//

import Foundation

// What is sent when editing a trip
struct TripUpdate: Encodable {
    var name: String
    var shipName: String?
    var startDate: Date
    var endDate: Date

    enum CodingKeys: String, CodingKey {
        case name
        case shipName = "ship_name"
        case startDate = "start_date"
        case endDate = "end_date"
    }

    // Always sends the ship name, even when empty, so clearing it really clears it
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encode(shipName, forKey: .shipName)
        try container.encode(startDate, forKey: .startDate)
        try container.encode(endDate, forKey: .endDate)
    }
}
