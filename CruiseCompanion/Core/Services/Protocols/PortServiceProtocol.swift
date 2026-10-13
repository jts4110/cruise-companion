//
//  PortServiceProtocol.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import Foundation

protocol PortServiceProtocol {
    func fetchPorts(tripId: UUID) async throws -> [Port]
    func addPort(_ port: NewPort) async throws
    func deletePort(id: UUID) async throws
}
