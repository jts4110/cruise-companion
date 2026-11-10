//
//  PackingListView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/19/26.
//

import SwiftUI

struct PackingListView: View {
    @State private var viewModel: PackingViewModel
    @State private var showAddItem = false

    init(trip: Trip) {
        _viewModel = State(initialValue: PackingViewModel(trip: trip))
    }

    var body: some View {
        content
            .navigationTitle("Packing List")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddItem = true
                    } label: {
                        Image(systemName: "plus")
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
                    Text("Start with a ready-made list, or add your own items.")
                } actions: {
                    Button("Add Starter List") {
                        Task { await viewModel.addStarterList() }
                    }
                    Button("Add an Item") { showAddItem = true }
                }
            } else {
                list
            }
        }
    }

    private var list: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(viewModel.packedCount) of \(viewModel.items.count) packed")
                        .font(.headline)
                    ProgressView(
                        value: Double(viewModel.packedCount),
                        total: Double(max(viewModel.items.count, 1))
                    )
                }
                .padding(.vertical, 4)
            }

            ForEach(viewModel.groups) { group in
                Section(group.category) {
                    ForEach(group.items) { item in
                        row(item)
                    }
                }
            }
        }
        .refreshable { await viewModel.load() }
    }

    private func row(_ item: PackingItem) -> some View {
        Button {
            Task { await viewModel.togglePacked(item) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: item.isPacked ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(item.isPacked ? Color.green : Color.secondary)
                Text(item.title)
                    .strikethrough(item.isPacked)
                    .foregroundStyle(item.isPacked ? Color.secondary : Color.primary)
                Spacer()
            }
        }
        .buttonStyle(.plain)
        .swipeActions {
            Button(role: .destructive) {
                Task { await viewModel.delete(item) }
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }
}
