//
//  SupabaseShipTrackingService.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import Foundation
import Supabase

// Asks the ship-position Edge Function, which holds the AIS API key and caches results.
final class SupabaseShipTrackingService: ShipTrackingServiceProtocol {

    func position(forShip name: String) async throws -> ShipPosition {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .secondsSince1970

        return try await supabase.functions.invoke(
            "ship-position",
            options: FunctionInvokeOptions(body: ShipLookupRequest(name: name)),
            decoder: decoder
        )
    }
}

private struct ShipLookupRequest: Encodable {
    let name: String
}
