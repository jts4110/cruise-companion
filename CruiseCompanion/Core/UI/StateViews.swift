//
//  StateViews.swift
//  CruiseCompanion
//
import SwiftUI

// Shared loading, empty, and error rows, so every list handles its states the same way

struct LoadingRow: View {
    let text: String

    var body: some View {
        HStack(spacing: Theme.Spacing.small) {
            ProgressView()
            Text(text).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

struct EmptyRow: View {
    let systemImage: String
    let title: String
    var message: String? = nil

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.title2)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(title)
                .font(.subheadline.weight(.semibold))
            if let message {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Spacing.small)
        .accessibilityElement(children: .combine)
    }
}

struct ErrorRow: View {
    let message: String
    var systemImage: String = "wifi.exclamationmark"
    var details: String? = nil
    var retry: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.small) {
            Label(message, systemImage: systemImage)
                .foregroundStyle(.secondary)
            if let details {
                Text(details)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            if let retry {
                Button("Try Again", action: retry)
                    .buttonStyle(.borderless)
            }
        }
    }
}
