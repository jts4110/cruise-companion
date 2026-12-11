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
    // Leave this nil. The group name is "group." plus the app's bundle ID, which is how the setup
    // steps told you to create it. If your group is named differently, put its exact name here.
    private static let override: String? = nil

    static let identifier: String = {
        if let name = AppGroup.override { return name }
        var id = Bundle.main.bundleIdentifier ?? ""
        // The widget's bundle ID is the app's ID plus ".CruiseWidgets"
        if let range = id.range(of: ".CruiseWidgets", options: .backwards) {
            id = String(id[..<range.lowerBound])
        }
        return "group.\(id)"
    }()

    static var defaults: UserDefaults? {
        UserDefaults(suiteName: identifier)
    }

    static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
    }
}

// A port after the next one, shown in the medium widget's "Next stops" panel
nonisolated struct WidgetStop: Codable, Hashable {
    var portName: String
    var flag: String?
    var timeZoneIdentifier: String
    var arrival: Date
    var allAboard: Date
}

// The next all-aboard moment. The app saves it and the widget reads it.
nonisolated struct WidgetSnapshot: Codable, Equatable {
    var tripName: String
    var portName: String
    var timeZoneIdentifier: String
    var allAboard: Date
    var arrival: Date?
    var flag: String?
    var coverKey: String?       // set once the trip's cover photo has been saved for the widget
    var later: [WidgetStop]?

    private static let key = "nextAllAboard"

    // The stop after this one, used to move on by itself once this port is done
    func promoted() -> WidgetSnapshot? {
        guard let next = later?.first else { return nil }
        return WidgetSnapshot(
            tripName: tripName,
            portName: next.portName,
            timeZoneIdentifier: next.timeZoneIdentifier,
            allAboard: next.allAboard,
            arrival: next.arrival,
            flag: next.flag,
            coverKey: coverKey,
            later: Array((later ?? []).dropFirst())
        )
    }

    static var coverFileURL: URL? {
        AppGroup.containerURL?.appendingPathComponent("widget-cover.jpg")
    }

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
            if let file = coverFileURL {
                try? FileManager.default.removeItem(at: file)   // signing out also clears the photo
            }
        }
    }
}

nonisolated struct AllAboardAttributes: ActivityAttributes {
    nonisolated struct ContentState: Codable, Hashable {
        var allAboard: Date
        var arrival: Date
    }

    var portId: String
    var portName: String
    var tripName: String
    var timeZoneIdentifier: String
    var flag: String
}

