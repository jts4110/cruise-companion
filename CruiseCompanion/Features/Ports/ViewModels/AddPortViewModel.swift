//
//  AddPortViewModel.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/23/26.
//

import Foundation
import Observation

// Holds the search and the form for the Add Port screen.
@MainActor
@Observable
final class AddPortViewModel {
    // Search
    var query = ""
    private(set) var results: [PortSearchResult] = []
    private(set) var isSearching = false
    private(set) var searchMessage: String?

    // The chosen port and the form fields
    private(set) var selected: PortSearchResult?
    var name = ""
    private(set) var timeZone: TimeZone?
    var arrivalAt = Date()
    var allAboardAt = Date()
    var notes = ""

    private(set) var isSaving = false
    var errorMessage: String?

    static let allTimeZoneIdentifiers = TimeZone.knownTimeZoneIdentifiers.sorted()

    private let trip: Trip
    private let portsViewModel: PortsViewModel
    private let searchService: any PortSearchServiceProtocol

    // The default search service is created here, inside the initializer, which runs on the main actor
    init(
        trip: Trip,
        portsViewModel: PortsViewModel,
        searchService: (any PortSearchServiceProtocol)? = nil
    ) {
        self.trip = trip
        self.portsViewModel = portsViewModel
        self.searchService = searchService ?? MapKitPortSearchService()
    }

    var needsManualTimeZone: Bool { selected != nil && timeZone == nil }
    var timeOrderIsInvalid: Bool { allAboardAt <= arrivalAt }

    var canSave: Bool {
        selected != nil
        && timeZone != nil
        && !name.trimmingCharacters(in: .whitespaces).isEmpty
        && !timeOrderIsInvalid
        && !isSaving
    }

    func search() async {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        isSearching = true
        searchMessage = nil
        defer { isSearching = false }

        do {
            results = try await searchService.search(query: text)
            if results.isEmpty {
                searchMessage = "No ports found. Try a different spelling, or add the country."
            }
        } catch {
            results = []
            searchMessage = UserFacingError.message(for: error)
        }
    }

    func select(_ result: PortSearchResult) async {
        selected = result
        name = result.name
        errorMessage = nil

        var zone = result.timeZone
        if zone == nil {
            zone = await searchService.resolveTimeZone(latitude: result.latitude, longitude: result.longitude)
        }
        timeZone = zone
        if let zone { applyDefaultTimes(in: zone) }
    }

    // Used only when MapKit and the fallback both fail to find a zone
    func chooseTimeZone(identifier: String) {
        guard let zone = TimeZone(identifier: identifier) else { return }
        timeZone = zone
        applyDefaultTimes(in: zone)
    }

    func backToSearch() {
        selected = nil
        timeZone = nil
        errorMessage = nil
    }

    func save() async -> Bool {
        guard canSave, let selected, let timeZone else { return false }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }

        do {
            try await portsViewModel.addPort(
                name: name,
                country: selected.country,
                latitude: selected.latitude,
                longitude: selected.longitude,
                timeZone: timeZone,
                arrivalAt: arrivalAt,
                allAboardAt: allAboardAt,
                notes: notes
            )
            return true
        } catch {
            errorMessage = UserFacingError.message(for: error)
            return false
        }
    }

    // Starts the trip's first day at 8:00 AM arrival and 5:00 PM all aboard,
    // measured on the PORT's clock, not the phone's.
    private func applyDefaultTimes(in zone: TimeZone) {
        let day = Calendar.current.dateComponents([.year, .month, .day], from: trip.startDate)
        var portCalendar = Calendar(identifier: .gregorian)
        portCalendar.timeZone = zone

        var arrival = day
        arrival.hour = 8
        arrival.minute = 0
        var aboard = day
        aboard.hour = 17
        aboard.minute = 0

        arrivalAt = portCalendar.date(from: arrival) ?? trip.startDate
        allAboardAt = portCalendar.date(from: aboard) ?? trip.startDate
    }
}
