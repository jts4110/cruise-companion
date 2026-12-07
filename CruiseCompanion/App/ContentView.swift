//
//  ContentView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import SwiftUI

struct ContentView: View {
    @Environment(AuthService.self) private var authService
    @State private var networkMonitor = NetworkMonitor()

    var body: some View {
        Group {
            if authService.isRestoringSession {
                ProgressView()
            } else if authService.isAuthenticated {
                TripsListView()
            } else {
                AuthView(authService: authService)
            }
        }
        .environment(networkMonitor)
        .animation(.default, value: authService.isAuthenticated)
        .safeAreaInset(edge: .top, spacing: 0) {
            if !networkMonitor.isOnline && authService.isAuthenticated {
                OfflineBanner()
            }
        }
        .animation(.default, value: networkMonitor.isOnline)
        .fullScreenCover(isPresented: Binding(
            get: { authService.isResettingPassword },
            set: { _ in }
        )) {
            ResetPasswordView()
        }
        .alert(
            "Couldn't open the link",
            isPresented: Binding(
                get: { authService.recoveryError != nil },
                set: { if !$0 { authService.recoveryError = nil } }
            )
        ) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(authService.recoveryError ?? "")
        }
    }
}
