//
//  ImportItineraryViewModel.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/4/26.
//

import Foundation
import Observation
import PDFKit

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
    var perks: [IncludedPerk] = []
    var errorMessage: String?
    private(set) var warningMessage: String?
    private(set) var statusMessage = ""
    private(set) var usedSmartReader = false
    private(set) var documentName: String?
    private(set) var boardingLeadMinutes: Int?

    private var documentText: String?
    private var sailingStart: RawDay?
    private var sailingEnd: RawDay?

    private let tripService: any TripServiceProtocol
    private let portService: any PortServiceProtocol
    private let perkService: any PerkServiceProtocol
    private let searchService: any PortSearchServiceProtocol
    private let notificationService: any NotificationServiceProtocol

    // The default services are created here, inside the initializer, which runs on the main actor
    init(
        tripService: (any TripServiceProtocol)? = nil,
        portService: (any PortServiceProtocol)? = nil,
        perkService: (any PerkServiceProtocol)? = nil,
        searchService: (any PortSearchServiceProtocol)? = nil,
        notificationService: (any NotificationServiceProtocol)? = nil
    ) {
        self.tripService = tripService ?? TripService()
        self.portService = portService ?? PortService()
        self.perkService = perkService ?? PerkService()
        self.searchService = searchService ?? MapKitPortSearchService()
        self.notificationService = notificationService ?? LocalNotificationService()
    }

    var smartReaderAvailable: Bool { SmartItineraryReader.isAvailable }
    var includedCount: Int { stops.filter { $0.include && $0.isReady }.count }
    var canRead: Bool {
        documentText != nil || !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // MARK: - Choosing a PDF

    // The PDF is read on this phone. Nothing is uploaded and the file is not kept.
    func loadPDF(from url: URL) {
        errorMessage = nil
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }

        guard let document = PDFDocument(url: url),
              let text = document.string,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = ItineraryImportError.pdfUnreadable.errorDescription
            return
        }
        documentText = ItineraryText.normalizeLines(text)
        documentName = url.lastPathComponent
    }

    func removeDocument() {
        documentText = nil
        documentName = nil
    }

    func showPDFError(_ error: Error) {
        errorMessage = "We couldn’t open that file. Please try again."
    }

    // MARK: - Reading

    func read() async {
        errorMessage = nil
        stage = .reading
        do {
            statusMessage = "Reading the itinerary…"
            let raw = try await extract(from: documentText ?? input)
            guard !raw.stops.isEmpty else { throw ItineraryImportError.nothingFound }

            shipName = raw.shipName ?? ""
            perks = raw.perks
            boardingLeadMinutes = raw.boardingLeadMinutes
            sailingStart = raw.sailingStart
            sailingEnd = raw.sailingEnd

            statusMessage = "Finding each port…"
            var resolved: [ImportedStop] = []
            for stop in raw.stops {
                resolved.append(await resolve(stop))
            }
            stops = resolved
            if tripName.isEmpty {
                tripName = raw.tripTitle ?? (shipName.isEmpty ? "Imported cruise" : "\(shipName) cruise")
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
        // Confirmations from a cruise line or travel agent have a standard table, so try that first
        if let confirmation = ConfirmationReader.read(text) {
            usedSmartReader = false
            return confirmation
        }

        var result: RawItinerary
        if SmartItineraryReader.isAvailable,
           let smart = try? await SmartItineraryReader.read(ItineraryText.itinerarySection(from: text)),
           !smart.stops.isEmpty {
            usedSmartReader = true
            result = smart
        } else {
            usedSmartReader = false
            result = BasicItineraryReader.read(text)
        }
        result.perks = ConfirmationReader.perks(in: text)
        return result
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

        // Show "City, Country" instead of the map's name for the spot, which can be a terminal or a pier.
        // The city keeps the itinerary's own wording, and the country comes from the map match.
        let typed = PortNaming.parts(from: raw.name)
        let city = typed.city.isEmpty ? (match.locality ?? match.name) : typed.city
        stop.displayName = PortNaming.displayName(city: city, country: match.country ?? typed.country)

        if let zone,
           let times = Self.times(for: raw, in: zone, leadMinutes: leadMinutes, embarkLeadMinutes: boardingLeadMinutes) {
            stop.arrivalAt = times.arrival
            stop.allAboardAt = times.allAboard
        }
        return stop
    }

    // Arrival and all-aboard moments, built on the PORT's clock. On the first day, the cruise
    // line's own boarding rule is used when the document states one.
    static func times(
        for raw: RawStop,
        in zone: TimeZone,
        leadMinutes: Int,
        embarkLeadMinutes: Int? = nil
    ) -> (arrival: Date, allAboard: Date)? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone

        guard let arrivalDay = calendar.date(from: DateComponents(year: raw.year, month: raw.month, day: raw.day)),
              let departureDay = calendar.date(byAdding: .day, value: raw.departureDayOffset, to: arrivalDay) else {
            return nil
        }

        func moment(minutes: Int, on day: Date) -> Date? {
            calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day)
        }

        let lead = raw.isEmbarkation ? (embarkLeadMinutes ?? leadMinutes) : leadMinutes
        let arrivalMinutes = raw.arrivalMinutes ?? 8 * 60
        let departureMinutes = raw.departureMinutes ?? 17 * 60

        guard let arrival = moment(minutes: arrivalMinutes, on: arrivalDay),
              let departure = moment(minutes: departureMinutes, on: departureDay) else { return nil }

        let allAboard = max(
            departure.addingTimeInterval(-Double(lead) * 60),
            arrival.addingTimeInterval(30 * 60)
        )
        return (arrival, allAboard)
    }

    // The all-aboard lead time changed, so rebuild every stop's all-aboard moment
    func updateLeadMinutes() {
        for index in stops.indices {
            guard let zone = stops[index].timeZone,
                  let times = Self.times(
                    for: stops[index].raw,
                    in: zone,
                    leadMinutes: leadMinutes,
                    embarkLeadMinutes: boardingLeadMinutes
                  ) else { continue }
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
        warningMessage = nil
        do {
            let calendar = Calendar.current
            func day(_ parts: RawDay?) -> Date? {
                guard let parts else { return nil }
                return calendar.date(from: DateComponents(year: parts.year, month: parts.month, day: parts.day))
            }

            // The sailing dates on a confirmation are exact. Otherwise use the first and last port.
            let start = day(sailingStart) ?? calendar.startOfDay(for: chosen.compactMap(\.arrivalAt).min() ?? Date())
            let end = day(sailingEnd) ?? calendar.startOfDay(for: chosen.compactMap(\.allAboardAt).max() ?? start)
            let ship = shipName.trimmingCharacters(in: .whitespaces)

            try await tripService.addTrip(NewTrip(
                name: name,
                shipName: ship.isEmpty ? nil : ship,
                startDate: start,
                endDate: max(start, end)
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

                // The port is saved under the city name, with the country in its own field
                let typed = PortNaming.parts(from: stop.displayName)
                let city = typed.city.isEmpty ? (place.locality ?? place.name) : typed.city
                let country = place.country ?? typed.country

                do {
                    let port = try await portService.addPort(NewPort(
                        tripId: trip.id,
                        name: PortNaming.savedName(city: city, country: country),
                        country: country,
                        latitude: place.latitude,
                        longitude: place.longitude,
                        timeZone: zone.identifier,
                        arrivalAt: arrival,
                        allAboardAt: allAboard,
                        notes: note(for: stop)
                    ))
                    saved += 1
                    if alertsAllowed { await notificationService.schedule(for: port) }
                } catch {
                    continue
                }
            }
            guard saved > 0 else { throw ItineraryImportError.saveFailed }

            // The included items are saved last. A problem here must not undo the trip.
            let chosenPerks = perks.filter(\.include)
            if !chosenPerks.isEmpty {
                do {
                    try await perkService.addPerks(chosenPerks.map {
                        NewTripPerk(tripId: trip.id, title: $0.title, detail: $0.detail, quantity: $0.quantity)
                    })
                } catch {
                    warningMessage = "Your trip and ports were imported, but the included items couldn’t be saved. You can add them from the trip’s Included screen."
                }
            }
            return true
        } catch {
            errorMessage = (error as? ItineraryImportError)?.errorDescription ?? UserFacingError.message(for: error)
            stage = .preview
            return false
        }
    }

    // A short note saved on the port itself
    private func note(for stop: ImportedStop) -> String? {
        if stop.raw.isEmbarkation {
            guard let lead = boardingLeadMinutes else { return "Embarkation port." }
            return "Embarkation port. Be onboard \(Self.durationText(lead)) before departure."
        }
        if stop.raw.isTender {
            return "Tender port: small boats take you ashore, so allow extra time."
        }
        return nil
    }

    static func durationText(_ minutes: Int) -> String {
        if minutes % 60 == 0 {
            let hours = minutes / 60
            return hours == 1 ? "1 hour" : "\(hours) hours"
        }
        return "\(minutes) minutes"
    }
}
