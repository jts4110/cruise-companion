//
//  AllAboardLiveActivity.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import ActivityKit
import WidgetKit
import SwiftUI

struct AllAboardLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AllAboardAttributes.self) { context in
            LockScreenView(attributes: context.attributes, state: context.state)
                .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.attributes.portName, systemImage: "ferry.fill")
                        .font(.caption)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    AllAboardCountdown(allAboard: context.state.allAboard)
                        .font(.title3.weight(.bold).monospacedDigit())
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("Be back on the ship by \(timeText(context.attributes, context.state))")
                        .font(.caption)
                }
            } compactLeading: {
                Image(systemName: "ferry.fill")
            } compactTrailing: {
                AllAboardCountdown(allAboard: context.state.allAboard)
                    .font(.caption.monospacedDigit())
                    .frame(width: 56)
            } minimal: {
                Image(systemName: "ferry.fill")
            }
        }
    }

    private func timeText(_ attributes: AllAboardAttributes, _ state: AllAboardAttributes.ContentState) -> String {
        let zone = TimeZone(identifier: attributes.timeZoneIdentifier) ?? .current
        let style = Date.FormatStyle(date: .omitted, time: .shortened, timeZone: zone)
            .timeZone(.specificName(.short))
        return state.allAboard.formatted(style)
    }
}

private struct LockScreenView: View {
    let attributes: AllAboardAttributes
    let state: AllAboardAttributes.ContentState

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Label("All aboard", systemImage: "ferry.fill")
                    .font(.caption.weight(.semibold))
                Text(attributes.portName)
                    .font(.headline)
                    .lineLimit(1)
                Text(attributes.tripName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            AllAboardCountdown(allAboard: state.allAboard)
                .font(.title.weight(.bold).monospacedDigit())
        }
    }
}
