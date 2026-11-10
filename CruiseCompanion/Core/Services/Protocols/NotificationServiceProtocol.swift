//
//  NotificationServiceProtocol.swift
//  CruiseCompanion
//

import Foundation

// One owner for every all-aboard alert, so alerts cannot drift out of sync with ports
protocol NotificationServiceProtocol {
    func requestAuthorizationIfNeeded() async -> Bool
    func isAuthorized() async -> Bool
    func isDenied() async -> Bool            // true only if the user said no, never prompts
    func schedule(for port: Port) async      // replaces any existing alert for this port
    func replaceAll(with ports: [Port]) async
    func cancel(portId: UUID) async
    func cancelAll(forTrip tripId: UUID) async
    func cancelEverything() async
}
