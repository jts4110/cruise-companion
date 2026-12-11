//
//  ExcursionsViewModel.swift
//  CruiseCompanion
//
import Foundation
import Observation

@MainActor
@Observable
final class ExcursionsViewModel {
    private(set) var state: LoadingState<[Excursion]> = .idle
    var actionError: String?

    let port: Port
    private let service: any ExcursionServiceProtocol
    @ObservationIgnored private var loadTask: Task<Void, Never>?

    // The default service is created here, inside the initializer, which runs on the main actor
    init(port: Port, service: (any ExcursionServiceProtocol)? = nil) {
        self.port = port
        self.service = service ?? CachingExcursionService()
    }

    var excursions: [Excursion] { state.value ?? [] }

    var bookedTotal: Double {
        excursions.filter(\.isBooked).compactMap(\.cost).reduce(0, +)
    }

    // Starts the first load without tying it to a view's lifetime, so SwiftUI cancelling a
    // view's task can never leave the screen stuck on "Loading". Safe to call repeatedly.
    func startLoading() {
        guard loadTask == nil else { return }
        loadTask = Task { [weak self] in
            await self?.load()
            self?.loadTask = nil
        }
    }

    func load() async {
        if state.value == nil { state = .loading }
        do {
            state = .loaded(try await service.fetchExcursions(portId: port.id))
        } catch is CancellationError {
            if state.isLoading { state = .idle }
            return
        } catch let urlError as URLError where urlError.code == .cancelled {
            if state.isLoading { state = .idle }
            return
        } catch {
            state = .error(error)
        }
    }

    func add(title: String, startsAt: Date?, cost: Double?, notes: String) async throws {
        let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let newExcursion = NewExcursion(
            portId: port.id,
            title: title.trimmingCharacters(in: .whitespaces),
            startsAt: startsAt,
            cost: cost,
            notes: trimmedNotes.isEmpty ? nil : trimmedNotes
        )
        try await service.addExcursion(newExcursion)
        await load()
    }

    // Optimistic: flip it on screen right away, and flip it back if the save fails
    func toggleBooked(_ excursion: Excursion) async {
        let newValue = !excursion.isBooked
        update(excursion.id) { $0.isBooked = newValue }
        do {
            try await service.setBooked(id: excursion.id, isBooked: newValue)
        } catch {
            update(excursion.id) { $0.isBooked = !newValue }
            actionError = UserFacingError.message(for: error)
        }
    }

    func delete(_ excursion: Excursion) async {
        do {
            try await service.deleteExcursion(id: excursion.id)
            state = .loaded(excursions.filter { $0.id != excursion.id })
        } catch {
            actionError = UserFacingError.message(for: error)
        }
    }

    private func update(_ id: UUID, _ change: (inout Excursion) -> Void) {
        var list = excursions
        guard let index = list.firstIndex(where: { $0.id == id }) else { return }
        change(&list[index])
        state = .loaded(list)
    }
}
