//
//  TripServiceProtocol.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import Foundation

// The contract for anything that can manage trips. The real version talks to
// Supabase, but a test version could just use an array.
protocol TripServiceProtocol {
    func fetchTrips() async throws -> [Trip]
    func addTrip(_ trip: NewTrip) async throws
    func updateTrip(id: UUID, update: TripUpdate) async throws
    func deleteTrip(id: UUID) async throws
    func updateCoverPhotoPath(tripId: UUID, path: String) async throws
}
