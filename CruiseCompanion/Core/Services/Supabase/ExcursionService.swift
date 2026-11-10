//
//  ExcursionService.swift
//  CruiseCompanion
//
import Foundation
import Supabase

// The only class that talks to Supabase about excursions.
class ExcursionService: ExcursionServiceProtocol {

    func fetchExcursions(portId: UUID) async throws -> [Excursion] {
        try await supabase
            .from("excursions")
            .select()
            .eq("port_id", value: portId)
            .order("starts_at", ascending: true)
            .execute()
            .value
    }

    func addExcursion(_ excursion: NewExcursion) async throws {
        try await supabase
            .from("excursions")
            .insert(excursion)
            .execute()
    }

    func setBooked(id: UUID, isBooked: Bool) async throws {
        try await supabase
            .from("excursions")
            .update(BookedUpdate(isBooked: isBooked))
            .eq("id", value: id)
            .execute()
    }

    func deleteExcursion(id: UUID) async throws {
        try await supabase
            .from("excursions")
            .delete()
            .eq("id", value: id)
            .execute()
    }
}

private struct BookedUpdate: Encodable {
    let isBooked: Bool

    enum CodingKeys: String, CodingKey {
        case isBooked = "is_booked"
    }
}
