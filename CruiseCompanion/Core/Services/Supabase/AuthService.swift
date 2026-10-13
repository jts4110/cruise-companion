//
//  AuthService.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import Foundation
import Observation
import Supabase

// Handles sign up, sign in, and sign out. @Observable lets views react when
// currentUser changes. Placeholder for now.
@Observable
class AuthService {
    var currentUser: User?
    var isAuthenticated: Bool { currentUser != nil }

    init() {
        // TODO: Check for an existing session in Week 4
    }

    func signUp(email: String, password: String) async throws {
        // TODO: Implement in Week 4
    }

    func signIn(email: String, password: String) async throws {
        // TODO: Implement in Week 4
    }

    func signOut() async throws {
        // TODO: Implement in Week 4
    }
}
