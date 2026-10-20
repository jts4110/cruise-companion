//
//  Trip.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import Foundation

// Matches the trips table in DATABASE_SCHEMA.md
struct Trip: Codable, Identifiable, Hashable {
    let id: UUID
    let userId: UUID
    var name: String
    var shipName: String?
    var startDate: Date
    var endDate: Date
    var coverPhotoPath: String?
    let createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case userId = "user_id"
        case name
        case shipName = "ship_name"
        case startDate = "start_date"
        case endDate = "end_date"
        case coverPhotoPath = "cover_photo_path"
        case createdAt = "created_at"
    }
}

// What we send when creating a trip. No id, userId, or createdAt because the
// database fills those in (user_id defaults to auth.uid()).
struct NewTrip: Codable {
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
}
