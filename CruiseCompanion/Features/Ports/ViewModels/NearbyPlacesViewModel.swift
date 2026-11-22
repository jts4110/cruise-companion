//
//  NearbyPlacesViewModel.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/27/26.
//

import Foundation
import MapKit
import Observation

@MainActor
@Observable
final class NearbyPlacesViewModel {
    private(set) var state: LoadingState<[NearbyPlace]> = .idle
    var category: NearbyPlaceCategory = .food

    private(set) var visibleCenter: CLLocationCoordinate2D?
    private var visibleRadius: Double = 1_500
    private var lastSearchCenter: CLLocationCoordinate2D?

    let port: Port
    private let service: any NearbyPlacesServiceProtocol

    // The default service is created here, inside the initializer, which runs on the main actor
    init(port: Port, service: (any NearbyPlacesServiceProtocol)? = nil) {
        self.port = port
        self.service = service ?? MapKitNearbyPlacesService()
    }

    var places: [NearbyPlace] { state.value ?? [] }

    var portCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: port.latitude, longitude: port.longitude)
    }

    // True once the map has moved far enough from the last search to be worth searching again
    var canSearchHere: Bool {
        guard let visibleCenter, let lastSearchCenter else { return false }
        let a = CLLocation(latitude: visibleCenter.latitude, longitude: visibleCenter.longitude)
        let b = CLLocation(latitude: lastSearchCenter.latitude, longitude: lastSearchCenter.longitude)
        return a.distance(from: b) > 300
    }

    func cameraMoved(to region: MKCoordinateRegion) {
        visibleCenter = region.center
        // Half the visible height in meters, kept in a sensible range
        visibleRadius = min(max(region.span.latitudeDelta * 111_000 / 2, 300), 5_000)
    }

    func search(at center: CLLocationCoordinate2D? = nil) async {
        let target = center ?? visibleCenter ?? portCoordinate
        lastSearchCenter = target
        state = .loading
        do {
            state = .loaded(try await service.places(near: target, radiusMeters: visibleRadius, category: category))
        } catch is CancellationError {
            return
        } catch let urlError as URLError where urlError.code == .cancelled {
            return
        } catch {
            state = .error(error)
        }
    }
}
