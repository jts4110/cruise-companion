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
            let coordinate = item.placemark.coordinate
            return PortSearchResult(
                name: item.name ?? "Unknown place",
                locality: item.placemark.locality,
                country: item.placemark.country,
                latitude: coordinate.latitude,
                longitude: coordinate.longitude,
                timeZone: item.timeZone
            )
        }
    }

    func resolveTimeZone(latitude: Double, longitude: Double) async -> TimeZone? {
        let location = CLLocation(latitude: latitude, longitude: longitude)
        let placemarks = try? await CLGeocoder().reverseGeocodeLocation(location)
        return placemarks?.first?.timeZone
    }
}
