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
    private static let sample = WidgetSnapshot(
        tripName: "Western Caribbean",
        portName: "Cozumel",
        timeZoneIdentifier: "America/Cancun",
        allAboard: Date().addingTimeInterval(3 * 3_600)
    )

    func placeholder(in context: Context) -> AllAboardEntry {
        AllAboardEntry(date: Date(), snapshot: Self.sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (AllAboardEntry) -> Void) {
        completion(AllAboardEntry(date: Date(), snapshot: WidgetSnapshot.load() ?? Self.sample))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<AllAboardEntry>) -> Void) {
        let snapshot = WidgetSnapshot.load()
        var entries = [AllAboardEntry(date: Date(), snapshot: snapshot)]
        var refreshDate = Date().addingTimeInterval(30 * 60)

        if let snapshot, snapshot.allAboard > Date() {
            // A second entry flips the widget to "All aboard!" the moment the time arrives
            entries.append(AllAboardEntry(date: snapshot.allAboard, snapshot: snapshot))
            refreshDate = snapshot.allAboard.addingTimeInterval(60)
        }
        completion(Timeline(entries: entries, policy: .after(refreshDate)))
    }
}

// A live countdown inside 24 hours, a date beyond that, and "All aboard!" once it arrives
struct AllAboardCountdown: View {
    let allAboard: Date
    var now: Date = Date()

    var body: some View {
        if allAboard <= now {
            Text("All aboard!")
        } else if allAboard.timeIntervalSince(now) <= 24 * 3_600 {
            Text(timerInterval: now...allAboard, countsDown: true)
        } else {
            Text(allAboard, style: .date)
        }
    }
}

func allAboardTimeText(_ snapshot: WidgetSnapshot) -> String {
    let zone = TimeZone(identifier: snapshot.timeZoneIdentifier) ?? .current
    let style = Date.FormatStyle(date: .omitted, time: .shortened, timeZone: zone)
        .timeZone(.specificName(.short))
    return snapshot.allAboard.formatted(style)
}

struct AllAboardWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: AllAboardEntry

    var body: some View {
        switch family {
        case .accessoryInline:
            inline
        case .accessoryRectangular:
            rectangular
        default:
            homeScreen
        }
    }

    private var homeScreen: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let snapshot = entry.snapshot {
                Label("All aboard", systemImage: "ferry.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(snapshot.portName)
                    .font(.headline)
                    .lineLimit(1)
                AllAboardCountdown(allAboard: snapshot.allAboard, now: entry.date)
                    .font(.title2.weight(.bold).monospacedDigit())
                Text("\(allAboardTimeText(snapshot)) · \(snapshot.tripName)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            } else {
                Label("Cruise Companion", systemImage: "ferry.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text("No upcoming ports")
                    .font(.subheadline)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var rectangular: some View {
        VStack(alignment: .leading) {
            if let snapshot = entry.snapshot {
                Text("All aboard · \(snapshot.portName)")
                    .font(.caption)
                    .lineLimit(1)
                AllAboardCountdown(allAboard: snapshot.allAboard, now: entry.date)
                    .font(.headline.monospacedDigit())
            } else {
                Text("No upcoming ports")
                    .font(.caption)
            }
        }
    }

    @ViewBuilder
    private var inline: some View {
        if let snapshot = entry.snapshot {
            Label {
                AllAboardCountdown(allAboard: snapshot.allAboard, now: entry.date)
            } icon: {
                Image(systemName: "ferry.fill")
            }
        } else {
            Text("No upcoming ports")
        }
    }
}

struct AllAboardWidget: Widget {
    let kind = "AllAboardWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: AllAboardProvider()) { entry in
            AllAboardWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("All Aboard")
        .description("Counts down to the next time you need to be back on the ship.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}
