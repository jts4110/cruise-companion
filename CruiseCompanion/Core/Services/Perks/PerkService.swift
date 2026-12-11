//
//  PerkService.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/9/26.
//

import Foundation
import Supabase

protocol PerkServiceProtocol {
    func fetchPerks(tripId: UUID) async throws -> [TripPerk]
    func addPerk(_ perk: NewTripPerk) async throws
    func addPerks(_ perks: [NewTripPerk]) async throws
    func setUsedCount(id: UUID, count: Int) async throws
    func deletePerk(id: UUID) async throws
}

// The only class that talks to Supabase about included items.
// RLS decides who can see and change them, and user_id fills in automatically.
class PerkService: PerkServiceProtocol {

    func fetchPerks(tripId: UUID) async throws -> [TripPerk] {
        try await supabase
            .from("trip_perks")
            .select()
            .eq("trip_id", value: tripId)
            .order("created_at", ascending: true)
            .execute()
            .value
    }

    func addPerk(_ perk: NewTripPerk) async throws {
        try await supabase
            .from("trip_perks")
            .insert(perk)
            .execute()
    }

    func addPerks(_ perks: [NewTripPerk]) async throws {
        guard !perks.isEmpty else { return }
        try await supabase
            .from("trip_perks")
            .insert(perks)
            .execute()
    }

    func setUsedCount(id: UUID, count: Int) async throws {
        try await supabase
            .from("trip_perks")
            .update(UsedCountUpdate(usedCount: count))
            .eq("id", value: id)
            .execute()
    }

    func deletePerk(id: UUID) async throws {
        try await supabase
            .from("trip_perks")
            .delete()
            .eq("id", value: id)
            .execute()
    }
}

private struct UsedCountUpdate: Encodable {
    let usedCount: Int

    enum CodingKeys: String, CodingKey {
        case usedCount = "used_count"
    }
}

// Ships have little or no signal, so the list is saved on the phone and works offline too
extension CacheKey {
    static func perks(_ tripId: UUID) -> String { "perks:\(tripId.uuidString)" }
}

final class CachingPerkService: PerkServiceProtocol {
    private let remote: any PerkServiceProtocol
    private let cache: CacheStore

    init(remote: (any PerkServiceProtocol)? = nil, cache: CacheStore? = nil) {
        self.remote = remote ?? PerkService()
        self.cache = cache ?? CacheStore.shared
    }

    func fetchPerks(tripId: UUID) async throws -> [TripPerk] {
        try await cachedFetch(key: CacheKey.perks(tripId), cache: cache) {
            try await remote.fetchPerks(tripId: tripId)
        }
    }

    func addPerk(_ perk: NewTripPerk) async throws {
        try await remote.addPerk(perk)
    }

    func addPerks(_ perks: [NewTripPerk]) async throws {
        try await remote.addPerks(perks)
    }

    func setUsedCount(id: UUID, count: Int) async throws {
        try await remote.setUsedCount(id: id, count: count)
    }

    func deletePerk(id: UUID) async throws {
        try await remote.deletePerk(id: id)
    }
}
