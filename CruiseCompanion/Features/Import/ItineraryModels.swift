//
//  ItineraryModels.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/4/26.
//

import Foundation

// A calendar day with no time attached
struct RawDay: Hashable {
    var year: Int
    var month: Int
    var day: Int
}

// One stop as read from a web page, document, or pasted text, before the app knows where it is
struct RawStop: Identifiable, Hashable {
    let id = UUID()
    var name: String
    var year: Int
    var month: Int
    var day: Int
    var arrivalMinutes: Int?          // minutes after midnight, on the port's clock
    var departureMinutes: Int?        // when the ship sails
    var departureDayOffset = 0        // 1 or more when the ship stays overnight
    var isEmbarkation = false
    var isTender = false
}

// A package or credit that comes with the booking, such as "2 × Specialty Dining"
struct IncludedPerk: Identifiable, Hashable {
    let id = UUID()
    var include = true
    var title: String
    var detail: String?
    var quantity: Int
}

struct RawItinerary {
    var shipName: String?
    var stops: [RawStop]
    var tripTitle: String? = nil
    var sailingStart: RawDay? = nil
    var sailingEnd: RawDay? = nil
    var boardingLeadMinutes: Int? = nil   // how long before sailing everyone must be onboard on day one
    var perks: [IncludedPerk] = []
}

// Turns whatever a cruise site calls a port into a simple "City, Country" name
enum PortNaming {
    // When true, the saved port name is "Cozumel, Mexico". When false it is just "Cozumel",
    // and the country is still saved separately and shown with a flag on the port screens.
    static let includeCountryInSavedName = false

    // Words that describe a dock, not a place. "Port of", "Harbor" and "Port" are left alone on
    // purpose, because Port of Spain, Bar Harbor, and Port Canaveral are real city names.
    private static let facilityWords =
        "(?:cruise\\s+(?:terminal|port|center|centre)|ferry\\s+terminal|tender\\s+port|\\(tender\\))"

    // Splits "Cozumel, Mexico" into the city and the country text
    static func parts(from text: String) -> (city: String, country: String?) {
        let cleaned = text.replacingOccurrences(
            of: facilityWords,
            with: " ",
            options: [.regularExpression, .caseInsensitive]
        )
        let pieces = cleaned
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let city = (pieces.first ?? "")
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        let country: String? = pieces.count > 1 ? pieces.last : nil
        return (city, country)
    }

    static func displayName(city: String, country: String?) -> String {
        guard let country, !country.isEmpty, country.lowercased() != city.lowercased() else {
            return city
        }
        return "\(city), \(country)"
    }

    static func initialDisplayName(from rawName: String) -> String {
        let pieces = parts(from: rawName)
        return displayName(city: pieces.city, country: pieces.country)
    }

    // The name that is stored on the port
    static func savedName(city: String, country: String?) -> String {
        includeCountryInSavedName ? displayName(city: city, country: country) : city
    }
}

// A stop after the app has found its place and time zone
struct ImportedStop: Identifiable {
    let id = UUID()
    var include = true
    var raw: RawStop
    var displayName: String          // "City, Country", shown and editable in the preview
    var place: PortSearchResult?
    var timeZone: TimeZone?
    var arrivalAt: Date?
    var allAboardAt: Date?

    init(raw: RawStop) {
        self.raw = raw
        self.displayName = PortNaming.initialDisplayName(from: raw.name)
    }

    var isReady: Bool { place != nil && arrivalAt != nil && allAboardAt != nil }
}

enum ItineraryImportError: LocalizedError {
    case badURL
    case pageUnavailable
    case nothingFound
    case saveFailed
    case pdfUnreadable

    var errorDescription: String? {
        switch self {
        case .badURL:
            return "That doesn’t look like a web address."
        case .pageUnavailable:
            return "We couldn’t open that page. Some sites block apps. Copy the itinerary from the page and paste the text here instead."
        case .nothingFound:
            return "We couldn’t find an itinerary. If you pasted a link, try opening the page, copying the itinerary text, and pasting that instead."
        case .saveFailed:
            return "We couldn’t save the trip. Please try again."
        case .pdfUnreadable:
            return "We couldn’t read any text in that PDF. It may be a scan or a photo. Open it, copy the text, and paste it here instead."
        }
    }
}
