//
//  ShareTripView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import SwiftUI

struct ShareTripView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: ShareTripViewModel

    init(trip: Trip) {
        _viewModel = State(initialValue: ShareTripViewModel(trip: trip))
    }

    var body: some View {
        NavigationStack {
            Form {
                inviteSection

                if let invite = viewModel.invite, let message = viewModel.inviteMessage {
                    Section("Invite code (valid for 7 days)") {
                        Text(invite.code)
                            .font(.system(.title2, design: .monospaced).bold())
                            .textSelection(.enabled)
                        ShareLink(item: message) {
                            Label("Send invite", systemImage: "square.and.arrow.up")
                        }
                    }
                }

                Section("Travelers") {
                    Label("You (owner)", systemImage: "person.fill")
                    membersContent
                }

                if let message = viewModel.errorMessage {
                    Section {
                        Text(message).foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Share Trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task { await viewModel.load() }
        }
    }

    private var inviteSection: some View {
        Section {
            Toggle("Allow editing", isOn: $viewModel.canEdit)
            Button {
                Task { await viewModel.createInvite() }
            } label: {
                if viewModel.isCreatingInvite {
                    ProgressView()
                } else {
                    Label("Create invite code", systemImage: "person.badge.plus")
                }
            }
            .disabled(viewModel.isCreatingInvite)
        } header: {
            Text("Invite a travel companion")
        } footer: {
            Text(viewModel.canEdit
                 ? "They can add and change ports, excursions, and packing items."
                 : "They can see everything but not change it.")
        }
    }

    @ViewBuilder
    private var membersContent: some View {
        switch viewModel.members {
        case .idle, .loading:
            LoadingRow(text: "Loading travelers…")

        case .error(let error):
            ErrorRow(message: UserFacingError.message(for: error)) {
                Task { await viewModel.load() }
            }

        case .loaded(let members):
            if members.isEmpty {
                Text("No one has joined yet")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(members) { member in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(member.displayName ?? "Traveler")
                        Text(member.role == "editor" ? "Can edit" : "View only")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    .swipeActions {
                        Button(role: .destructive) {
                            Task { await viewModel.remove(member) }
                        } label: {
                            Label("Remove", systemImage: "person.badge.minus")
                        }
                    }
                }
            }
        }
    }
}
