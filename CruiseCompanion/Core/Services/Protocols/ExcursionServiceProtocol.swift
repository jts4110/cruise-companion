//
//  ExcursionServiceProtocol.swift
//  CruiseCompanion
//
import Foundation

protocol ExcursionServiceProtocol {
    func fetchExcursions(portId: UUID) async throws -> [Excursion]
    func addExcursion(_ excursion: NewExcursion) async throws
    func setBooked(id: UUID, isBooked: Bool) async throws
    func deleteExcursion(id: UUID) async throws
}
