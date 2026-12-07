//
//  LiveStatus.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import Foundation
import ActivityKit
import WidgetKit

// Saves the next all-aboard time for the widget
@MainActor
enum WidgetSnapshotStore {
    static func update(ports: [Port], trips: [Trip]) {
        let names = Dictionary(trips.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        let next = ports
            .filter { $0.allAboardAt > Date() }
            .min { $0.allAboardAt < $1.allAboardAt }

        if let next {
            WidgetSnapshot.save(WidgetSnapshot(
                tripName: names[next.tripId] ?? "Your cruise",
                portName: next.name,
                timeZoneIdentifier: next.timeZone,
                allAboard: next.allAboardAt
            ))
        } else {
            WidgetSnapshot.save(nil)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
}

// Starts and ends the Lock Screen countdown. A Live Activity can only run for about 8 hours,
// so it starts when the ship is at the port and all aboard is less than 7 hours away.
@MainActor
enum LiveActivityManager {
    private static let startWindow: TimeInterval = 7 * 3_600
    private static let arrivalSlack: TimeInterval = 3_600

    static func sync(ports: [Port], trips: [Trip]) async {
        let now = Date()
        let names = Dictionary(trips.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })

        // End any countdown whose port is gone or already past
        for activity in Activity<AllAboardAttributes>.activities {
            let stillValid = ports.contains {
                $0.id.uuidString == activity.attributes.portId && $0.allAboardAt > now
            }
            if !stillValid {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }

        // Start one for the soonest port that qualifies
        let candidate = ports
            .filter { port in
                port.allAboardAt > now
                    && port.allAboardAt.timeIntervalSince(now) <= startWindow
                    && port.arrivalAt.timeIntervalSince(now) <= arrivalSlack
            }
            .min { $0.allAboardAt < $1.allAboardAt }

        if let port = candidate {
            start(for: port, tripName: names[port.tripId] ?? "Your cruise")
        }
    }

    static func start(for port: Port, tripName: String) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let id = port.id.uuidString
        if isTracking(portId: port.id) { return }

        let attributes = AllAboardAttributes(
            portId: id,
            portName: port.name,
            tripName: tripName,
            timeZoneIdentifier: port.timeZone
        )
        let state = AllAboardAttributes.ContentState(allAboard: port.allAboardAt)
        let content = ActivityContent(state: state, staleDate: port.allAboardAt)
        _ = try? Activity<AllAboardAttributes>.request(attributes: attributes, content: content, pushType: nil)
    }

    static func isTracking(portId: UUID) -> Bool {
        Activity<AllAboardAttributes>.activities.contains { $0.attributes.portId == portId.uuidString }
    }

    static func endAll() async {
        for activity in Activity<AllAboardAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}

// Refreshes the widget and the Lock Screen countdown from the latest data
@MainActor
enum LiveStatusRefresher {
    static func refresh() async {
        guard let ports = try? await CachingPortService().fetchAllPorts() else { return }
        let trips = (try? await CachingTripService().fetchTrips()) ?? []
        WidgetSnapshotStore.update(ports: ports, trips: trips)
        await LiveActivityManager.sync(ports: ports, trips: trips)
    }
}
