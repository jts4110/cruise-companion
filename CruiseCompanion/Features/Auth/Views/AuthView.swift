//
//  AuthView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/19/26.
//

import SwiftUI

struct AuthView: View {
    @State private var viewModel: AuthViewModel
    @State private var showPassword = false
    @FocusState private var focusedField: Field?
    @ScaledMetric(relativeTo: .largeTitle) private var logoSize: CGFloat = 54

    enum Field { case email, password }

    init(authService: AuthService) {
        _viewModel = State(initialValue: AuthViewModel(authService: authService))
    }

    var body: some View {
        ZStack {
            OceanBackdrop()
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 28) {
                    header
                    formCard
                    toggleModeButton
                }
                .padding(Theme.Spacing.medium)
                .frame(maxWidth: 480)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private var header: some View {
        VStack(spacing: Theme.Spacing.small) {
            ZStack {
                Circle()
                    .fill(.white.opacity(0.18))
                    .frame(width: 104, height: 104)
                Image(systemName: "ferry.fill")
                    .font(.system(size: logoSize))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)

            Text("Cruise Companion")
                .font(.largeTitle.bold())
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text("Never miss all aboard")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.9))
        }
        .padding(.top, 36)
    }

    private var formCard: some View {
        VStack(spacing: Theme.Spacing.medium) {
            emailField
            passwordField

            if !viewModel.isSignUp {
                Button("Forgot password?") {
                    focusedField = nil
                    Task { await viewModel.sendPasswordReset() }
                }
                .font(.footnote)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .disabled(viewModel.isLoading)
            }

            if let message = viewModel.infoMessage {
                Label(message, systemImage: "envelope")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let message = viewModel.errorMessage {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Button {
                Task { await submit() }
            } label: {
                if viewModel.isLoading {
                    ProgressView().tint(.white)
                } else {
                    Text(viewModel.isSignUp ? "Create Account" : "Sign In")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!viewModel.isFormValid || viewModel.isLoading)

            if viewModel.isSignUp {
                Text("By creating an account you agree to the [Terms of Use](\(AppLinks.termsOfUse.absoluteString)) and [Privacy Policy](\(AppLinks.privacyPolicy.absoluteString)).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(20)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .shadow(color: .black.opacity(0.25), radius: 20, x: 0, y: 10)
        .animation(.default, value: viewModel.errorMessage)
        .animation(.default, value: viewModel.infoMessage)
    }

    private var emailField: some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField("Email", text: $viewModel.email)
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.never)
                .keyboardType(.emailAddress)
                .textContentType(.emailAddress)
                .autocorrectionDisabled()
                .focused($focusedField, equals: .email)
                .submitLabel(.next)
                .onSubmit { focusedField = .password }

            if !viewModel.email.isEmpty && !viewModel.isEmailValid {
                Text("Please enter a valid email")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }

    private var passwordField: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Group {
                    if showPassword {
                        TextField("Password", text: $viewModel.password)
                    } else {
                        SecureField("Password", text: $viewModel.password)
                    }
                }
                .textContentType(viewModel.isSignUp ? .newPassword : .password)
                .focused($focusedField, equals: .password)
                .submitLabel(.go)
                .onSubmit { Task { await submit() } }

                Button {
                    showPassword.toggle()
                } label: {
                    Image(systemName: showPassword ? "eye.slash" : "eye")
                        .foregroundStyle(.secondary)
                }
                .accessibilityLabel(showPassword ? "Hide password" : "Show password")
            }
            .textFieldStyle(.roundedBorder)

            if !viewModel.password.isEmpty && !viewModel.isPasswordValid {
                Text("Password must be at least 6 characters")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
    }

    private var toggleModeButton: some View {
        Button {
            withAnimation { viewModel.toggleMode() }
        } label: {
            if viewModel.isSignUp {
                Text("Already have an account? **Sign In**")
            } else {
                Text("Don't have an account? **Sign Up**")
            }
        }
        .font(.subheadline)
        .foregroundStyle(.white)
    }

    private func submit() async {
        focusedField = nil
        await viewModel.submit()
    }
}
