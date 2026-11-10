//
//  PortServiceProtocol.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import Foundation

protocol PortServiceProtocol {
    func fetchPorts(tripId: UUID) async throws -> [Port]
    func fetchAllPorts() async throws -> [Port]
    func addPort(_ port: NewPort) async throws -> Port
    func updatePort(id: UUID, update: PortUpdate) async throws -> Port
    func deletePort(id: UUID) async throws
}
