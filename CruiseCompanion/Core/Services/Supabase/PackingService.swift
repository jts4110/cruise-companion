//
//  PackingService.swift
//  CruiseCompanion
//
import Foundation
import Supabase

// The only class that talks to Supabase about packing items.
class PackingService: PackingServiceProtocol {

    func fetchItems(tripId: UUID) async throws -> [PackingItem] {
        try await supabase
            .from("packing_items")
            .select()
            .eq("trip_id", value: tripId)
            .order("title", ascending: true)
            .execute()
            .value
    }

    func addItem(_ item: NewPackingItem) async throws {
        try await supabase
            .from("packing_items")
            .insert(item)
            .execute()
    }

    func addItems(_ items: [NewPackingItem]) async throws {
        try await supabase
            .from("packing_items")
            .insert(items)
            .execute()
    }

    func setPacked(id: UUID, isPacked: Bool) async throws {
        try await supabase
            .from("packing_items")
            .update(PackedUpdate(isPacked: isPacked))
            .eq("id", value: id)
            .execute()
    }

    func deleteItem(id: UUID) async throws {
        try await supabase
            .from("packing_items")
            .delete()
            .eq("id", value: id)
            .execute()
    }
}

private struct PackedUpdate: Encodable {
    let isPacked: Bool

    enum CodingKeys: String, CodingKey {
        case isPacked = "is_packed"
    }
}
