//
//  JoinTripView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import SwiftUI

struct JoinTripView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AuthService.self) private var authService
    let viewModel: TripsViewModel

    @State private var code: String
    @State private var isJoining = false
    @State private var errorMessage: String?

    init(viewModel: TripsViewModel, prefilledCode: String?) {
        self.viewModel = viewModel
        _code = State(initialValue: prefilledCode ?? "")
    }

    private var isValid: Bool {
        !code.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Invite code", text: $code)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .font(.system(.body, design: .monospaced))
                } footer: {
                    Text("Ask the trip’s owner to create an invite code in Share Trip.")
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage).foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Join a Trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .disabled(isJoining)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isJoining {
                        ProgressView()
                    } else {
                        Button("Join") { Task { await join() } }
                            .disabled(!isValid)
                    }
                }
            }
            .interactiveDismissDisabled(isJoining)
        }
    }

    private func join() async {
        isJoining = true
        errorMessage = nil
        defer { isJoining = false }

        let name = authService.currentUserEmail?
            .split(separator: "@")
            .first
            .map(String.init) ?? "Traveler"

        do {
            try await viewModel.joinTrip(code: code, displayName: name)
            dismiss()
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }
}
