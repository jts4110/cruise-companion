//
//  AuthViewModel.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/19/26.
//

import Foundation
import Observation

// Holds the form's state and turns raw errors into friendly messages.
// The view only displays this and calls submit().
@MainActor
@Observable
final class AuthViewModel {
    var email = ""
    var password = ""
    var isSignUp = false
    var errorMessage: String?
    var infoMessage: String?
    private(set) var isLoading = false

    private let authService: AuthService

    init(authService: AuthService) {
        self.authService = authService
    }

    var isEmailValid: Bool { email.contains("@") && email.contains(".") }
    var isPasswordValid: Bool { password.count >= 6 }
    var isFormValid: Bool { isEmailValid && isPasswordValid }

    func toggleMode() {
        isSignUp.toggle()
        errorMessage = nil
        infoMessage = nil
    }

    func submit() async {
        guard isFormValid, !isLoading else { return }
        isLoading = true
        errorMessage = nil
        infoMessage = nil
        defer { isLoading = false }

        do {
            let cleanEmail = email.trimmingCharacters(in: .whitespaces)
            if isSignUp {
                try await authService.signUp(email: cleanEmail, password: password)
            } else {
                try await authService.signIn(email: cleanEmail, password: password)
            }
        } catch {
            errorMessage = Self.friendlyMessage(for: error)
        }
    }

    func sendPasswordReset() async {
        guard isEmailValid else {
            errorMessage = "Enter your email address above, then tap Forgot password."
            return
        }
        isLoading = true
        errorMessage = nil
        infoMessage = nil
        defer { isLoading = false }

        do {
            try await authService.sendPasswordReset(email: email.trimmingCharacters(in: .whitespaces))
            infoMessage = "If an account exists for that email, we sent a link to reset your password."
        } catch {
            errorMessage = Self.friendlyMessage(for: error)
        }
    }

    static func friendlyMessage(for error: Error) -> String {
        if let appError = error as? AppAuthError {
            return appError.localizedDescription
        }
        if error is URLError {
            return "Network error. Check your connection and try again."
        }
        let message = error.localizedDescription.lowercased()
        if message.contains("invalid login credentials") {
            return "Invalid email or password."
        } else if message.contains("already registered") || message.contains("already exists") {
            return "An account with this email already exists."
        } else if message.contains("email not confirmed") {
            return "Please confirm your email before signing in."
        } else if message.contains("password") {
            return "That password isn't strong enough. Try a longer one."
        }
        return "Something went wrong. Please try again."
    }
}
