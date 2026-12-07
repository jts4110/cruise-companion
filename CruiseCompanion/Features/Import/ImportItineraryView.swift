//
//  ImportItineraryView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/4/26.
//

import SwiftUI

struct ImportItineraryView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel = ImportItineraryViewModel()
    let onFinished: () -> Void

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Import Itinerary")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                            .disabled(viewModel.stage == .importing)
                    }
                    if viewModel.stage == .preview {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Import") {
                                Task {
                                    if await viewModel.importTrip() {
                                        onFinished()
                                        dismiss()
                                    }
                                }
                            }
                            .disabled(viewModel.includedCount == 0)
                        }
                    }
                }
                .interactiveDismissDisabled(viewModel.stage == .importing)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.stage {
        case .input:
            inputForm
        case .reading:
            progress(viewModel.statusMessage)
        case .preview:
            previewForm
        case .importing:
            progress("Adding your ports and alerts…")
        }
    }

    private func progress(_ text: String) -> some View {
        VStack(spacing: Theme.Spacing.medium) {
            ProgressView()
            Text(text).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Step 1: paste a link or the itinerary text

    private var inputForm: some View {
        Form {
            Section {
                TextEditor(text: $viewModel.input)
                    .frame(minHeight: 180)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)

                PasteButton(payloadType: String.self) { strings in
                    viewModel.input = strings.first ?? ""
                }
            } header: {
                Text("Paste a link or your itinerary")
            } footer: {
                Text("Paste the web address of an itinerary page, or copy the itinerary text from a page or booking email and paste that. Some sites block apps or build their pages in a way the app can’t read. If a link doesn’t work, paste the text instead.")
            }

            Section {
                Label(
                    viewModel.smartReaderAvailable
                        ? "Smart reading is on. Apple Intelligence reads the itinerary on your iPhone."
                        : "Basic reading is on. It works best on text with a date for each port.",
                    systemImage: viewModel.smartReaderAvailable ? "sparkles" : "text.magnifyingglass"
                )
                .font(.footnote)
                .foregroundStyle(.secondary)
            }

            if let message = viewModel.errorMessage {
                Section {
                    Text(message).foregroundStyle(.red)
                }
            }

            Section {
                Button("Read Itinerary") {
                    Task { await viewModel.read() }
                }
                .disabled(viewModel.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    // MARK: - Step 2: check the result

    private var previewForm: some View {
        Form {
            Section("Trip") {
                TextField("Trip name", text: $viewModel.tripName)
                TextField("Ship name (optional)", text: $viewModel.shipName)
            }

            Section {
                Stepper("\(viewModel.leadMinutes) minutes before sailing", value: $viewModel.leadMinutes, in: 0...120, step: 15)
                    .onChange(of: viewModel.leadMinutes) { _, _ in viewModel.updateLeadMinutes() }
            } header: {
                Text("All aboard")
            } footer: {
                Text("Cruise lines list when the ship sails. All aboard is usually earlier.")
            }

            Section {
                ForEach($viewModel.stops) { $stop in
                    stopRow($stop)
                }
            } header: {
                Text("Ports (\(viewModel.includedCount) of \(viewModel.stops.count) ready)")
            } footer: {
                Text("Fix a port’s name to search again. You can fine-tune each port’s times later by opening it and tapping Edit.")
            }

            if let message = viewModel.errorMessage {
                Section {
                    Text(message).foregroundStyle(.red)
                }
            }
        }
    }

    private func stopRow(_ stop: Binding<ImportedStop>) -> some View {
        HStack(alignment: .top, spacing: Theme.Spacing.medium) {
            Toggle("Include", isOn: stop.include)
                .labelsHidden()

            VStack(alignment: .leading, spacing: 4) {
                TextField("Port name", text: stop.raw.name)
                    .font(.headline)
                    .onSubmit {
                        let id = stop.wrappedValue.id
                        let name = stop.wrappedValue.raw.name
                        Task { await viewModel.rename(stopID: id, to: name) }
                    }

                if let place = stop.wrappedValue.place, let zone = stop.wrappedValue.timeZone,
                   let arrival = stop.wrappedValue.arrivalAt, let allAboard = stop.wrappedValue.allAboardAt {
                    Text("\(place.name)\(place.subtitle.isEmpty ? "" : ", \(place.subtitle)")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("Arrives \(arrival.portTimeString(in: zone))")
                        .font(.caption)
                    Text("All aboard \(allAboard.portTimeString(in: zone))")
                        .font(.caption.weight(.semibold))
                } else {
                    Label("Couldn’t find this place. Edit the name and press return.", systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
        }
        .padding(.vertical, 2)
    }
}
