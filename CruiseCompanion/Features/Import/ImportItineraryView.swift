//
//  ImportItineraryView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/4/26.
//

import SwiftUI
import UniformTypeIdentifiers

struct ImportItineraryView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel = ImportItineraryViewModel()
    @State private var showFilePicker = false
    @State private var showWarning = false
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
                                        if viewModel.warningMessage != nil {
                                            showWarning = true
                                        } else {
                                            dismiss()
                                        }
                                    }
                                }
                            }
                            .disabled(viewModel.includedCount == 0)
                        }
                    }
                }
                .interactiveDismissDisabled(viewModel.stage == .importing)
                .fileImporter(isPresented: $showFilePicker, allowedContentTypes: [.pdf]) { result in
                    switch result {
                    case .success(let url):
                        viewModel.loadPDF(from: url)
                    case .failure(let error):
                        viewModel.showPDFError(error)
                    }
                }
                .alert("Imported, with one problem", isPresented: $showWarning) {
                    Button("OK") { dismiss() }
                } message: {
                    Text(viewModel.warningMessage ?? "")
                }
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

    // MARK: - Step 1: choose a PDF, or paste a link or the itinerary text

    private var inputForm: some View {
        Form {
            Section {
                if let name = viewModel.documentName {
                    Label(name, systemImage: "doc.richtext.fill")
                    Button("Choose a Different PDF") { showFilePicker = true }
                    Button("Remove PDF", role: .destructive) { viewModel.removeDocument() }
                } else {
                    Button {
                        showFilePicker = true
                    } label: {
                        Label("Choose a Confirmation PDF", systemImage: "doc.badge.plus")
                    }
                }
            } header: {
                Text("From a confirmation")
            } footer: {
                Text("Use the confirmation from your cruise line or travel agent. It is read on your phone and is not uploaded or kept. The app picks out the ship, dates, ports, and what’s included, and skips names and payment details.")
            }

            if viewModel.documentName == nil {
                Section {
                    TextEditor(text: $viewModel.input)
                        .frame(minHeight: 160)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)

                    PasteButton(payloadType: String.self) { strings in
                        viewModel.input = strings.first ?? ""
                    }
                } header: {
                    Text("Or paste a link or your itinerary")
                } footer: {
                    Text("Paste the web address of an itinerary page, or copy the itinerary text from a page or booking email and paste that. Some sites block apps or build their pages in a way the app can’t read. If a link doesn’t work, paste the text instead.")
                }
            }

            Section {
                Label(
                    viewModel.smartReaderAvailable
                        ? "Smart reading is on. Apple Intelligence reads other itineraries on your iPhone."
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
                .disabled(!viewModel.canRead)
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
                if let boarding = viewModel.boardingLeadMinutes {
                    Text("Cruise lines list when the ship sails. All aboard is usually earlier. On the first day, your cruise line’s rule is used: be onboard \(ImportItineraryViewModel.durationText(boarding)) before departure.")
                } else {
                    Text("Cruise lines list when the ship sails. All aboard is usually earlier.")
                }
            }

            Section {
                ForEach($viewModel.stops) { $stop in
                    stopRow($stop)
                }
            } header: {
                Text("Ports (\(viewModel.includedCount) of \(viewModel.stops.count) ready)")
            } footer: {
                Text("Each port is shown as City, Country. If one looks wrong, fix its name and press return to search again. You can fine-tune each port’s times later by opening it and tapping Edit.")
            }

            if !viewModel.perks.isEmpty {
                Section {
                    ForEach($viewModel.perks) { $perk in
                        Toggle(isOn: $perk.include) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(perkTitle(perk))
                                    .font(.headline)
                                if let detail = perk.detail, !detail.isEmpty {
                                    Text(detail)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                } header: {
                    Text("Included with your cruise")
                } footer: {
                    Text("These are saved on the trip, so you can check them off as you use them.")
                }
            }

            if let message = viewModel.errorMessage {
                Section {
                    Text(message).foregroundStyle(.red)
                }
            }
        }
    }

    private func perkTitle(_ perk: IncludedPerk) -> String {
        perk.quantity > 1 ? "\(perk.quantity) × \(perk.title)" : perk.title
    }

    private func stopRow(_ stop: Binding<ImportedStop>) -> some View {
        HStack(alignment: .top, spacing: Theme.Spacing.medium) {
            Toggle("Include", isOn: stop.include)
                .labelsHidden()

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    if let flag = CountryFlag.emoji(for: stop.wrappedValue.place?.country) {
                        Text(flag)
                            .accessibilityHidden(true)
                    }
                    TextField("City, Country", text: stop.displayName)
                        .font(.headline)
                        .textInputAutocapitalization(.words)
                        .onSubmit {
                            let id = stop.wrappedValue.id
                            let name = stop.wrappedValue.displayName
                            Task { await viewModel.rename(stopID: id, to: name) }
                        }
                }

                if let zone = stop.wrappedValue.timeZone,
                   stop.wrappedValue.place != nil,
                   let arrival = stop.wrappedValue.arrivalAt,
                   let allAboard = stop.wrappedValue.allAboardAt {
                    Label("Found on the map", systemImage: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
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
