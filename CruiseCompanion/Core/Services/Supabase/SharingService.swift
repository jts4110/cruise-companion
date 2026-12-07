//
//  SharingService.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import Foundation
import Supabase

// The only class that talks to Supabase about trip sharing.
class SharingService: SharingServiceProtocol {

    // The trips shared with me, and my role on each. Cached so roles still work offline.
    func fetchMyMemberships() async throws -> [TripMember] {
        guard let userId = supabase.auth.currentUser?.id else { return [] }
        return try await cachedFetch(key: CacheKey.memberships, cache: CacheStore.shared) { () async throws -> [TripMember] in
            try await supabase
                .from("trip_members")
                .select()
                .eq("user_id", value: userId)
                .execute()
                .value
        }
    }

    func fetchMembers(tripId: UUID) async throws -> [TripMember] {
        try await supabase
            .from("trip_members")
            .select()
            .eq("trip_id", value: tripId)
            .order("created_at", ascending: true)
            .execute()
            .value
    }

    func createInvite(tripId: UUID, role: String) async throws -> TripInvite {
        try await supabase
            .from("trip_invites")
            .insert(NewTripInvite(tripId: tripId, role: role))
            .select()
            .single()
            .execute()
            .value
    }

    func removeMember(tripId: UUID, userId: UUID) async throws {
        try await supabase
            .from("trip_members")
            .delete()
            .eq("trip_id", value: tripId)
            .eq("user_id", value: userId)
            .execute()
    }

    // Calls the join_trip() database function, which checks the code and adds the member
    func joinTrip(code: String, displayName: String) async throws -> UUID {
        try await supabase
            .rpc("join_trip", params: ["invite_code": code, "member_name": displayName])
            .execute()
            .value
    }
}
