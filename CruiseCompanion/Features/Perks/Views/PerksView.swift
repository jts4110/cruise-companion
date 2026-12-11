//
//  PerksView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/9/26.
//

import SwiftUI

struct PerksView: View {
    let access: TripAccess

    @State private var viewModel: PerksViewModel
    @State private var showAdd = false

    init(trip: Trip, access: TripAccess) {
        self.access = access
        _viewModel = State(initialValue: PerksViewModel(trip: trip))
    }

    var body: some View {
        content
            .screenBackground()
            .navigationTitle("Included")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if access.canEdit {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            showAdd = true
                        } label: {
                            Image(systemName: "plus")
                        }
                        .accessibilityLabel("Add included item")
                    }
                }
            }
            .sheet(isPresented: $showAdd) {
                AddPerkView(viewModel: viewModel)
            }
            .alert(
                "Something went wrong",
                isPresented: Binding(
                    get: { viewModel.actionError != nil },
                    set: { if !$0 { viewModel.actionError = nil } }
                )
            ) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(viewModel.actionError ?? "")
            }
            .onAppear { viewModel.startLoading() }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle, .loading:
            ProgressView("Loading…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .error(let error):
            EmptyStateView(
                systemImage: "wifi.exclamationmark",
                title: "Couldn’t load this list",
                message: UserFacingError.message(for: error)
            ) {
                Button("Try Again") {
                    viewModel.startLoading()
                }
                .buttonStyle(PrimaryButtonStyle())
            }

        case .loaded(let perks):
            if perks.isEmpty {
                EmptyStateView(
                    systemImage: "gift.fill",
                    title: "Nothing listed yet",
                    message: access.canEdit
                        ? "Dining, drink and Wi-Fi packages and credits from your booking can go here. Importing a confirmation fills this in for you."
                        : "Nothing has been added to this list yet."
                ) {
                    if access.canEdit {
                        Button("Add an Item") { showAdd = true }
                            .buttonStyle(PrimaryButtonStyle())
                    }
                }
            } else {
                List {
                    Section {
                        ForEach(perks) { perk in
                            row(perk)
                        }
                    } footer: {
                        Text("Check items off as you use them, so you know what’s left.")
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .animation(.snappy, value: perks.map(\.usedCount))
                .refreshable { await viewModel.load() }
            }
        }
    }

    private func row(_ perk: TripPerk) -> some View {
        HStack(spacing: Theme.Spacing.medium) {
            Image(systemName: icon(for: perk.title))
                .font(.title3)
                .foregroundStyle(Color.accentColor)
                .frame(width: 32)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(perk.title)
                    .font(.headline)
                if let detail = perk.detail, !detail.isEmpty {
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Text(usedText(perk))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(perk.usedCount >= perk.quantity ? Color.green : Color.secondary)
            }

            Spacer()

            control(perk)
        }
        .listRowBackground(Theme.card)
        .swipeActions {
            if access.canEdit {
                Button(role: .destructive) {
                    Task { await viewModel.delete(perk) }
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }

    // One of something is a simple check mark. Several of something gets a stepper.
    @ViewBuilder
    private func control(_ perk: TripPerk) -> some View {
        if perk.quantity == 1 {
            Button {
                Task { await viewModel.setUsed(perk, to: perk.usedCount >= 1 ? 0 : 1) }
            } label: {
                Image(systemName: perk.usedCount >= 1 ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(perk.usedCount >= 1 ? Color.green : Color.secondary)
                    .symbolEffect(.bounce, value: perk.usedCount)
            }
            .buttonStyle(.plain)
            .disabled(!access.canEdit)
            .accessibilityLabel(perk.usedCount >= 1 ? "Used" : "Not used yet")
            .accessibilityHint(access.canEdit ? "Double tap to change" : "")
        } else {
            Stepper(
                "Used",
                value: Binding(
                    get: { perk.usedCount },
                    set: { newValue in Task { await viewModel.setUsed(perk, to: newValue) } }
                ),
                in: 0...perk.quantity
            )
            .labelsHidden()
            .disabled(!access.canEdit)
            .accessibilityLabel("\(perk.title), used \(perk.usedCount) of \(perk.quantity)")
        }
    }

    private func usedText(_ perk: TripPerk) -> String {
        if perk.quantity == 1 {
            return perk.usedCount >= 1 ? "Used" : "Not used yet"
        }
        return "Used \(perk.usedCount) of \(perk.quantity)"
    }

    private func icon(for title: String) -> String {
        let text = title.lowercased()
        if text.contains("dining") || text.contains("restaurant") || text.contains("meal") { return "fork.knife" }
        if text.contains("beverage") || text.contains("drink") || text.contains("bar") { return "wineglass.fill" }
        if text.contains("wi-fi") || text.contains("wifi") || text.contains("internet") { return "wifi" }
        if text.contains("excursion") || text.contains("tour") { return "figure.hiking" }
        if text.contains("credit") || text.contains("certificate") { return "creditcard.fill" }
        return "gift.fill"
    }
}

struct AddPerkView: View {
    @Environment(\.dismiss) private var dismiss
    let viewModel: PerksViewModel

    @State private var title = ""
    @State private var detail = ""
    @State private var quantity = 1
    @State private var isSaving = false
    @State private var errorMessage: String?

    private var isValid: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What’s included", text: $title)
                    TextField("Details (optional)", text: $detail)
                    Stepper("How many: \(quantity)", value: $quantity, in: 1...20)
                } footer: {
                    Text("For example: Specialty Dining, 3 meals, how many: 2.")
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage).foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Add Included Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button("Save") { Task { await save() } }
                            .disabled(!isValid)
                    }
                }
            }
            .interactiveDismissDisabled(isSaving)
        }
    }

    private func save() async {
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }

        do {
            try await viewModel.add(title: title, detail: detail, quantity: quantity)
            dismiss()
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }
}
