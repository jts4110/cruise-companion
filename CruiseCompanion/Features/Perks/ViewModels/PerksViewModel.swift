//
//  PerksViewModel.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/9/26.
//

import Foundation
import Observation

@MainActor
@Observable
final class PerksViewModel {
    private(set) var state: LoadingState<[TripPerk]> = .idle
    var actionError: String?

    let trip: Trip
    private let service: any PerkServiceProtocol
    @ObservationIgnored private var loadTask: Task<Void, Never>?

    // The default service is created here, inside the initializer, which runs on the main actor
    init(trip: Trip, service: (any PerkServiceProtocol)? = nil) {
        self.trip = trip
        self.service = service ?? CachingPerkService()
    }

    var perks: [TripPerk] { state.value ?? [] }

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
            state = .loaded(try await service.fetchPerks(tripId: trip.id))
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

    func add(title: String, detail: String, quantity: Int) async throws {
        let cleanDetail = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        let perk = NewTripPerk(
            tripId: trip.id,
            title: title.trimmingCharacters(in: .whitespaces),
            detail: cleanDetail.isEmpty ? nil : cleanDetail,
            quantity: max(1, quantity)
        )
        try await service.addPerk(perk)
        await load()
    }

    // Optimistic: change it on screen right away, and put it back if the save fails
    func setUsed(_ perk: TripPerk, to count: Int) async {
        let clamped = min(max(count, 0), perk.quantity)
        let previous = perk.usedCount
        update(perk.id) { $0.usedCount = clamped }
        do {
            try await service.setUsedCount(id: perk.id, count: clamped)
        } catch {
            update(perk.id) { $0.usedCount = previous }
            actionError = UserFacingError.message(for: error)
        }
    }

    func delete(_ perk: TripPerk) async {
        do {
            try await service.deletePerk(id: perk.id)
            state = .loaded(perks.filter { $0.id != perk.id })
        } catch {
            actionError = UserFacingError.message(for: error)
        }
    }

    private func update(_ id: UUID, _ change: (inout TripPerk) -> Void) {
        var list = perks
        guard let index = list.firstIndex(where: { $0.id == id }) else { return }
        change(&list[index])
        state = .loaded(list)
    }
}
