//
//  CachedSnapshot.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import Foundation
import SwiftData

// One saved copy of a screen's data, stored as JSON so the same model works for everything
@Model
nonisolated final class CachedSnapshot {
    @Attribute(.unique) var key: String
    var data: Data
    var savedAt: Date

    init(key: String, data: Data, savedAt: Date = Date()) {
        self.key = key
        self.data = data
        self.savedAt = savedAt
    }
}
