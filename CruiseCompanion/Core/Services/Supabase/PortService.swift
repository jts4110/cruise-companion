//
//  PortService.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import Foundation
import Supabase

// The only class that talks to Supabase about ports.
// RLS filters rows to the signed-in user, and user_id fills in automatically.
class PortService: PortServiceProtocol {

    func fetchPorts(tripId: UUID) async throws -> [Port] {
        try await supabase
            .from("ports")
            .select()
            .eq("trip_id", value: tripId)
            .order("arrival_at", ascending: true)
            .execute()
            .value
    }

    func addPort(_ port: NewPort) async throws {
        try await supabase
            .from("ports")
            .insert(port)
            .execute()
    }

    func deletePort(id: UUID) async throws {
        try await supabase
            .from("ports")
            .delete()
            .eq("id", value: id)
            .execute()
    }
}
