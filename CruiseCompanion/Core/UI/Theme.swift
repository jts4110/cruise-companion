//
//  Theme.swift
//  CruiseCompanion
//
import SwiftUI
import UIKit

// The app's look: an ocean palette, soft backgrounds, rounded cards, and friendly type.
enum Theme {
    enum Spacing {
        static let small: CGFloat = 8
        static let medium: CGFloat = 16
        static let large: CGFloat = 24
    }

    enum Radius {
        static let control: CGFloat = 14
        static let card: CGFloat = 20
    }

    // These colors switch between light and dark mode on their own
    static let background = Color(light: Color(hex: 0xEEF4F8), dark: Color(hex: 0x08131C))
    static let card = Color(light: .white, dark: Color(hex: 0x12232F))
    static let mist = Color(light: Color(hex: 0xD6E6EE), dark: Color(hex: 0x1D3342))
    static let sunset = Color(light: Color(hex: 0xC2410C), dark: Color(hex: 0xFB923C))

    // Fixed colors, for places that always sit on a dark photo or gradient
    static let deepSea = Color(hex: 0x0B3C5D)
    static let shallows = Color(hex: 0x0B7A9E)
    static let sunsetBadge = Color(hex: 0xC2410C)

    static let oceanGradient = LinearGradient(
        colors: [Color(hex: 0x0B3C5D), Color(hex: 0x0B7A9E)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }

    // A color with one value in light mode and another in dark mode
    init(light: Color, dark: Color) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
    }
}

// The one big call-to-action button style
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(Theme.Spacing.medium)
            .background {
                RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                    .fill(isEnabled ? AnyShapeStyle(Theme.oceanGradient) : AnyShapeStyle(Color.gray.opacity(0.4)))
            }
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

// A white (or dark navy) rounded card with a soft shadow
struct CardStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
            .shadow(color: .black.opacity(0.07), radius: 10, x: 0, y: 4)
    }
}

extension View {
    func cardStyle() -> some View {
        modifier(CardStyle())
    }

    func screenBackground() -> some View {
        background(Theme.background.ignoresSafeArea())
    }

    // Row styling for cards inside a List: no separator, no row background, and room between cards
    func cardRow(
        top: CGFloat = 6,
        bottom: CGFloat = 6,
        horizontal: CGFloat = Theme.Spacing.medium
    ) -> some View {
        self
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: top, leading: horizontal, bottom: bottom, trailing: horizontal))
    }
}
