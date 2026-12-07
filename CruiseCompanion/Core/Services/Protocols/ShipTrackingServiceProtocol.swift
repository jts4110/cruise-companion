//
//  ShipTrackingServiceProtocol.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import Foundation

// Where a ship is right now. The provider sits behind a protocol, like the weather service.
protocol ShipTrackingServiceProtocol {
    func position(forShip name: String) async throws -> ShipPosition
}
