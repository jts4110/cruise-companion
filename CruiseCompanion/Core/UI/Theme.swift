//
//  Theme.swift
//  CruiseCompanion
//
import SwiftUI

// One place for spacing and shape, so every screen feels the same.
// Colors come from the asset catalog's AccentColor, which adapts to light and dark mode.
enum Theme {
    enum Spacing {
        static let small: CGFloat = 8
        static let medium: CGFloat = 16
        static let large: CGFloat = 24
    }

    enum Radius {
        static let control: CGFloat = 12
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
            .background(
                isEnabled ? Color.accentColor : Color.gray.opacity(0.4),
                in: RoundedRectangle(cornerRadius: Theme.Radius.control)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}
