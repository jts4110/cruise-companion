//
//  PackingListView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/19/26.
//

import SwiftUI

// Placeholder
struct PackingListView: View {
    let trip: Trip

    var body: some View {
        ContentUnavailableView(
            "Packing list coming soon",
            systemImage: "suitcase",
            description: Text("Your checklist for \(trip.name) will live here.")
        )
        .navigationTitle("Packing List")
        .navigationBarTitleDisplayMode(.inline)
    }
}
