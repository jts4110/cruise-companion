//
//  ContentView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        VStack {
            Text("Environment: \(AppConfig.environment.rawValue)")
            Text("Supabase URL: \(AppConfig.supabaseURL.absoluteString)")
        }
        .padding()
    }
}
