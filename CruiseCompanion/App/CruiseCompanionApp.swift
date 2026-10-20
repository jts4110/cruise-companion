//
//  CruiseCompanionApp.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import SwiftUI

@main
struct CruiseCompanionApp: App {
    @State private var authService = AuthService()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(authService)
        }
    }
}
