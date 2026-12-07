//
//  DesignComponents.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/7/26.
//

import SwiftUI

// The waves behind the sign-in screen and behind trips without a photo
struct WaveShape: Shape {
    var amplitude: CGFloat = 14
    var phase: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.height))
        for x in stride(from: CGFloat(0), through: rect.width, by: 4) {
            let progress = x / rect.width
            let y = amplitude * sin(progress * .pi * 3 + phase) + rect.height * 0.5
            path.addLine(to: CGPoint(x: x, y: y))
        }
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.closeSubpath()
        return path
    }
}

struct OceanBackdrop: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.oceanGradient
            WaveShape(amplitude: 16, phase: 0)
                .fill(.white.opacity(0.07))
                .frame(height: 190)
            WaveShape(amplitude: 12, phase: 2)
                .fill(.white.opacity(0.06))
                .frame(height: 130)
        }
        .accessibilityHidden(true)
    }
}

// A small rounded label, such as the countdown on a trip photo
struct Pill: View {
    let text: String
    var systemImage: String? = nil
    var background: Color = Color.black.opacity(0.4)
    var foreground: Color = .white

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.caption2.weight(.bold))
            }
            Text(text)
                .font(.caption.weight(.bold))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(background, in: Capsule())
        .foregroundStyle(foreground)
    }
}

struct SectionTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.title3.weight(.bold))
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

struct StatTile: View {
    let title: String
    let value: String

    var body: some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

// A friendly empty screen with a round illustration, a message, and optional buttons
struct EmptyStateView<Actions: View>: View {
    let systemImage: String
    let title: String
    let message: String
    let actions: () -> Actions

    @ScaledMetric(relativeTo: .largeTitle) private var iconSize: CGFloat = 44

    init(
        systemImage: String,
        title: String,
        message: String,
        @ViewBuilder actions: @escaping () -> Actions
    ) {
        self.systemImage = systemImage
        self.title = title
        self.message = message
        self.actions = actions
    }

    var body: some View {
        VStack(spacing: Theme.Spacing.medium) {
            ZStack {
                Circle()
                    .fill(Theme.oceanGradient)
                    .opacity(0.16)
                Circle()
                    .stroke(Theme.oceanGradient, lineWidth: 2)
                    .opacity(0.45)
                Image(systemName: systemImage)
                    .font(.system(size: iconSize, weight: .semibold))
                    .foregroundStyle(Theme.oceanGradient)
            }
            .frame(width: 120, height: 120)
            .accessibilityHidden(true)

            Text(title)
                .font(.title2.weight(.bold))
                .multilineTextAlignment(.center)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            VStack(spacing: Theme.Spacing.small) {
                actions()
            }
            .padding(.top, Theme.Spacing.small)
        }
        .padding(Theme.Spacing.large)
        .frame(maxWidth: 360)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension EmptyStateView where Actions == EmptyView {
    init(systemImage: String, title: String, message: String) {
        self.init(systemImage: systemImage, title: title, message: message) { EmptyView() }
    }
}

struct ProgressRing: View {
    let progress: Double   // 0 to 1
    var lineWidth: CGFloat = 10

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.mist, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Theme.oceanGradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeInOut, value: progress)
        }
    }
}

// Turns a country name from Apple Maps, such as "Mexico", into a flag emoji
enum CountryFlag {
    static func emoji(for countryName: String?) -> String? {
        guard let countryName, !countryName.isEmpty else { return nil }
        guard let code = codes[countryName.lowercased()] else { return nil }
        return flag(for: code)
    }

    private static let codes: [String: String] = {
        var result: [String: String] = [:]
        let locales = [Locale.current, Locale(identifier: "en_US")]
        for region in Locale.Region.isoRegions {
            let code = region.identifier
            guard code.count == 2 else { continue }
            for locale in locales {
                if let name = locale.localizedString(forRegionCode: code) {
                    result[name.lowercased()] = code
                }
            }
        }
        return result
    }()

    private static func flag(for code: String) -> String {
        let base: UInt32 = 127_397
        return code.uppercased().unicodeScalars
            .compactMap { Unicode.Scalar(base + $0.value) }
            .map { String($0) }
            .joined()
    }
}
