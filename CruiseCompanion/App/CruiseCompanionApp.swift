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
    @State private var router = DeepLinkRouter()
    @State private var ads = AdsManager()

    init() {
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(authService)
                .environment(router)
                .environment(ads)
                .onOpenURL { url in
                    if url.host == "reset-password" {
                        Task { await authService.handleRecoveryLink(url) }
                    } else {
                        router.handle(url)
                    }
                }
        }
    }
}
