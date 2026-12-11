//
//  PackingViewModel.swift
//  CruiseCompanion
//
import Foundation
import Observation

struct PackingGroup: Identifiable {
    let category: String
    let items: [PackingItem]
    var id: String { category }
}

@MainActor
@Observable
final class PackingViewModel {
    static let categories = ["Clothing", "Toiletries", "Documents", "Electronics", "Health", "Other"]

    private static let starterItems: [(title: String, category: String)] = [
        ("Passport", "Documents"),
        ("Boarding documents", "Documents"),
        ("Credit card and some cash", "Documents"),
        ("Swimsuit", "Clothing"),
        ("Comfortable walking shoes", "Clothing"),
        ("Light jacket", "Clothing"),
        ("Formal dinner outfit", "Clothing"),
        ("Sunscreen", "Toiletries"),
        ("Toothbrush and toothpaste", "Toiletries"),
        ("Phone charger", "Electronics"),
        ("Portable battery pack", "Electronics"),
        ("Prescription medications", "Health"),
        ("Motion sickness medicine", "Health"),
        ("Reusable water bottle", "Other"),
        ("Small day bag", "Other")
    ]

    private(set) var state: LoadingState<[PackingItem]> = .idle
    var actionError: String?

    let trip: Trip
    private let service: any PackingServiceProtocol
    @ObservationIgnored private var loadTask: Task<Void, Never>?

    // The default service is created here, inside the initializer, which runs on the main actor
    init(trip: Trip, service: (any PackingServiceProtocol)? = nil) {
        self.trip = trip
        self.service = service ?? CachingPackingService()
    }

    var items: [PackingItem] { state.value ?? [] }
    var packedCount: Int { items.filter(\.isPacked).count }

    var groups: [PackingGroup] {
        let grouped = Dictionary(grouping: items) { $0.category ?? "Other" }
        let names = grouped.keys.sorted { lhs, rhs in
            if lhs == "Other" { return false }   // "Other" always goes last
            if rhs == "Other" { return true }
            return lhs < rhs
        }
        return names.map { name in
            let sorted = (grouped[name] ?? []).sorted {
                $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
            }
            return PackingGroup(category: name, items: sorted)
        }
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
            state = .loaded(try await service.fetchItems(tripId: trip.id))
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

    func addItem(title: String, category: String) async throws {
        let newItem = NewPackingItem(
            tripId: trip.id,
            title: title.trimmingCharacters(in: .whitespaces),
            category: category
        )
        try await service.addItem(newItem)
        await load()
    }

    func addStarterList() async {
        let items = Self.starterItems.map {
            NewPackingItem(tripId: trip.id, title: $0.title, category: $0.category)
        }
        do {
            try await service.addItems(items)
            await load()
        } catch {
            actionError = UserFacingError.message(for: error)
        }
    }

    // Optimistic: flip it on screen right away, and flip it back if the save fails
    func togglePacked(_ item: PackingItem) async {
        let newValue = !item.isPacked
        update(item.id) { $0.isPacked = newValue }
        do {
            try await service.setPacked(id: item.id, isPacked: newValue)
        } catch {
            update(item.id) { $0.isPacked = !newValue }
            actionError = UserFacingError.message(for: error)
        }
    }

    func delete(_ item: PackingItem) async {
        do {
            try await service.deleteItem(id: item.id)
            state = .loaded(items.filter { $0.id != item.id })
        } catch {
            actionError = UserFacingError.message(for: error)
        }
    }

    private func update(_ id: UUID, _ change: (inout PackingItem) -> Void) {
        var list = items
        guard let index = list.firstIndex(where: { $0.id == id }) else { return }
        change(&list[index])
        state = .loaded(list)
    }
}
