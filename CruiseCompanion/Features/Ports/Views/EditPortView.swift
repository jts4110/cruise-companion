//
//  EditPortView.swift
//  CruiseCompanion
//
import SwiftUI

struct EditPortView: View {
    @Environment(\.dismiss) private var dismiss
    let port: Port
    let portsViewModel: PortsViewModel

    @State private var name: String
    @State private var arrivalAt: Date
    @State private var allAboardAt: Date
    @State private var notes: String
    @State private var isSaving = false
    @State private var errorMessage: String?

    init(port: Port, portsViewModel: PortsViewModel) {
        self.port = port
        self.portsViewModel = portsViewModel
        _name = State(initialValue: port.name)
        _arrivalAt = State(initialValue: port.arrivalAt)
        _allAboardAt = State(initialValue: port.allAboardAt)
        _notes = State(initialValue: port.notes ?? "")
    }

    private var timeOrderIsInvalid: Bool { allAboardAt <= arrivalAt }

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && !timeOrderIsInvalid
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Port") {
                    TextField("Port name", text: $name)
                    LabeledContent("Time zone", value: port.timeZone)
                }

                Section {
                    portDatePicker("Arrival", selection: $arrivalAt)
                    portDatePicker("All aboard", selection: $allAboardAt)
                    if timeOrderIsInvalid {
                        Text("All aboard must be after arrival.")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                } header: {
                    Text("Times in \(port.timeZone)")
                } footer: {
                    Text("All aboard on your phone: \(allAboardAt.portTimeString(in: .current)). Your alert is rescheduled when you save.")
                }

                Section("Notes") {
                    TextField("Notes (optional)", text: $notes, axis: .vertical)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage).foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle("Edit Port")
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

    // A date picker that shows and edits times on the PORT's clock
    private func portDatePicker(_ title: String, selection: Binding<Date>) -> some View {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = port.portTimeZone
        return DatePicker(title, selection: selection, displayedComponents: [.date, .hourAndMinute])
            .environment(\.timeZone, port.portTimeZone)
            .environment(\.calendar, calendar)
    }

    private func save() async {
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }

        do {
            try await portsViewModel.updatePort(
                port,
                name: name,
                arrivalAt: arrivalAt,
                allAboardAt: allAboardAt,
                notes: notes
            )
            dismiss()
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }
}
