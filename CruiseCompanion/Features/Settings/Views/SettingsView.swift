//
//  SettingsView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/4/26.
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AuthService.self) private var authService
    @Environment(AdsManager.self) private var ads

    @State private var showDeleteConfirmation = false
    @State private var isDeleting = false
    @State private var errorMessage: String?

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Account") {
                    if let email = authService.currentUserEmail {
                        LabeledContent("Email", value: email)
                    }
                }

                Section("Privacy") {
                    Link(destination: AppLinks.privacyPolicy) {
                        Label("Privacy Policy", systemImage: "hand.raised")
                    }
                    Link(destination: AppLinks.termsOfUse) {
                        Label("Terms of Use", systemImage: "doc.text")
                    }
                    if ads.privacyOptionsRequired {
                        Button {
                            Task { await ads.showPrivacyOptions() }
                        } label: {
                            Label("Ad Privacy Options", systemImage: "slider.horizontal.3")
                        }
                    }
                }

                Section("Help") {
                    Link(destination: AppLinks.support) {
                        Label("Support", systemImage: "questionmark.circle")
                    }
                    if let mail = URL(string: "mailto:\(AppLinks.supportEmail)") {
                        Link(destination: mail) {
                            Label("Email Us", systemImage: "envelope")
                        }
                    }
                }

                Section {
                    Text("Alerts, forecasts, and ship positions are conveniences and can be late, wrong, or unavailable. Always confirm all-aboard times with your cruise line.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section {
                    Button(role: .destructive) {
                        showDeleteConfirmation = true
                    } label: {
                        Label("Delete Account", systemImage: "trash")
                    }
                } footer: {
                    Text("Permanently deletes your account, your trips, photos, and sharing. This cannot be undone.")
                }

                Section {
                    LabeledContent("Version", value: appVersion)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .disabled(isDeleting)
                }
            }
            .overlay {
                if isDeleting {
                    ProgressView("Deleting your account…")
                        .padding()
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Theme.Radius.control))
                }
            }
            .confirmationDialog(
                "Delete your account?",
                isPresented: $showDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete Account and All Data", role: .destructive) {
                    Task { await deleteAccount() }
                }
            } message: {
                Text("This cannot be undone. Trips you own are deleted for everyone you shared them with.")
            }
            .alert(
                "Couldn't delete the account",
                isPresented: Binding(
                    get: { errorMessage != nil },
                    set: { if !$0 { errorMessage = nil } }
                )
            ) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func deleteAccount() async {
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await authService.deleteAccount()
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }
}
