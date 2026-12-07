//
//  CacheStore.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import Foundation
import SwiftData

// Reads and writes snapshots off the main thread. Only plain Data crosses into this actor.
@ModelActor
actor CacheStore {
    func save(_ data: Data, forKey key: String) {
        let descriptor = FetchDescriptor<CachedSnapshot>(predicate: #Predicate { $0.key == key })
        if let existing = try? modelContext.fetch(descriptor).first {
            existing.data = data
            existing.savedAt = Date()
        } else {
            modelContext.insert(CachedSnapshot(key: key, data: data))
        }
        try? modelContext.save()
    }

    func data(forKey key: String) -> Data? {
        let descriptor = FetchDescriptor<CachedSnapshot>(predicate: #Predicate { $0.key == key })
        return try? modelContext.fetch(descriptor).first?.data
    }

    // Used when the user signs out, so the next person never sees this user's data
    func clear() {
        try? modelContext.delete(model: CachedSnapshot.self)
        try? modelContext.save()
    }
}

extension CacheStore {
    static let shared: CacheStore = {
        let schema = Schema([CachedSnapshot.self])
        if let container = try? ModelContainer(for: schema, configurations: [ModelConfiguration(schema: schema)]) {
            return CacheStore(modelContainer: container)
        }
        // If the saved store cannot be opened, fall back to a temporary in-memory cache
        let fallback = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        guard let container = try? ModelContainer(for: schema, configurations: [fallback]) else {
            fatalError("Could not create the offline cache")
        }
        return CacheStore(modelContainer: container)
    }()
}
