//
//  ShipTrackingViewModel.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import Foundation
import Observation
import Supabase

@MainActor
@Observable
final class ShipTrackingViewModel {
    private(set) var state: LoadingState<ShipPosition> = .idle

    let shipName: String
    private let service: any ShipTrackingServiceProtocol

    // The default service is created here, inside the initializer, which runs on the main actor
    init(shipName: String, service: (any ShipTrackingServiceProtocol)? = nil) {
        self.shipName = shipName
        self.service = service ?? SupabaseShipTrackingService()
    }

    func load() async {
        state = .loading
        do {
            state = .loaded(try await service.position(forShip: shipName))
        } catch is CancellationError {
            state = .idle
        } catch {
            state = .error(error)
        }
    }

    // The server explains what went wrong in plain words, so show that when it is available
    static func message(for error: Error) -> String {
        if case FunctionsError.httpError(_, let data) = error,
           let body = try? JSONDecoder().decode(ServerMessage.self, from: data) {
            return body.error
        }
        return UserFacingError.message(for: error)
    }
}

private struct ServerMessage: Decodable {
    let error: String
}
