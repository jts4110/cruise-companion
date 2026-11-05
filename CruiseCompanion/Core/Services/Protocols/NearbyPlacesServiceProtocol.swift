//
//  NearbyPlacesServiceProtocol.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/27/26.
//

import Foundation
import MapKit

enum NearbyPlaceCategory: String, CaseIterable, Identifiable {
    case food, sights, beaches, shopping

    var id: String { rawValue }

    var title: String {
        switch self {
        case .food: return "Food & Drink"
        case .sights: return "Sights"
        case .beaches: return "Beaches"
        case .shopping: return "Shopping"
        }
    }

    var symbol: String {
        switch self {
        case .food: return "fork.knife"
        case .sights: return "camera"
        case .beaches: return "beach.umbrella"
        case .shopping: return "bag"
        }
    }

    var mapCategories: [MKPointOfInterestCategory] {
        switch self {
        case .food: return [.restaurant, .cafe, .bakery, .brewery, .winery]
        case .sights: return [.museum, .park, .nationalPark, .aquarium, .zoo, .amusementPark, .theater]
        case .beaches: return [.beach]
        case .shopping: return [.store]
        }
    }
}

// One place on the map, kept simple so the provider can be swapped later
struct NearbyPlace: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let address: String?
    let phone: String?
    let website: URL?
    let coordinate: CLLocationCoordinate2D
    let mapItem: MKMapItem   // used for "Open in Maps" and directions

    init(mapItem: MKMapItem) {
        self.mapItem = mapItem
        name = mapItem.name ?? "Unnamed place"
        phone = mapItem.phoneNumber
        website = mapItem.url
        coordinate = mapItem.placemark.coordinate

        let placemark = mapItem.placemark
        let street = [placemark.subThoroughfare, placemark.thoroughfare]
            .compactMap { $0 }
            .joined(separator: " ")
        let parts = [street.isEmpty ? nil : street, placemark.locality].compactMap { $0 }
        address = parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    var phoneURL: URL? {
        guard let phone else { return nil }
        let digits = phone.filter { $0.isNumber || $0 == "+" }
        return URL(string: "tel:\(digits)")
    }

    static func == (lhs: NearbyPlace, rhs: NearbyPlace) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

protocol NearbyPlacesServiceProtocol {
    func places(near coordinate: CLLocationCoordinate2D, radiusMeters: Double, category: NearbyPlaceCategory) async throws -> [NearbyPlace]
}
