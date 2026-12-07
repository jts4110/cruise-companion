//
//  SharedModels.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import Foundation
import ActivityKit

// Shared by the app and the widget extension. This file belongs to BOTH targets.

nonisolated enum AppGroup {
    // Must match the App Group added under Signing & Capabilities for BOTH targets:
    // "group." followed by your app's bundle identifier
    static let identifier = "group.com.jonathansmith.CruiseCompanion"

    static var defaults: UserDefaults? {
        UserDefaults(suiteName: identifier)
    }
}

// The next all-aboard moment. The app saves it and the widget reads it.
nonisolated struct WidgetSnapshot: Codable, Equatable {
    var tripName: String
    var portName: String
    var timeZoneIdentifier: String
    var allAboard: Date

    private static let key = "nextAllAboard"

    static func load() -> WidgetSnapshot? {
        guard let data = AppGroup.defaults?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    static func save(_ snapshot: WidgetSnapshot?) {
        guard let defaults = AppGroup.defaults else { return }
        if let snapshot, let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }
}

nonisolated struct AllAboardAttributes: ActivityAttributes {
    nonisolated struct ContentState: Codable, Hashable {
        var allAboard: Date
    }

    var portId: String
    var portName: String
    var tripName: String
    var timeZoneIdentifier: String
}
