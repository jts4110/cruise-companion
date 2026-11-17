//
//  SampleDataSeeder.swift
//  CruiseCompanion
//
#if DEBUG
import Foundation

// Debug-only: fills the signed-in account with realistic data for demos and for testing lots of data.
// Everything it creates has a name starting with "Sample:" so it can be removed in one step.
@MainActor
enum SampleDataSeeder {
    private struct Stop {
        let name: String
        let country: String
        let latitude: Double
        let longitude: Double
        let timeZone: String
    }

    private static let stops: [Stop] = [
        Stop(name: "Cozumel", country: "Mexico", latitude: 20.42, longitude: -86.92, timeZone: "America/Cancun"),
        Stop(name: "Roatán", country: "Honduras", latitude: 16.32, longitude: -86.54, timeZone: "America/Tegucigalpa"),
        Stop(name: "Belize City", country: "Belize", latitude: 17.50, longitude: -88.19, timeZone: "America/Belize"),
        Stop(name: "Grand Cayman", country: "Cayman Islands", latitude: 19.29, longitude: -81.37, timeZone: "America/Cayman"),
        Stop(name: "Ocho Rios", country: "Jamaica", latitude: 18.41, longitude: -77.10, timeZone: "America/Jamaica"),
        Stop(name: "Nassau", country: "Bahamas", latitude: 25.06, longitude: -77.35, timeZone: "America/Nassau"),
        Stop(name: "San Juan", country: "Puerto Rico", latitude: 18.47, longitude: -66.12, timeZone: "America/Puerto_Rico")
    ]

    private static let demoPacking: [(title: String, category: String)] = [
        ("Passport", "Documents"), ("Boarding documents", "Documents"), ("Travel insurance card", "Documents"),
        ("Swimsuit", "Clothing"), ("Walking shoes", "Clothing"), ("Light jacket", "Clothing"), ("Formal dinner outfit", "Clothing"),
        ("Sunscreen", "Toiletries"), ("Toothbrush", "Toiletries"),
        ("Phone charger", "Electronics"), ("Portable battery", "Electronics"),
        ("Motion sickness medicine", "Health"), ("Prescriptions", "Health"),
        ("Water bottle", "Other"), ("Day bag", "Other")
    ]

    static func seedDemoTrip() async throws {
        try await seed(name: "Sample: Western Caribbean", startsInDays: 2, portCount: 7, packingCount: 0, withExcursions: true)
    }

    static func seedStressTrip() async throws {
        try await seed(name: "Sample: Stress Test (lots of data)", startsInDays: 20, portCount: 40, packingCount: 60, withExcursions: false)
    }

    static func removeSampleData() async throws {
        let tripService = TripService()
        let samples = try await tripService.fetchTrips().filter { $0.name.hasPrefix("Sample:") }
        for trip in samples {
            try await tripService.deleteTrip(id: trip.id)   // ports, excursions, and packing items cascade
        }
    }

    // packingCount 0 means "use the realistic demo list"
    private static func seed(name: String, startsInDays: Int, portCount: Int, packingCount: Int, withExcursions: Bool) async throws {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: Date().addingTimeInterval(Double(startsInDays) * 86_400))
        let end = calendar.date(byAdding: .day, value: portCount + 1, to: start) ?? start

        let tripService = TripService()
        try await tripService.addTrip(NewTrip(name: name, shipName: "Sample Voyager", startDate: start, endDate: end))
        let trips = try await tripService.fetchTrips()
        guard let trip = trips.filter({ $0.name == name }).max(by: { $0.createdAt < $1.createdAt }) else { return }

        let portService = PortService()
        var createdPorts: [Port] = []
        for index in 0..<portCount {
            let stop = stops[index % stops.count]
            let title = index < stops.count ? stop.name : "\(stop.name) (stop \(index + 1))"
            let zone = TimeZone(identifier: stop.timeZone) ?? .current
            let day = calendar.date(byAdding: .day, value: index + 1, to: start) ?? start

            let port = try await portService.addPort(NewPort(
                tripId: trip.id,
                name: title,
                country: stop.country,
                latitude: stop.latitude,
                longitude: stop.longitude,
                timeZone: stop.timeZone,
                arrivalAt: portTime(hour: 8, on: day, in: zone),
                allAboardAt: portTime(hour: 17, on: day, in: zone),
                notes: nil
            ))
            createdPorts.append(port)
        }

        if withExcursions {
            let excursionService = ExcursionService()
            let ideas: [(title: String, cost: Double, booked: Bool)] = [
                ("Snorkel the reef", 79, true),
                ("Ruins and beach tour", 119, true),
                ("Beach club day", 45, false)
            ]
            for (port, idea) in zip(createdPorts, ideas) {
                try await excursionService.addExcursion(NewExcursion(
                    portId: port.id,
                    title: idea.title,
                    startsAt: port.arrivalAt.addingTimeInterval(2 * 3_600),
                    cost: idea.cost,
                    isBooked: idea.booked,
                    notes: nil
                ))
            }
        }

        let items: [NewPackingItem]
        if packingCount == 0 {
            items = demoPacking.map { NewPackingItem(tripId: trip.id, title: $0.title, category: $0.category) }
        } else {
            let categories = PackingViewModel.categories
            items = (1...packingCount).map { number in
                NewPackingItem(tripId: trip.id, title: "Test item \(number)", category: categories[number % categories.count])
            }
        }
        try await PackingService().addItems(items)
    }

    // 8:00 AM or 5:00 PM and so on, on the PORT's clock
    private static func portTime(hour: Int, on day: Date, in zone: TimeZone) -> Date {
        var parts = Calendar.current.dateComponents([.year, .month, .day], from: day)
        parts.hour = hour
        parts.minute = 0
        var portCalendar = Calendar(identifier: .gregorian)
        portCalendar.timeZone = zone
        return portCalendar.date(from: parts) ?? day
    }
}
#endif
