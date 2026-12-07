//
//  ShipTrackingSection.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import SwiftUI
import MapKit

// A section for the trip screen that shows where the ship is, on request
struct ShipTrackingSection: View {
    @State private var viewModel: ShipTrackingViewModel

    init(shipName: String) {
        _viewModel = State(initialValue: ShipTrackingViewModel(shipName: shipName))
    }

    var body: some View {
        Section {
            content
        } header: {
            Text("Ship")
        } footer: {
            Text("Positions come from ship AIS signals. They can be several minutes old, and coverage is best near coasts and ports.")
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle:
            Button {
                Task { await viewModel.load() }
            } label: {
                Label("Where’s my ship?", systemImage: "location.viewfinder")
            }

        case .loading:
            LoadingRow(text: "Finding \(viewModel.shipName)…")

        case .error(let error):
            ErrorRow(message: ShipTrackingViewModel.message(for: error), systemImage: "location.slash") {
                Task { await viewModel.load() }
            }

        case .loaded(let position):
            positionContent(position)
        }
    }

    @ViewBuilder
    private func positionContent(_ position: ShipPosition) -> some View {
        let coordinate = CLLocationCoordinate2D(latitude: position.latitude, longitude: position.longitude)

        Map(initialPosition: .region(MKCoordinateRegion(
            center: coordinate,
            span: MKCoordinateSpan(latitudeDelta: 2, longitudeDelta: 2)
        ))) {
            Marker(position.name, systemImage: "ferry.fill", coordinate: coordinate)
        }
        .allowsHitTesting(false)
        .frame(height: 200)
        .listRowInsets(EdgeInsets())
        .accessibilityHidden(true)

        VStack(alignment: .leading, spacing: 4) {
            Text(position.name)
                .font(.headline)
            if let status = position.navStatus {
                Text(status)
                    .foregroundStyle(.secondary)
            }
            if let speed = position.speedKnots {
                Text("Speed: \(speed.formatted(.number.precision(.fractionLength(1)))) knots")
                    .foregroundStyle(.secondary)
            }
            if let updated = position.updatedAt {
                Text("Last seen \(updated.formatted(.relative(presentation: .named)))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if position.stale == true {
                Label("Out of range. This is the last position we received.", systemImage: "antenna.radiowaves.left.and.right.slash")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)

        Button {
            Task { await viewModel.load() }
        } label: {
            Label("Refresh", systemImage: "arrow.clockwise")
        }
    }
}
