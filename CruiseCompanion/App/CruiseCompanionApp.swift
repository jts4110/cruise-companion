//
//  CruiseCompanionApp.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import SwiftUI
import UserNotifications

@main
struct CruiseCompanionApp: App {
    @State private var authService = AuthService()

    init() {
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(authService)
        }
    }
}
