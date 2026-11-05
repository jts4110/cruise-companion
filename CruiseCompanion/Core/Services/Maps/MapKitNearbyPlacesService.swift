//
//  MapKitNearbyPlacesService.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/27/26.
//

import Foundation
import MapKit

// The only class that searches MapKit for places around a point.
final class MapKitNearbyPlacesService: NearbyPlacesServiceProtocol {

    func places(near coordinate: CLLocationCoordinate2D, radiusMeters: Double, category: NearbyPlaceCategory) async throws -> [NearbyPlace] {
        let request = MKLocalPointsOfInterestRequest(center: coordinate, radius: radiusMeters)
        request.pointOfInterestFilter = MKPointOfInterestFilter(including: category.mapCategories)

        let response: MKLocalSearch.Response
        do {
            response = try await MKLocalSearch(request: request).start()
        } catch let error as MKError where error.code == .placemarkNotFound {
            return []   // nothing nearby is not a failure
        }

        return response.mapItems.prefix(25).map { NearbyPlace(mapItem: $0) }
    }
}
