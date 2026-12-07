//
//  ShareTripViewModel.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import Foundation
import Observation

@MainActor
@Observable
final class ShareTripViewModel {
    private(set) var members: LoadingState<[TripMember]> = .idle
    private(set) var invite: TripInvite?
    private(set) var isCreatingInvite = false
    var canEdit = false         // off means view only
    var errorMessage: String?

    let trip: Trip
    private let service: any SharingServiceProtocol

    // The default service is created here, inside the initializer, which runs on the main actor
    init(trip: Trip, service: (any SharingServiceProtocol)? = nil) {
        self.trip = trip
        self.service = service ?? SharingService()
    }

    var inviteMessage: String? {
        guard let invite else { return nil }
        return "Join my cruise “\(trip.name)” on Cruise Companion. Open the app, tap the person icon, choose Join a Trip, and enter the code \(invite.code). Or open this link on your phone: cruisecompanion://join?code=\(invite.code)"
    }

    func load() async {
        if members.value == nil { members = .loading }
        do {
            members = .loaded(try await service.fetchMembers(tripId: trip.id))
        } catch is CancellationError {
            return
        } catch {
            members = .error(error)
        }
    }

    func createInvite() async {
        isCreatingInvite = true
        errorMessage = nil
        defer { isCreatingInvite = false }
        do {
            invite = try await service.createInvite(tripId: trip.id, role: canEdit ? "editor" : "viewer")
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }

    func remove(_ member: TripMember) async {
        do {
            try await service.removeMember(tripId: trip.id, userId: member.userId)
            members = .loaded((members.value ?? []).filter { $0.userId != member.userId })
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }
}
