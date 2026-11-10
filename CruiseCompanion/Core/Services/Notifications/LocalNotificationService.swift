//
//  LocalNotificationService.swift
//  CruiseCompanion
//
import Foundation
import UserNotifications

// The only class that talks to UNUserNotificationCenter.
final class LocalNotificationService: NotificationServiceProtocol {
    // How long before all aboard the alert fires
    static let leadTime: TimeInterval = 60 * 60
    // iOS keeps only 64 pending alerts, so we stay a little under
    static let maxScheduled = 60

    private let center = UNUserNotificationCenter.current()

    func requestAuthorizationIfNeeded() async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        default:
            return false
        }
    }

    func isAuthorized() async -> Bool {
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        default:
            return false
        }
    }

    func isDenied() async -> Bool {
        await center.notificationSettings().authorizationStatus == .denied
    }

    func schedule(for port: Port) async {
        let identifier = port.id.uuidString
        // Always clear first, so saving the same port twice never creates two alerts
        center.removePendingNotificationRequests(withIdentifiers: [identifier])

        let fireDate = port.allAboardAt.addingTimeInterval(-Self.leadTime)
        let secondsUntilFire = fireDate.timeIntervalSinceNow
        guard secondsUntilFire > 1 else { return }   // alerts in the past never fire

        let content = UNMutableNotificationContent()
        content.title = "All aboard soon: \(port.name)"
        content.body = "Be back on the ship by \(port.allAboardAt.portTimeString(in: port.portTimeZone))."
        content.sound = .default
        content.threadIdentifier = port.tripId.uuidString   // lets us cancel a whole trip at once

        // A countdown fires at one exact moment whatever time zone the phone is in
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: secondsUntilFire, repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        try? await center.add(request)
    }

    // Rebuilds every pending alert from the given ports. The database is the source of truth.
    func replaceAll(with ports: [Port]) async {
        center.removeAllPendingNotificationRequests()
        let upcoming = ports
            .filter { $0.allAboardAt.addingTimeInterval(-Self.leadTime) > Date() }
            .sorted { $0.allAboardAt < $1.allAboardAt }
            .prefix(Self.maxScheduled)
        for port in upcoming {
            await schedule(for: port)
        }
    }

    func cancel(portId: UUID) async {
        center.removePendingNotificationRequests(withIdentifiers: [portId.uuidString])
    }

    func cancelAll(forTrip tripId: UUID) async {
        let pending = await center.pendingNotificationRequests()
        let ids = pending
            .filter { $0.content.threadIdentifier == tripId.uuidString }
            .map(\.identifier)
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    func cancelEverything() async {
        center.removeAllPendingNotificationRequests()
    }
}
