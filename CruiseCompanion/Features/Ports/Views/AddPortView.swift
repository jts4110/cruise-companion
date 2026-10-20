//
//  AddPortView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/19/26.
//

import SwiftUI

// Placeholder
struct AddPortView: View {
    @Environment(\.dismiss) private var dismiss
    let trip: Trip

    var body: some View {
        NavigationStack {
            ContentUnavailableView(
                "Port search coming soon",
                systemImage: "map",
                description: Text("You'll search for a port and set its all-aboard time here.")
            )
            .navigationTitle("Add Port")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}
