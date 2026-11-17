//
//  ItineraryFormatter.swift
//  CruiseCompanion
//
import Foundation

// Builds the plain-text itinerary that the share button sends
enum ItineraryFormatter {
    static func text(for trip: Trip, ports: [Port]) -> String {
        var lines: [String] = [trip.name]

        var details = "\(trip.startDate.formatted(date: .abbreviated, time: .omitted)) – \(trip.endDate.formatted(date: .abbreviated, time: .omitted))"
        if let ship = trip.shipName, !ship.isEmpty {
            details += " · \(ship)"
        }
        lines.append(details)
        lines.append("")

        if ports.isEmpty {
            lines.append("No ports added yet.")
        } else {
            for port in ports.sorted(by: { $0.arrivalAt < $1.arrivalAt }) {
                let place = [port.name, port.country].compactMap { $0 }.joined(separator: ", ")
                lines.append("• \(place)")
                lines.append("   Arrives: \(port.arrivalAt.portTimeString(in: port.portTimeZone))")
                lines.append("   All aboard: \(port.allAboardAt.portTimeString(in: port.portTimeZone))")
            }
        }
        return lines.joined(separator: "\n")
    }
}
