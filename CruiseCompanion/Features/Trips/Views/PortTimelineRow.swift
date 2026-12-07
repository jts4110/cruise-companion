//
//  PortTimelineRow.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/7/26.
//

import SwiftUI

// One stop on the trip's route: a numbered dot on a line, and a card with the details
struct PortTimelineRow: View {
    let port: Port
    let dayNumber: Int
    let isFirst: Bool
    let isLast: Bool
    let forecast: DailyForecast?

    private var zone: TimeZone { port.portTimeZone }

    private var spokenSummary: String {
        let day = port.arrivalAt.portDayString(in: zone)
        let arrives = port.arrivalAt.portClockString(in: zone)
        let aboard = port.allAboardAt.portClockString(in: zone)
        var text = "Day \(dayNumber), \(port.name), \(day). Arrives \(arrives). All aboard \(aboard)."
        if let forecast {
            text += " Forecast: \(forecast.conditionText), high of \(Int(forecast.highF.rounded())) degrees."
        }
        return text
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            timeline
            card
                .padding(.vertical, 6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenSummary)
        .accessibilityHint("Opens port details")
        .accessibilityAddTraits(.isButton)
    }

    private var timeline: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(isFirst ? Color.clear : Theme.mist)
                .frame(width: 3, height: 14)

            ZStack {
                Circle().fill(Theme.oceanGradient)
                Text("\(dayNumber)")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .frame(width: 40, height: 40)

            Rectangle()
                .fill(isLast ? Color.clear : Theme.mist)
                .frame(width: 3)
                .frame(maxHeight: .infinity)
        }
        .frame(width: 40)
        .frame(maxHeight: .infinity)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                if let flag = CountryFlag.emoji(for: port.country) {
                    Text(flag)
                }
                Text(port.name)
                    .font(.headline)
                    .lineLimit(2)
                Spacer(minLength: 8)
                if let forecast {
                    weatherChip(forecast)
                }
            }

            Text(port.arrivalAt.portDayString(in: zone))
                .font(.subheadline)
                .foregroundStyle(.secondary)

            HStack(alignment: .top, spacing: 18) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("ARRIVES")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(port.arrivalAt.portClockString(in: zone))
                        .font(.subheadline.weight(.semibold))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("ALL ABOARD")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.sunset)
                    Text(port.allAboardAt.portClockString(in: zone))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Theme.sunset)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardStyle()
    }

    private func weatherChip(_ forecast: DailyForecast) -> some View {
        let high = Int(forecast.highF.rounded())
        return HStack(spacing: 4) {
            Image(systemName: forecast.conditionSymbol)
                .symbolRenderingMode(.multicolor)
            Text("\(high)°")
                .font(.subheadline.weight(.semibold))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Theme.mist, in: Capsule())
    }
}
