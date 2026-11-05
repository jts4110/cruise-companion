//
//  AddPortView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/19/26.
//

import SwiftUI

struct AddPortView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: AddPortViewModel

    init(trip: Trip, portsViewModel: PortsViewModel) {
        _viewModel = State(initialValue: AddPortViewModel(trip: trip, portsViewModel: portsViewModel))
    }

    var body: some View {
        NavigationStack {
            Form {
                if viewModel.selected == nil {
                    searchSections
                } else {
                    detailSections
                }
            }
            .navigationTitle("Add Port")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .disabled(viewModel.isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if viewModel.selected != nil {
                        if viewModel.isSaving {
                            ProgressView()
                        } else {
                            Button("Save") {
                                Task { if await viewModel.save() { dismiss() } }
                            }
                            .disabled(!viewModel.canSave)
                        }
                    }
                }
            }
            .interactiveDismissDisabled(viewModel.isSaving)
        }
    }

    // MARK: - find the port

    @ViewBuilder
    private var searchSections: some View {
        Section("Find a port") {
            HStack {
                TextField("e.g. Cozumel, Southampton", text: $viewModel.query)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit { Task { await viewModel.search() } }
                if viewModel.isSearching {
                    ProgressView()
                }
            }
        }

        if let message = viewModel.searchMessage {
            Section {
                Text(message).foregroundStyle(.secondary)
            }
        }

        if !viewModel.results.isEmpty {
            Section("Results") {
                ForEach(viewModel.results) { result in
                    Button {
                        Task { await viewModel.select(result) }
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(result.name).foregroundStyle(.primary)
                            if !result.subtitle.isEmpty {
                                Text(result.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - set the times

    @ViewBuilder
    private var detailSections: some View {
        Section("Port") {
            TextField("Port name", text: $viewModel.name)
            if let country = viewModel.selected?.country {
                LabeledContent("Country", value: country)
            }
            if let zone = viewModel.timeZone {
                LabeledContent("Time zone", value: zone.identifier)
            } else {
                Picker("Time zone", selection: Binding(
                    get: { "" },
                    set: { viewModel.chooseTimeZone(identifier: $0) }
                )) {
                    Text("Choose…").tag("")
                    ForEach(AddPortViewModel.allTimeZoneIdentifiers, id: \.self) { identifier in
                        Text(identifier).tag(identifier)
                    }
                }
            }
            Button("Choose a different port") { viewModel.backToSearch() }
        }

        if let zone = viewModel.timeZone {
            Section {
                portDatePicker("Arrival", selection: $viewModel.arrivalAt, zone: zone)
                portDatePicker("All aboard", selection: $viewModel.allAboardAt, zone: zone)
                if viewModel.timeOrderIsInvalid {
                    Text("All aboard must be after arrival.")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            } header: {
                Text("Times in \(zone.identifier)")
            } footer: {
                Text("All aboard: \(viewModel.allAboardAt.portTimeString(in: zone)). On your phone that is \(viewModel.allAboardAt.portTimeString(in: .current)).")
            }

            Section("Notes") {
                TextField("Notes (optional)", text: $viewModel.notes, axis: .vertical)
            }
        }

        if let message = viewModel.errorMessage {
            Section {
                Text(message).foregroundStyle(.red)
            }
        }
    }

    // A date picker that shows and edits times on the PORT's clock
    private func portDatePicker(_ title: String, selection: Binding<Date>, zone: TimeZone) -> some View {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return DatePicker(title, selection: selection, displayedComponents: [.date, .hourAndMinute])
            .environment(\.timeZone, zone)
            .environment(\.calendar, calendar)
    }
}
