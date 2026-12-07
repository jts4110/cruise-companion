//
//  ImportItineraryViewModel.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/4/26.
//

import Foundation
import Observation

@MainActor
@Observable
final class ImportItineraryViewModel {
    enum Stage { case input, reading, preview, importing }

    var stage: Stage = .input
    var input = ""
    var tripName = ""
    var shipName = ""
    var leadMinutes = 30           // all aboard is this many minutes before the ship sails
    var stops: [ImportedStop] = []
    var errorMessage: String?
    private(set) var statusMessage = ""
    private(set) var usedSmartReader = false

    private let tripService: any TripServiceProtocol
    private let portService: any PortServiceProtocol
    private let searchService: any PortSearchServiceProtocol
    private let notificationService: any NotificationServiceProtocol

    // The default services are created here, inside the initializer, which runs on the main actor
    init(
        tripService: (any TripServiceProtocol)? = nil,
        portService: (any PortServiceProtocol)? = nil,
        searchService: (any PortSearchServiceProtocol)? = nil,
        notificationService: (any NotificationServiceProtocol)? = nil
    ) {
        self.tripService = tripService ?? TripService()
        self.portService = portService ?? PortService()
        self.searchService = searchService ?? MapKitPortSearchService()
        self.notificationService = notificationService ?? LocalNotificationService()
    }

    var smartReaderAvailable: Bool { SmartItineraryReader.isAvailable }
    var includedCount: Int { stops.filter { $0.include && $0.isReady }.count }

    // MARK: - Reading

    func read() async {
        errorMessage = nil
        stage = .reading
        do {
            statusMessage = "Reading the itinerary…"
            let raw = try await extract(from: input)
            guard !raw.stops.isEmpty else { throw ItineraryImportError.nothingFound }

            shipName = raw.shipName ?? ""
            statusMessage = "Finding each port…"
            var resolved: [ImportedStop] = []
            for stop in raw.stops {
                resolved.append(await resolve(stop))
            }
            stops = resolved
            if tripName.isEmpty {
                tripName = shipName.isEmpty ? "Imported cruise" : "\(shipName) cruise"
            }
            stage = .preview
        } catch {
            errorMessage = (error as? ItineraryImportError)?.errorDescription ?? UserFacingError.message(for: error)
            stage = .input
        }
    }

    private func extract(from input: String) async throws -> RawItinerary {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ItineraryImportError.nothingFound }

        var text = trimmed
        let looksLikeLink = trimmed.lowercased().hasPrefix("http") && !trimmed.contains(" ") && !trimmed.contains("\n")
        if looksLikeLink {
            guard let url = URL(string: trimmed) else { throw ItineraryImportError.badURL }
            let html = try await fetchPage(url)
            // Some sites embed the itinerary as JSON. That is the most exact source, so try it first.
            if let found = JSONItineraryFinder.find(in: html), found.stops.count >= 2 {
                usedSmartReader = false
                return found
            }
            text = ItineraryText.plainText(fromHTML: html)
        }
        return await parse(text)
    }

    private func parse(_ text: String) async -> RawItinerary {
        if SmartItineraryReader.isAvailable {
            let focused = ItineraryText.itinerarySection(from: text)
            if let smart = try? await SmartItineraryReader.read(focused), !smart.stops.isEmpty {
                usedSmartReader = true
                return smart
            }
        }
        usedSmartReader = false
        return BasicItineraryReader.read(text)
    }

    private func fetchPage(_ url: URL) async throws -> String {
        guard url.scheme == "https" || url.scheme == "http" else { throw ItineraryImportError.badURL }
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw ItineraryImportError.pageUnavailable
        }
        return String(decoding: data, as: UTF8.self)
    }

    // MARK: - Finding each port

    private func resolve(_ raw: RawStop) async -> ImportedStop {
        var stop = ImportedStop(raw: raw)
        guard let match = (try? await searchService.search(query: raw.name))?.first else { return stop }

        var zone = match.timeZone
        if zone == nil {
            zone = await searchService.resolveTimeZone(latitude: match.latitude, longitude: match.longitude)
        }
        stop.place = match
        stop.timeZone = zone
        if let zone, let times = Self.times(for: raw, in: zone, leadMinutes: leadMinutes) {
            stop.arrivalAt = times.arrival
            stop.allAboardAt = times.allAboard
        }
        return stop
    }

    // Arrival and all-aboard moments, built on the PORT's clock
    static func times(for raw: RawStop, in zone: TimeZone, leadMinutes: Int) -> (arrival: Date, allAboard: Date)? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone

        func moment(minutes: Int) -> Date? {
            calendar.date(from: DateComponents(
                year: raw.year, month: raw.month, day: raw.day,
                hour: minutes / 60, minute: minutes % 60
            ))
        }

        let arrivalMinutes = raw.arrivalMinutes ?? 8 * 60
        let departureMinutes = raw.departureMinutes ?? 17 * 60
        let allAboardMinutes = max(departureMinutes - leadMinutes, arrivalMinutes + 30)

        guard let arrival = moment(minutes: arrivalMinutes),
              let allAboard = moment(minutes: allAboardMinutes) else { return nil }
        return (arrival, allAboard)
    }

    // The all-aboard lead time changed, so rebuild every stop's all-aboard moment
    func updateLeadMinutes() {
        for index in stops.indices {
            guard let zone = stops[index].timeZone,
                  let times = Self.times(for: stops[index].raw, in: zone, leadMinutes: leadMinutes) else { continue }
            stops[index].allAboardAt = times.allAboard
        }
    }

    // The user corrected a port's name, so look it up again
    func rename(stopID: UUID, to name: String) async {
        guard let index = stops.firstIndex(where: { $0.id == stopID }) else { return }
        var raw = stops[index].raw
        raw.name = name
        var updated = await resolve(raw)
        updated.include = stops[index].include
        if let again = stops.firstIndex(where: { $0.id == stopID }) {
            stops[again] = updated
        }
    }

    // MARK: - Saving

    func importTrip() async -> Bool {
        let chosen = stops.filter { $0.include && $0.isReady }
        let name = tripName.trimmingCharacters(in: .whitespaces)
        guard !chosen.isEmpty, !name.isEmpty else {
            errorMessage = "Add a trip name and keep at least one port."
            return false
        }

        stage = .importing
        errorMessage = nil
        do {
            let calendar = Calendar.current
            let start = calendar.startOfDay(for: chosen.compactMap(\.arrivalAt).min() ?? Date())
            let end = calendar.startOfDay(for: chosen.compactMap(\.allAboardAt).max() ?? start)
            let ship = shipName.trimmingCharacters(in: .whitespaces)

            try await tripService.addTrip(NewTrip(
                name: name,
                shipName: ship.isEmpty ? nil : ship,
                startDate: start,
                endDate: end
            ))
            let trips = try await tripService.fetchTrips()
            guard let trip = trips.filter({ $0.name == name }).max(by: { $0.createdAt < $1.createdAt }) else {
                throw ItineraryImportError.saveFailed
            }

            let alertsAllowed = await notificationService.requestAuthorizationIfNeeded()
            var saved = 0
            for stop in chosen {
                guard let place = stop.place, let zone = stop.timeZone,
                      let arrival = stop.arrivalAt, let allAboard = stop.allAboardAt else { continue }
                do {
                    let port = try await portService.addPort(NewPort(
                        tripId: trip.id,
                        name: place.name,
                        country: place.country,
                        latitude: place.latitude,
                        longitude: place.longitude,
                        timeZone: zone.identifier,
                        arrivalAt: arrival,
                        allAboardAt: allAboard,
                        notes: nil
                    ))
                    saved += 1
                    if alertsAllowed { await notificationService.schedule(for: port) }
                } catch {
                    continue
                }
            }
            guard saved > 0 else { throw ItineraryImportError.saveFailed }
            return true
        } catch {
            errorMessage = (error as? ItineraryImportError)?.errorDescription ?? UserFacingError.message(for: error)
            stage = .preview
            return false
        }
    }
}
