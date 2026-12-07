//
//  TripMember.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import Foundation

struct TripMember: Codable, Identifiable, Hashable {
    let tripId: UUID
    let userId: UUID
    var role: String            // "viewer" or "editor"
    var displayName: String?
    let createdAt: Date

    var id: UUID { userId }

    enum CodingKeys: String, CodingKey {
        case tripId = "trip_id"
        case userId = "user_id"
        case role
        case displayName = "display_name"
        case createdAt = "created_at"
    }
}

struct TripInvite: Codable, Identifiable, Hashable {
    let id: UUID
    let tripId: UUID
    let code: String
    var role: String
    let expiresAt: Date

    enum CodingKeys: String, CodingKey {
        case id
        case tripId = "trip_id"
        case code
        case role
        case expiresAt = "expires_at"
    }
}

struct NewTripInvite: Codable {
    var tripId: UUID
    var role: String

    enum CodingKeys: String, CodingKey {
        case tripId = "trip_id"
        case role
    }
}

// What the signed-in user is allowed to do on one trip
enum TripAccess: Equatable {
    case owner, editor, viewer

    var canEdit: Bool { self != .viewer }
    var isOwner: Bool { self == .owner }
}
