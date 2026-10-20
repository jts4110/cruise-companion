//
//  ContentView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import SwiftUI

struct ContentView: View {
    @Environment(AuthService.self) private var authService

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
        .animation(.default, value: authService.isAuthenticated)
    }
}
