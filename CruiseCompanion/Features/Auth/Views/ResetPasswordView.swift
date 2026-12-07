//
//  ResetPasswordView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/4/26.
//

import SwiftUI

// Shown after the user taps the link in the password reset email
struct ResetPasswordView: View {
    @Environment(AuthService.self) private var authService

    @State private var password = ""
    @State private var confirmation = ""
    @State private var isSaving = false
    @State private var errorMessage: String?

    private var isValid: Bool {
        password.count >= 6 && password == confirmation
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("New password", text: $password)
                        .textContentType(.newPassword)
                    SecureField("Confirm new password", text: $confirmation)
                        .textContentType(.newPassword)
                } footer: {
                    if !confirmation.isEmpty && password != confirmation {
                        Text("The passwords do not match.").foregroundStyle(.red)
                    } else {
                        Text("Use at least 6 characters.")
                    }
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage).foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("New Password")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button("Save") { Task { await save() } }
                            .disabled(!isValid)
                    }
                }
            }
            .interactiveDismissDisabled(true)
        }
    }

    private func save() async {
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }

        do {
            try await authService.updatePassword(password)
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }
}
