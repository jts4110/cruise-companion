//
//  PackingListView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/19/26.
//

import SwiftUI

struct PackingListView: View {
    let access: TripAccess

    @State private var viewModel: PackingViewModel
    @State private var showAddItem = false

    init(trip: Trip, access: TripAccess) {
        self.access = access
        _viewModel = State(initialValue: PackingViewModel(trip: trip))
    }

    var body: some View {
        content
            .navigationTitle("Packing List")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if access.canEdit {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            showAddItem = true
                        } label: {
                            Image(systemName: "plus")
                        }
                        .accessibilityLabel("Add item")
                    }
                }
            }
            .sheet(isPresented: $showAddItem) {
                AddPackingItemView(viewModel: viewModel)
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
            .task { await viewModel.load() }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle, .loading:
            ProgressView("Loading packing list…")

        case .error(let error):
            ContentUnavailableView {
                Label("Couldn't load your list", systemImage: "wifi.exclamationmark")
            } description: {
                Text(UserFacingError.message(for: error))
            } actions: {
                Button("Try Again") {
                    Task { await viewModel.load() }
                }
            }

        case .loaded(let items):
            if items.isEmpty {
                ContentUnavailableView {
                    Label("Nothing to pack yet", systemImage: "suitcase")
                } description: {
                    Text(access.canEdit ? "Start with a ready-made list, or add your own items." : "Nothing has been added to this list yet.")
                } actions: {
                    if access.canEdit {
                        Button("Add Starter List") {
                            Task { await viewModel.addStarterList() }
                        }
                        Button("Add an Item") { showAddItem = true }
                    }
                }
            } else {
                list
            }
        }
    }

    private var list: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: Theme.Spacing.small) {
                    Text("\(viewModel.packedCount) of \(viewModel.items.count) packed")
                        .font(.headline)
                    ProgressView(
                        value: Double(viewModel.packedCount),
                        total: Double(max(viewModel.items.count, 1))
                    )
                    .animation(.easeInOut, value: viewModel.packedCount)
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Packing progress")
                .accessibilityValue("\(viewModel.packedCount) of \(viewModel.items.count) items packed")
            }

            ForEach(viewModel.groups) { group in
                Section {
                    ForEach(group.items) { item in
                        row(item)
                    }
                } header: {
                    Text(group.category)
                        .accessibilityAddTraits(.isHeader)
                }
            }
        }
        .animation(.default, value: viewModel.items.map(\.id))
        .refreshable { await viewModel.load() }
    }

    private func row(_ item: PackingItem) -> some View {
        Button {
            Task { await viewModel.togglePacked(item) }
        } label: {
            HStack(spacing: Theme.Spacing.medium) {
                Image(systemName: item.isPacked ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(item.isPacked ? Color.green : Color.secondary)
                    .accessibilityHidden(true)
                Text(item.title)
                    .strikethrough(item.isPacked)
                    .foregroundStyle(item.isPacked ? Color.secondary : Color.primary)
                Spacer()
            }
            .animation(.default, value: item.isPacked)
        }
        .buttonStyle(.plain)
        .disabled(!access.canEdit)
        .accessibilityValue(item.isPacked ? "Packed" : "Not packed")
        .accessibilityHint(access.canEdit ? "Double tap to change" : "")
        .sensoryFeedback(.selection, trigger: item.isPacked)
        .swipeActions {
            if access.canEdit {
                Button(role: .destructive) {
                    Task { await viewModel.delete(item) }
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }
}
