//
//  TripService.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import Foundation
import Supabase

// The only class that talks to Supabase about trips.
// RLS filters rows to the signed-in user, and user_id fills in automatically.
class TripService: TripServiceProtocol {

    func fetchTrips() async throws -> [Trip] {
        try await supabase
            .from("trips")
            .select()
            .order("start_date", ascending: true)
            .execute()
            .value
    }

    func addTrip(_ trip: NewTrip) async throws {
        try await supabase
            .from("trips")
            .insert(trip)
            .execute()
    }

    func updateTrip(id: UUID, update: TripUpdate) async throws {
        try await supabase
            .from("trips")
            .update(update)
            .eq("id", value: id)
            .execute()
    }

    func deleteTrip(id: UUID) async throws {
        try await supabase
            .from("trips")
            .delete()
            .eq("id", value: id)
            .execute()
    }

    func updateCoverPhotoPath(tripId: UUID, path: String) async throws {
        try await supabase
            .from("trips")
            .update(CoverPhotoUpdate(path: path))
            .eq("id", value: tripId)
            .execute()
    }
}

private struct CoverPhotoUpdate: Encodable {
    let path: String

    enum CodingKeys: String, CodingKey {
        case path = "cover_photo_path"
    }
}
