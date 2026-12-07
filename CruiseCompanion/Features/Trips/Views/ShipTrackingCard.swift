//
//  ShipTrackingCard.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/7/26.
//

import SwiftUI
import MapKit

// Where the ship is, on request, as a card on the trip screen
struct ShipTrackingCard: View {
    @State private var viewModel: ShipTrackingViewModel

    init(shipName: String) {
        _viewModel = State(initialValue: ShipTrackingViewModel(shipName: shipName))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.small) {
            Label("Your ship", systemImage: "location.viewfinder")
                .font(.headline)

            content

            Text("Positions come from ship AIS signals. They can be several minutes old, and coverage is best near coasts and ports.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(Theme.Spacing.medium)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle:
            Button("Where’s my ship?") {
                Task { await viewModel.load() }
            }
            .buttonStyle(PrimaryButtonStyle())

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
        .frame(height: 180)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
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
        .buttonStyle(.borderless)
    }
}
