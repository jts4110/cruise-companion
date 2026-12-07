//
//  SharingServiceProtocol.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import Foundation

protocol SharingServiceProtocol {
    func fetchMyMemberships() async throws -> [TripMember]
    func fetchMembers(tripId: UUID) async throws -> [TripMember]
    func createInvite(tripId: UUID, role: String) async throws -> TripInvite
    func removeMember(tripId: UUID, userId: UUID) async throws
    func joinTrip(code: String, displayName: String) async throws -> UUID
}
