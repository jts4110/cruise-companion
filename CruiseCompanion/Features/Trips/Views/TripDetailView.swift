//
//  TripDetailView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/19/26.
//

import SwiftUI

struct TripDetailView: View {
    let trip: Trip
    @State private var showAddPort = false

    var body: some View {
        List {
            Section("Trip") {
                if let ship = trip.shipName {
                    LabeledContent("Ship", value: ship)
                }
                LabeledContent("Departs", value: trip.startDate.formatted(date: .abbreviated, time: .omitted))
                LabeledContent("Returns", value: trip.endDate.formatted(date: .abbreviated, time: .omitted))
            }

            Section("Ports") {
                Text("No ports yet")
                    .foregroundStyle(.secondary)
                Button {
                    showAddPort = true
                } label: {
                    Label("Add Port", systemImage: "plus.circle")
                }
            }

            Section {
                NavigationLink {
                    PackingListView(trip: trip)
                } label: {
                    Label("Packing List", systemImage: "checklist")
                }
            }
        }
        .navigationTitle(trip.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAddPort) {
            AddPortView(trip: trip)
        }
    }
}
