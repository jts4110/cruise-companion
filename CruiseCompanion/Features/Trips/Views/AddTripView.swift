//
//  AddTripView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/19/26.
//

import SwiftUI

struct AddTripView: View {
    @Environment(\.dismiss) private var dismiss
    let viewModel: TripsViewModel

    @State private var name = ""
    @State private var shipName = ""
    @State private var startDate = Date()
    @State private var endDate = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
    @State private var isSaving = false
    @State private var errorMessage: String?

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && endDate >= startDate
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Trip") {
                    TextField("Trip name", text: $name)
                    TextField("Ship name (optional)", text: $shipName)
                }

                Section("Dates") {
                    DatePicker("Departure", selection: $startDate, displayedComponents: .date)
                    DatePicker("Return", selection: $endDate, in: startDate..., displayedComponents: .date)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("New Trip")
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
            .onChange(of: startDate) { _, newStart in
                if endDate < newStart { endDate = newStart }
            }
        }
    }

    private func save() async {
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }

        do {
            try await viewModel.addTrip(
                name: name,
                shipName: shipName,
                startDate: startDate,
                endDate: endDate
            )
            dismiss()
        } catch {
            errorMessage = TripsViewModel.friendlyMessage(for: error)
        }
    }
}
