//
//  AddPackingItemView.swift
//  CruiseCompanion
//
import SwiftUI

struct AddPackingItemView: View {
    @Environment(\.dismiss) private var dismiss
    let viewModel: PackingViewModel

    @State private var title = ""
    @State private var category = "Clothing"
    @State private var isSaving = false
    @State private var errorMessage: String?

    private var isValid: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Item") {
                    TextField("e.g. Sunglasses", text: $title)
                    Picker("Category", selection: $category) {
                        ForEach(PackingViewModel.categories, id: \.self) { name in
                            Text(name).tag(name)
                        }
                    }
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage).foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("New Item")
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
            try await viewModel.addItem(title: title, category: category)
            dismiss()
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }
}
