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

    // Every port the signed-in user owns, used to rebuild alerts
    func fetchAllPorts() async throws -> [Port] {
        try await supabase
            .from("ports")
            .select()
            .order("all_aboard_at", ascending: true)
            .execute()
            .value
    }

    // Returns the saved row so the caller has its id
    func addPort(_ port: NewPort) async throws -> Port {
        try await supabase
            .from("ports")
            .insert(port)
            .select()
            .single()
            .execute()
            .value
    }

    func updatePort(id: UUID, update: PortUpdate) async throws -> Port {
        try await supabase
            .from("ports")
            .update(update)
            .eq("id", value: id)
            .select()
            .single()
            .execute()
            .value
    }

    func deletePort(id: UUID) async throws {
        try await supabase
            .from("ports")
            .delete()
            .eq("id", value: id)
            .execute()
    }
}
