//
//  TripsComponents.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/7/26.
//

import SwiftUI
import Kingfisher

// A big photo card for the trips list
struct TripCard: View {
    let trip: Trip
    let coverURL: URL?
    let isShared: Bool
    let isSelected: Bool

    @State private var imageFailed = false
    @Environment(\.displayScale) private var displayScale

    private var subtitle: String {
        let start = trip.startDate.formatted(.dateTime.month(.abbreviated).day())
        let end = trip.endDate.formatted(.dateTime.month(.abbreviated).day().year())
        let dates = "\(start) – \(end)"
        if let ship = trip.shipName, !ship.isEmpty {
            return "\(ship) · \(dates)"
        }
        return dates
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            photo

            LinearGradient(
                colors: [.clear, .black.opacity(0.7)],
                startPoint: .center,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Pill(text: trip.countdownText(), systemImage: "clock.fill", background: Theme.sunsetBadge)
                    if isShared {
                        Pill(text: "Shared", systemImage: "person.2.fill")
                    }
                }
                Text(trip.name)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.92))
                    .lineLimit(2)
            }
            .padding(Theme.Spacing.medium)
        }
        .frame(height: 200)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous)
                    .stroke(Color.accentColor, lineWidth: 3)
            }
        }
        .shadow(color: .black.opacity(0.18), radius: 12, x: 0, y: 6)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var photo: some View {
        if let coverURL, !imageFailed {
            Color.clear
                .overlay {
                    KFImage(coverURL)
                        .placeholder { Theme.oceanGradient }
                        .setProcessor(DownsamplingImageProcessor(size: CGSize(width: 900, height: 450)))
                        .scaleFactor(displayScale)
                        .cacheOriginalImage()   // the trip screen reuses the same download
                        .onFailure { _ in imageFailed = true }
                        .resizable()
                        .scaledToFill()
                }
                .clipped()
        } else {
            ZStack(alignment: .topTrailing) {
                OceanBackdrop()
                Image(systemName: "ferry.fill")
                    .font(.system(size: 90))
                    .foregroundStyle(.white.opacity(0.18))
                    .padding(Theme.Spacing.medium)
            }
        }
    }
}

// "Next all aboard" with a live countdown, shown at the top of the trips list
struct NextUpCard: View {
    let nextUp: NextUp

    private var timeText: String {
        let zone = TimeZone(identifier: nextUp.timeZoneIdentifier) ?? .current
        let clock = nextUp.allAboard.portClockString(in: zone)
        let name = zone.abbreviation(for: nextUp.allAboard) ?? ""
        return "\(clock) \(name)"
    }

    var body: some View {
        HStack(spacing: Theme.Spacing.medium) {
            VStack(alignment: .leading, spacing: 4) {
                Label("NEXT ALL ABOARD", systemImage: "ferry.fill")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white.opacity(0.85))
                Text(nextUp.portName)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(nextUp.tripName)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(1)
            }

            Spacer(minLength: Theme.Spacing.small)

            VStack(alignment: .trailing, spacing: 2) {
                countdown
                    .font(.title2.weight(.bold).monospacedDigit())
                    .foregroundStyle(.white)
                Text(timeText)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
        .padding(Theme.Spacing.medium)
        .background(Theme.oceanGradient, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
        .shadow(color: .black.opacity(0.15), radius: 10, x: 0, y: 5)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Next all aboard: \(nextUp.portName), \(nextUp.tripName), at \(timeText)")
    }

    @ViewBuilder
    private var countdown: some View {
        let now = Date()
        if nextUp.allAboard <= now {
            Text("All aboard!")
        } else if nextUp.allAboard.timeIntervalSince(now) <= 24 * 3_600 {
            Text(timerInterval: now...nextUp.allAboard, countsDown: true)
        } else {
            Text(nextUp.allAboard, format: .dateTime.month(.abbreviated).day())
        }
    }
}
