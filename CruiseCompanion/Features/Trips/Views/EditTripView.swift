//
//  EditTripView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/4/26.
//

import SwiftUI

struct EditTripView: View {
    @Environment(\.dismiss) private var dismiss
    let trip: Trip
    let viewModel: TripsViewModel

    @State private var name: String
    @State private var shipName: String
    @State private var startDate: Date
    @State private var endDate: Date
    @State private var isSaving = false
    @State private var errorMessage: String?

    init(trip: Trip, viewModel: TripsViewModel) {
        self.trip = trip
        self.viewModel = viewModel
        _name = State(initialValue: trip.name)
        _shipName = State(initialValue: trip.shipName ?? "")
        _startDate = State(initialValue: trip.startDate)
        _endDate = State(initialValue: trip.endDate)
    }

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

                Section {
                    DatePicker("Departure", selection: $startDate, displayedComponents: .date)
                    DatePicker("Return", selection: $endDate, in: startDate..., displayedComponents: .date)
                } header: {
                    Text("Dates")
                } footer: {
                    Text("A trip moves to the Archive the day after it ends.")
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage).foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Edit Trip")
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
            try await viewModel.updateTrip(trip, name: name, shipName: shipName, startDate: startDate, endDate: endDate)
            dismiss()
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }
}
