//
//  PackingServiceProtocol.swift
//  CruiseCompanion
//
import Foundation

protocol PackingServiceProtocol {
    func fetchItems(tripId: UUID) async throws -> [PackingItem]
    func addItem(_ item: NewPackingItem) async throws
    func addItems(_ items: [NewPackingItem]) async throws
    func setPacked(id: UUID, isPacked: Bool) async throws
    func deleteItem(id: UUID) async throws
}
