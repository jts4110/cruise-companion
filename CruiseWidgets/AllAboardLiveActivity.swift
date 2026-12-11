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
                .activityBackgroundTint(WidgetPalette.deepSea)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 4) {
                        if !context.attributes.flag.isEmpty {
                            Text(context.attributes.flag)
                        }
                        Text(context.attributes.portName)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    AllAboardCountdown(allAboard: context.state.allAboard)
                        .font(.title3.weight(.bold).monospacedDigit())
                        .foregroundStyle(WidgetPalette.sunset)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        ProgressBar(state: context.state)
                        Text("Be back on the ship by \(timeText(context.attributes, context.state))")
                            .font(.caption)
                    }
                }
            } compactLeading: {
                Text(context.attributes.flag.isEmpty ? "⚓️" : context.attributes.flag)
            } compactTrailing: {
                AllAboardCountdown(allAboard: context.state.allAboard)
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(WidgetPalette.sunset)
                    .frame(width: 56)
            } minimal: {
                Image(systemName: "ferry.fill")
                    .foregroundStyle(WidgetPalette.sunset)
            }
            .keylineTint(WidgetPalette.sunset)
        }
    }

    private func timeText(_ attributes: AllAboardAttributes, _ state: AllAboardAttributes.ContentState) -> String {
        widgetClockText(state.allAboard, zoneIdentifier: attributes.timeZoneIdentifier)
    }
}

// A bar that shrinks as all aboard gets closer
private struct ProgressBar: View {
    let state: AllAboardAttributes.ContentState

    var body: some View {
        let end = state.allAboard
        let start = min(state.arrival, end.addingTimeInterval(-60))
        ProgressView(timerInterval: start...end, countsDown: true) {
            EmptyView()
        } currentValueLabel: {
            EmptyView()
        }
        .progressViewStyle(.linear)
        .tint(WidgetPalette.sunset)
    }
}

private struct LockScreenView: View {
    let attributes: AllAboardAttributes
    let state: AllAboardAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                if !attributes.flag.isEmpty {
                    Text(attributes.flag)
                }
                Text("ALL ABOARD")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(WidgetPalette.sunset)
                Spacer()
                Text(attributes.tripName)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.8))
                    .lineLimit(1)
            }

            HStack(alignment: .firstTextBaseline) {
                Text(attributes.portName)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer()
                AllAboardCountdown(allAboard: state.allAboard)
                    .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.trailing)
            }

            ProgressBar(state: state)

            Text("Be back on the ship by \(widgetClockText(state.allAboard, zoneIdentifier: attributes.timeZoneIdentifier))")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.85))
        }
        .padding(16)
        .fontDesign(.rounded)
    }
}
