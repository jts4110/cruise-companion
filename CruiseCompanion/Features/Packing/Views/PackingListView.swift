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
            .screenBackground()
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
            .task {
                await viewModel.load()
            }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle, .loading:
            ProgressView("Loading packing list…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .error(let error):
            EmptyStateView(
                systemImage: "wifi.exclamationmark",
                title: "Couldn’t load your list",
                message: UserFacingError.message(for: error)
            ) {
                Button("Try Again") {
                    Task {
                        await viewModel.load()
                    }
                }
            }

        case .loaded:
            if viewModel.items.isEmpty {
                EmptyStateView(
                    systemImage: "suitcase",
                    title: "No packing items yet",
                    message: "Add items manually or start with a cruise essentials checklist."
                ) {
                    if access.canEdit {
                        Button("Add Starter List") {
                            Task {
                                await viewModel.addStarterList()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
            } else {
                List {
                    Section {
                        HStack {
                            Text("Packed")
                                .font(.headline)
                            Spacer()
                            Text("\(viewModel.packedCount) of \(viewModel.items.count)")
                                .foregroundStyle(.secondary)
                        }
                    }

                    ForEach(viewModel.groups) { group in
                        Section(group.category) {
                            ForEach(group.items) { item in
                                packingRow(for: item)
                            }
                            .onDelete { offsets in
                                guard access.canEdit else { return }
                                for index in offsets {
                                    let item = group.items[index]
                                    Task {
                                        await viewModel.delete(item)
                                    }
                                }
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .refreshable {
                    await viewModel.load()
                }
            }
        }
    }

    private func packingRow(for item: PackingItem) -> some View {
        Button {
            guard access.canEdit else { return }
            Task {
                await viewModel.togglePacked(item)
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: item.isPacked ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(item.isPacked ? Color.accentColor : .secondary)
                    .font(.title3)

                Text(item.title)
                    .strikethrough(item.isPacked)
                    .foregroundStyle(item.isPacked ? .secondary : .primary)

                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!access.canEdit)
    }
}
