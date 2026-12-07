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
        Self.useRoundedNavigationTitles()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .fontDesign(.rounded)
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

    // The navigation bar titles are drawn by UIKit, so they need their own rounded fonts
    private static func useRoundedNavigationTitles() {
        func rounded(size: CGFloat, weight: UIFont.Weight, style: UIFont.TextStyle) -> UIFont {
            let base = UIFont.systemFont(ofSize: size, weight: weight)
            let descriptor = base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor
            return UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(descriptor: descriptor, size: size))
        }

        UINavigationBar.appearance().largeTitleTextAttributes = [
            .font: rounded(size: 34, weight: .bold, style: .largeTitle)
        ]
        UINavigationBar.appearance().titleTextAttributes = [
            .font: rounded(size: 17, weight: .semibold, style: .headline)
        ]
    }
}
