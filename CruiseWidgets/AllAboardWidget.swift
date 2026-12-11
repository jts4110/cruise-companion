//
//  AllAboardWidget.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import WidgetKit
import SwiftUI

struct AllAboardEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct AllAboardProvider: TimelineProvider {
    static var sample: WidgetSnapshot {
        let now = Date()
        return WidgetSnapshot(
            tripName: "Western Caribbean",
            portName: "Cozumel",
            timeZoneIdentifier: "America/Cancun",
            allAboard: now.addingTimeInterval(3 * 3_600),
            arrival: now.addingTimeInterval(-5 * 3_600),
            flag: "🇲🇽",
            coverKey: nil,
            later: [
                WidgetStop(
                    portName: "Roatán", flag: "🇭🇳", timeZoneIdentifier: "America/Tegucigalpa",
                    arrival: now.addingTimeInterval(27 * 3_600), allAboard: now.addingTimeInterval(35 * 3_600)
                ),
                WidgetStop(
                    portName: "Belize City", flag: "🇧🇿", timeZoneIdentifier: "America/Belize",
                    arrival: now.addingTimeInterval(51 * 3_600), allAboard: now.addingTimeInterval(59 * 3_600)
                )
            ]
        )
    }

    func placeholder(in context: Context) -> AllAboardEntry {
        AllAboardEntry(date: Date(), snapshot: Self.sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (AllAboardEntry) -> Void) {
        completion(AllAboardEntry(date: Date(), snapshot: WidgetSnapshot.load() ?? Self.sample))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AllAboardEntry>) -> Void) {
        let now = Date()

        // If the saved port is long past, start from the stop after it
        var current = WidgetSnapshot.load()
        while let snapshot = current,
              now >= snapshot.allAboard.addingTimeInterval(30 * 60),
              let next = snapshot.promoted() {
            current = next
        }

        var entries = [AllAboardEntry(date: now, snapshot: current)]

        // One entry for each moment the widget should change: arrival, all aboard, then the next port
        var steps = 0
        while let snapshot = current, steps < 5 {
            steps += 1
            if let arrival = snapshot.arrival, arrival > now {
                entries.append(AllAboardEntry(date: arrival, snapshot: snapshot))
            }
            if snapshot.allAboard > now {
                entries.append(AllAboardEntry(date: snapshot.allAboard, snapshot: snapshot))
            }
            guard let next = snapshot.promoted() else { break }
            entries.append(AllAboardEntry(date: snapshot.allAboard.addingTimeInterval(30 * 60), snapshot: next))
            current = next
        }

        entries.sort { $0.date < $1.date }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(30 * 60))))
    }
}

// MARK: - Helpers

enum AllAboardPhase {
    case arriving, inPort, aboard

    init(snapshot: WidgetSnapshot, now: Date) {
        if now >= snapshot.allAboard {
            self = .aboard
        } else if let arrival = snapshot.arrival, now < arrival {
            self = .arriving
        } else {
            self = .inPort
        }
    }

    var heading: String {
        switch self {
        case .arriving: return "ARRIVING IN"
        case .inPort: return "ALL ABOARD IN"
        case .aboard: return "ALL ABOARD!"
        }
    }

    func target(for snapshot: WidgetSnapshot) -> Date {
        if self == .arriving, let arrival = snapshot.arrival { return arrival }
        return snapshot.allAboard
    }
}

func widgetClockText(_ date: Date, zoneIdentifier: String) -> String {
    let zone = TimeZone(identifier: zoneIdentifier) ?? .current
    let style = Date.FormatStyle(date: .omitted, time: .shortened, timeZone: zone)
        .timeZone(.specificName(.short))
    return date.formatted(style)
}

func widgetStopTimeText(_ stop: WidgetStop) -> String {
    let zone = TimeZone(identifier: stop.timeZoneIdentifier) ?? .current
    return stop.arrival.formatted(Date.FormatStyle(timeZone: zone).weekday(.abbreviated).hour().minute())
}

// The range a progress bar counts through. Nil once all aboard has passed.
func widgetProgressRange(_ snapshot: WidgetSnapshot, now: Date) -> ClosedRange<Date>? {
    let end = snapshot.allAboard
    guard end > now else { return nil }
    let start = min(snapshot.arrival ?? now, end.addingTimeInterval(-60))
    return start...end
}

// A live countdown inside 24 hours, and days and hours beyond that
struct WidgetCountdown: View {
    let target: Date
    let now: Date

    private var remaining: TimeInterval { target.timeIntervalSince(now) }
    private var days: Int { Int(remaining / 86_400) }
    private var hours: Int { Int(remaining.truncatingRemainder(dividingBy: 86_400) / 3_600) }

    var body: some View {
        if remaining <= 0 {
            Text("Now")
        } else if remaining <= 24 * 3_600 {
            Text(timerInterval: now...target, countsDown: true)
                .multilineTextAlignment(.leading)
        } else {
            Text("\(days)d \(hours)h")
        }
    }
}

// Used by the Live Activity, which always runs inside 8 hours
struct AllAboardCountdown: View {
    let allAboard: Date

    var body: some View {
        if allAboard <= Date() {
            Text("Now")
        } else {
            Text(timerInterval: Date()...allAboard, countsDown: true)
        }
    }
}

// MARK: - Views

struct AllAboardWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: AllAboardEntry

    var body: some View {
        switch family {
        case .accessoryInline:
            inline
        case .accessoryRectangular:
            rectangular
        case .accessoryCircular:
            circular
        case .systemMedium:
            HomeWidgetContent(snapshot: entry.snapshot, now: entry.date, isMedium: true)
                .containerBackground(for: .widget) { WidgetBackdrop(snapshot: entry.snapshot) }
        default:
            HomeWidgetContent(snapshot: entry.snapshot, now: entry.date, isMedium: false)
                .containerBackground(for: .widget) { WidgetBackdrop(snapshot: entry.snapshot) }
        }
    }

    // MARK: Lock Screen

    @ViewBuilder
    private var circular: some View {
        if let snapshot = entry.snapshot, let range = widgetProgressRange(snapshot, now: entry.date) {
            ProgressView(timerInterval: range, countsDown: true) {
                EmptyView()
            } currentValueLabel: {
                Image(systemName: "ferry.fill")
            }
            .progressViewStyle(.circular)
        } else {
            Image(systemName: "ferry.fill")
                .font(.title2)
        }
    }

    @ViewBuilder
    private var rectangular: some View {
        if let snapshot = entry.snapshot {
            let phase = AllAboardPhase(snapshot: snapshot, now: entry.date)
            VStack(alignment: .leading, spacing: 2) {
                Label(snapshot.portName, systemImage: "ferry.fill")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .widgetAccentable()
                if phase == .aboard {
                    Text("All aboard!")
                        .font(.headline)
                } else {
                    WidgetCountdown(target: phase.target(for: snapshot), now: entry.date)
                        .font(.title3.weight(.bold).monospacedDigit())
                }
                if let range = widgetProgressRange(snapshot, now: entry.date) {
                    ProgressView(timerInterval: range, countsDown: true) {
                        EmptyView()
                    } currentValueLabel: {
                        EmptyView()
                    }
                    .progressViewStyle(.linear)
                }
            }
        } else {
            Text("No upcoming ports")
                .font(.caption)
        }
    }

    @ViewBuilder
    private var inline: some View {
        if let snapshot = entry.snapshot {
            let phase = AllAboardPhase(snapshot: snapshot, now: entry.date)
            Label {
                WidgetCountdown(target: phase.target(for: snapshot), now: entry.date)
            } icon: {
                Image(systemName: "ferry.fill")
            }
        } else {
            Text("No upcoming ports")
        }
    }
}

struct HomeWidgetContent: View {
    let snapshot: WidgetSnapshot?
    let now: Date
    let isMedium: Bool

    var body: some View {
        Group {
            if let snapshot {
                HStack(alignment: .top, spacing: 12) {
                    primary(snapshot)
                    if isMedium {
                        nextStops(snapshot)
                    }
                }
            } else {
                emptyState
            }
        }
        .fontDesign(.rounded)
    }

    private func primary(_ snapshot: WidgetSnapshot) -> some View {
        let phase = AllAboardPhase(snapshot: snapshot, now: now)
        let target = phase.target(for: snapshot)
        let isUrgent = phase == .inPort && target.timeIntervalSince(now) < 3_600

        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                if let flag = snapshot.flag, !flag.isEmpty {
                    Text(flag)
                }
                Text(phase.heading)
                    .font(.caption2.weight(.heavy))
                    .foregroundStyle(WidgetPalette.sunset)
            }

            Spacer(minLength: 2)

            Text(snapshot.portName)
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)
                .lineLimit(2)
                .minimumScaleFactor(0.8)

            if phase == .aboard {
                Text("Time to head back")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(WidgetPalette.sunset)
            } else {
                WidgetCountdown(target: target, now: now)
                    .font(.system(size: 30, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(isUrgent ? WidgetPalette.sunset : Color.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }

            Text(timeLine(snapshot, phase: phase))
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.85))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func timeLine(_ snapshot: WidgetSnapshot, phase: AllAboardPhase) -> String {
        switch phase {
        case .arriving:
            let arrival = snapshot.arrival ?? snapshot.allAboard
            return "Arrives \(widgetClockText(arrival, zoneIdentifier: snapshot.timeZoneIdentifier))"
        case .inPort:
            return "All aboard \(widgetClockText(snapshot.allAboard, zoneIdentifier: snapshot.timeZoneIdentifier))"
        case .aboard:
            return snapshot.tripName
        }
    }

    private func nextStops(_ snapshot: WidgetSnapshot) -> some View {
        let stops = Array((snapshot.later ?? []).prefix(3))

        return VStack(alignment: .leading, spacing: 6) {
            Text("NEXT STOPS")
                .font(.caption2.weight(.heavy))
                .foregroundStyle(.white.opacity(0.7))

            if stops.isEmpty {
                Text("Last stop of \(snapshot.tripName)")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.9))
            } else {
                ForEach(stops, id: \.self) { stop in
                    HStack(spacing: 6) {
                        Text(stop.flag ?? "⚓️")
                            .font(.caption)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(stop.portName)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                            Text(widgetStopTimeText(stop))
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.75))
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: "ferry.fill")
                .font(.title2)
                .foregroundStyle(WidgetPalette.sunset)
            Spacer(minLength: 2)
            Text("No upcoming ports")
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)
            Text("Add a trip in Cruise Companion")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.85))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

struct AllAboardWidget: Widget {
    let kind = "AllAboardWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AllAboardProvider()) { entry in
            AllAboardWidgetView(entry: entry)
        }
        .configurationDisplayName("All Aboard")
        .description("Counts down to the next time you need to be back on the ship.")
        .supportedFamilies([
            .systemSmall, .systemMedium,
            .accessoryCircular, .accessoryRectangular, .accessoryInline
        ])
    }
}

// Previews, so you can see the designs in Xcode without running the app.
// If a preview line ever errors, you can delete everything below this comment.
#Preview("Small", as: .systemSmall) {
    AllAboardWidget()
} timeline: {
    AllAboardEntry(date: .now, snapshot: AllAboardProvider.sample)
}

#Preview("Medium", as: .systemMedium) {
    AllAboardWidget()
} timeline: {
    AllAboardEntry(date: .now, snapshot: AllAboardProvider.sample)
}

#Preview("Lock Screen", as: .accessoryRectangular) {
    AllAboardWidget()
} timeline: {
    AllAboardEntry(date: .now, snapshot: AllAboardProvider.sample)
}
