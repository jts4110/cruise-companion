//
//  ItineraryModels.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/4/26.
//

import Foundation

// One stop as read from a web page or pasted text, before the app knows where it is
struct RawStop: Identifiable, Hashable {
    let id = UUID()
    var name: String
    var year: Int
    var month: Int
    var day: Int
    var arrivalMinutes: Int?      // minutes after midnight, on the port's clock
    var departureMinutes: Int?    // when the ship sails
}

struct RawItinerary {
    var shipName: String?
    var stops: [RawStop]
}

// A stop after the app has found its place and time zone
struct ImportedStop: Identifiable {
    let id = UUID()
    var include = true
    var raw: RawStop
    var place: PortSearchResult?
    var timeZone: TimeZone?
    var arrivalAt: Date?
    var allAboardAt: Date?

    var isReady: Bool { place != nil && arrivalAt != nil && allAboardAt != nil }
}

enum ItineraryImportError: LocalizedError {
    case badURL
    case pageUnavailable
    case nothingFound
    case saveFailed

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
        }
    }
}
