//
//  PortSearchServiceProtocol.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/22/26.
//

import Foundation

// One search hit, kept simple so the search provider can be swapped later
struct PortSearchResult: Identifiable {
    let id = UUID()
    let name: String
    let locality: String?     // city or town
    let country: String?
    let latitude: Double
    let longitude: Double
    let timeZone: TimeZone?   // MapKit does not always know this

    var subtitle: String {
        [locality, country].compactMap { $0 }.joined(separator: ", ")
    }
}

protocol PortSearchServiceProtocol {
    func search(query: String) async throws -> [PortSearchResult]
    // Fallback when a result has no time zone: look it up from the coordinates
    func resolveTimeZone(latitude: Double, longitude: Double) async -> TimeZone?
}
