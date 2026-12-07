//
//  AuthService.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import Foundation
import Observation
import Supabase
import WidgetKit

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
    var isResettingPassword = false        // true while the "choose a new password" screen is showing
    var recoveryError: String?
    var isAuthenticated: Bool { currentUser != nil }
    var currentUserEmail: String? { currentUser?.email }
    var currentUserId: UUID? { currentUser?.id }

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
            // Offline with an expired session: stay signed in, so saved data is still available
            currentUser = (error is URLError) ? supabase.auth.currentUser : nil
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
        await clearLocalData()
    }

    // MARK: - Password reset

    func sendPasswordReset(email: String) async throws {
        try await supabase.auth.resetPasswordForEmail(
            email,
            redirectTo: URL(string: "cruisecompanion://reset-password")
        )
    }

    // Called when the user taps the link in the reset email
    func handleRecoveryLink(_ url: URL) async {
        do {
            _ = try await supabase.auth.session(from: url)
            isResettingPassword = true
        } catch {
            recoveryError = "That reset link is invalid or has expired. Request a new one."
        }
    }

    func updatePassword(_ newPassword: String) async throws {
        try await supabase.auth.update(user: UserAttributes(password: newPassword))
        isResettingPassword = false
    }

    // MARK: - Account deletion (an App Store requirement)

    // The server function deletes the user's data, photos, and login
    func deleteAccount() async throws {
        try await supabase.functions.invoke("delete-account")
        // The login no longer exists, so only this phone needs clearing
        try? await supabase.auth.signOut(scope: .local)
        currentUser = nil
        await clearLocalData()
    }

    // Removes everything stored on this phone for the current user
    private func clearLocalData() async {
        await notificationService.cancelEverything()
        await CacheStore.shared.clear()
        await LiveActivityManager.endAll()
        WidgetSnapshot.save(nil)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
