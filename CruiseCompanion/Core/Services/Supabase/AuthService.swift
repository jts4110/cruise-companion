//
//  AuthService.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import Foundation
import Observation
import Supabase

enum AppAuthError: LocalizedError {
    case emailConfirmationRequired

    var errorDescription: String? {
        switch self {
        case .emailConfirmationRequired:
            return "Check your email to confirm your account, then sign in."
        }
    }
}

// Talks to Supabase Auth and is the single source of truth for "who is signed in".
@MainActor
@Observable
class AuthService {
    private(set) var currentUser: User?
    private(set) var isRestoringSession = true
    var isAuthenticated: Bool { currentUser != nil }
    var currentUserEmail: String? { currentUser?.email }

    private let notificationService: any NotificationServiceProtocol = LocalNotificationService()

    init() {
        listenForAuthChanges()
        Task { await restoreSession() }
    }

    // Asks Supabase directly for the saved session at launch. This refreshes an expired
    // session, and it is the only place that ends the "restoring" spinner.
    private func restoreSession() async {
        do {
            let session = try await supabase.auth.session
            currentUser = session.user
        } catch {
            currentUser = nil   // no saved session is normal on first launch
        }
        isRestoringSession = false
    }

    private func listenForAuthChanges() {
        Task { [weak self] in
            for await (event, session) in supabase.auth.authStateChanges {
                guard let self else { return }
                switch event {
                case .initialSession:
                    // The saved session is emitted as is, even if it has expired. restoreSession()
                    // refreshes it, so only trust this event when the session is still valid.
                    if let session, !session.isExpired {
                        self.currentUser = session.user
                    }
                case .signedIn, .tokenRefreshed, .userUpdated:
                    self.currentUser = session?.user
                case .signedOut:
                    self.currentUser = nil
                default:
                    break
                }
            }
        }
    }

    func signUp(email: String, password: String) async throws {
        let response = try await supabase.auth.signUp(email: email, password: password)
        // No session means the project still requires email confirmation
        if response.session == nil {
            throw AppAuthError.emailConfirmationRequired
        }
    }

    func signIn(email: String, password: String) async throws {
        try await supabase.auth.signIn(email: email, password: password)
    }

    func signOut() async throws {
        try await supabase.auth.signOut()
        // The next person to sign in on this phone must not get this user's alerts
        await notificationService.cancelEverything()
    }
}
