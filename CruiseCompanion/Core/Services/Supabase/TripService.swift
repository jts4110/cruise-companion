//
//  TripService.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import Foundation
import Supabase

// The only class that will talk to Supabase about trips. Placeholder for now.
class TripService: TripServiceProtocol {

    func fetchTrips() async throws -> [Trip] {
        // TODO: Implement in Week 4
        fatalError("Not implemented")
    }

    func addTrip(_ trip: NewTrip) async throws {
        // TODO: Implement in Week 4
        fatalError("Not implemented")
    }

    func deleteTrip(id: UUID) async throws {
        // TODO: Implement in Week 4
        fatalError("Not implemented")
    }
}
