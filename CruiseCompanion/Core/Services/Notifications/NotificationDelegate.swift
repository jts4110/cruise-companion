//
//  NotificationDelegate.swift
//  CruiseCompanion
//

import Foundation
import UserNotifications

// Lets alerts show as a banner even when the app is in the foreground
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
