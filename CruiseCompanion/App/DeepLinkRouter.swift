//
//  DeepLinkRouter.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/1/26.
//

import Foundation
import Observation

// Remembers an invite link until the trips screen is ready to show it
@MainActor
@Observable
final class DeepLinkRouter {
    var pendingInviteCode: String?

    // Handles links like cruisecompanion://join?code=ABCD1234
    func handle(_ url: URL) {
        guard url.scheme == "cruisecompanion", url.host == "join" else { return }
        let code = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first { $0.name == "code" }?
            .value
        if let code, !code.isEmpty {
            pendingInviteCode = code.uppercased()
        }
    }
}
