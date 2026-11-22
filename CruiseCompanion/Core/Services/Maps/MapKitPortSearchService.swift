//
//  MapKitPortSearchService.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/22/26.
//

import Foundation
import MapKit
import CoreLocation

// The only class that talks to MapKit search.
final class MapKitPortSearchService: PortSearchServiceProtocol {

    func search(query: String) async throws -> [PortSearchResult] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return [] }

        // Bias toward cruise ports, then fall back to exactly what was typed
        let biased = try await run("\(trimmed) cruise port")
        if !biased.isEmpty { return biased }
        return try await run(trimmed)
    }

    private func run(_ text: String) async throws -> [PortSearchResult] {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = text

        let response: MKLocalSearch.Response
        do {
            response = try await MKLocalSearch(request: request).start()
        } catch let error as MKError where error.code == .placemarkNotFound {
            return []   // no matches is not a failure
        }

        return response.mapItems.prefix(8).map { item in
            let coordinate = item.location.coordinate
            return PortSearchResult(
                name: item.name ?? "Unknown place",
                locality: item.addressRepresentations?.cityName,
                country: item.addressRepresentations?.regionName,
                latitude: coordinate.latitude,
                longitude: coordinate.longitude,
                timeZone: item.timeZone
            )
        }
    }

    // Fallback when a search result has no time zone: look it up from the coordinates
    func resolveTimeZone(latitude: Double, longitude: Double) async -> TimeZone? {
        let location = CLLocation(latitude: latitude, longitude: longitude)
        guard let request = MKReverseGeocodingRequest(location: location) else { return nil }
        let items = try? await request.mapItems
        return items?.first?.timeZone
    }
}
