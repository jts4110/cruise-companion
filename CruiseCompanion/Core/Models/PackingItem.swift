//
//  PackingItem.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import Foundation

// One line on a trip's packing checklist. Matches the packing_items table.
struct PackingItem: Codable, Identifiable {
    let id: UUID
    let userId: UUID
    let tripId: UUID
    var title: String
    var category: String?
    var isPacked: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case tripId = "trip_id"
        case title
        case category
        case isPacked = "is_packed"
    }
}

struct NewPackingItem: Codable {
    var tripId: UUID
    var title: String
    var category: String?

    enum CodingKeys: String, CodingKey {
        case tripId = "trip_id"
        case title
        case category
    }
}
