//
//  AddExcursionView.swift
//  CruiseCompanion
//
import SwiftUI

struct AddExcursionView: View {
    @Environment(\.dismiss) private var dismiss
    let viewModel: ExcursionsViewModel
    let port: Port

    @State private var title = ""
    @State private var hasStartTime = false
    @State private var startsAt: Date
    @State private var costText = ""
    @State private var notes = ""
    @State private var isSaving = false
    @State private var errorMessage: String?

    init(viewModel: ExcursionsViewModel, port: Port) {
        self.viewModel = viewModel
        self.port = port
        _startsAt = State(initialValue: port.arrivalAt)
    }

    private var parsedCost: Double? {
        Double(costText.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "."))
    }

    private var costIsInvalid: Bool {
        if costText.trimmingCharacters(in: .whitespaces).isEmpty { return false }
        guard let value = parsedCost else { return true }
        return value < 0
    }

    private var isValid: Bool {
        !title.trimmingCharacters(in: .whitespaces).isEmpty && !costIsInvalid
    }

    private var portCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = port.portTimeZone
        return calendar
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Excursion") {
                    TextField("e.g. Snorkeling tour", text: $title)
                    Toggle("Set a start time", isOn: $hasStartTime)
                    if hasStartTime {
                        DatePicker("Starts", selection: $startsAt, displayedComponents: [.date, .hourAndMinute])
                            .environment(\.timeZone, port.portTimeZone)
                            .environment(\.calendar, portCalendar)
                    }
                }

                Section {
                    TextField("Cost (optional)", text: $costText)
                        .keyboardType(.decimalPad)
                    if costIsInvalid {
                        Text("Enter a valid amount, like 49.99")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                } footer: {
                    if hasStartTime {
                        Text("Times are in \(port.timeZone), the port's time zone.")
                    }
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
            .navigationTitle("New Excursion")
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
            try await viewModel.add(
                title: title,
                startsAt: hasStartTime ? startsAt : nil,
                cost: parsedCost,
                notes: notes
            )
            dismiss()
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }
}
