//
//  LiveStatus.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import Foundation
import ActivityKit
import UIKit
import WidgetKit

// Saves the next all-aboard time, the stops after it, and the cover photo for the widget
@MainActor
enum WidgetSnapshotStore {
    static func update(ports: [Port], trips: [Trip]) {
        let upcoming = ports
            .filter { $0.allAboardAt > Date() }
            .sorted { $0.allAboardAt < $1.allAboardAt }

        guard let next = upcoming.first else {
            WidgetSnapshot.save(nil)
            WidgetCenter.shared.reloadAllTimelines()
            return
        }

        let trip = trips.first { $0.id == next.tripId }
        let coverPath = trip?.coverPhotoPath
        let previous = WidgetSnapshot.load()
        let haveCover = coverPath != nil && previous?.coverKey == coverPath && WidgetCover.fileExists

        let later: [WidgetStop] = upcoming
            .dropFirst()
            .filter { $0.tripId == next.tripId }
            .prefix(3)
            .map { port in
                WidgetStop(
                    portName: port.name,
                    flag: CountryFlag.emoji(for: port.country),
                    timeZoneIdentifier: port.timeZone,
                    arrival: port.arrivalAt,
                    allAboard: port.allAboardAt
                )
            }

        let snapshot = WidgetSnapshot(
            tripName: trip?.name ?? "Your cruise",
            portName: next.name,
            timeZoneIdentifier: next.timeZone,
            allAboard: next.allAboardAt,
            arrival: next.arrivalAt,
            flag: CountryFlag.emoji(for: next.country),
            coverKey: haveCover ? coverPath : nil,
            later: later
        )
        WidgetSnapshot.save(snapshot)
        WidgetCenter.shared.reloadAllTimelines()

        // Download the cover photo in the background, then refresh the widget again
        if let coverPath, !haveCover {
            Task { await WidgetCover.download(path: coverPath, for: snapshot) }
        }
    }
}

// Keeps a small copy of the cover photo where the widget can read it
@MainActor
private enum WidgetCover {
    static var fileExists: Bool {
        guard let url = WidgetSnapshot.coverFileURL else { return false }
        return FileManager.default.fileExists(atPath: url.path)
    }

    static func download(path: String, for snapshot: WidgetSnapshot) async {
        guard let url = CoverPhotoService().publicURL(for: path),
              let file = WidgetSnapshot.coverFileURL,
              let (data, _) = try? await URLSession.shared.data(from: url),
              let jpeg = resizedJPEG(from: data) else { return }

        try? jpeg.write(to: file, options: .atomic)

        // Only mark the photo as ready if the widget is still showing the same port
        guard var current = WidgetSnapshot.load(),
              current.portName == snapshot.portName,
              current.allAboard == snapshot.allAboard else { return }
        current.coverKey = path
        WidgetSnapshot.save(current)
        WidgetCenter.shared.reloadAllTimelines()
    }

    // Widgets have a small memory budget, so the photo is shrunk first
    private static func resizedJPEG(from data: Data) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let longestSide = max(image.size.width, image.size.height)
        guard longestSide > 0 else { return nil }

        let scale = min(1, 800 / longestSide)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return resized.jpegData(compressionQuality: 0.75)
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
        if isTracking(portId: port.id) { return }

        let attributes = AllAboardAttributes(
            portId: port.id.uuidString,
            portName: port.name,
            tripName: tripName,
            timeZoneIdentifier: port.timeZone,
            flag: CountryFlag.emoji(for: port.country) ?? ""
        )
        let state = AllAboardAttributes.ContentState(
            allAboard: port.allAboardAt,
            arrival: port.arrivalAt
        )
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
