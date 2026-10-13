//
//  PortService.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import Foundation
import Supabase

// Same idea as TripService, but for ports. Placeholder for now.
class PortService: PortServiceProtocol {

    func fetchPorts(tripId: UUID) async throws -> [Port] {
        // TODO: Implement in Week 5
        fatalError("Not implemented")
    }

    func addPort(_ port: NewPort) async throws {
        // TODO: Implement in Week 5
        fatalError("Not implemented")
    }

    func deletePort(id: UUID) async throws {
        // TODO: Implement in Week 5
        fatalError("Not implemented")
    }
}
