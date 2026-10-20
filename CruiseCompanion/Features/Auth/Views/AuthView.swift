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

    enum Field { case email, password }

    init(authService: AuthService) {
        _viewModel = State(initialValue: AuthViewModel(authService: authService))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                header
                form
                toggleModeButton
            }
            .padding()
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var header: some View {
        VStack(spacing: 8) {
            Image(systemName: "ferry.fill")
                .font(.system(size: 60))
                .foregroundStyle(Color.accentColor)
            Text("Cruise Companion")
                .font(.largeTitle.bold())
            Text("Never miss all aboard")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.top, 40)
    }

    private var form: some View {
        VStack(spacing: 16) {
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
                }
                .textFieldStyle(.roundedBorder)

                if !viewModel.password.isEmpty && !viewModel.isPasswordValid {
                    Text("Password must be at least 6 characters")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }

            if let message = viewModel.errorMessage {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }

            Button {
                Task { await submit() }
            } label: {
                Group {
                    if viewModel.isLoading {
                        ProgressView().tint(.white)
                    } else {
                        Text(viewModel.isSignUp ? "Create Account" : "Sign In")
                            .fontWeight(.semibold)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(viewModel.isFormValid ? Color.accentColor : Color.gray.opacity(0.5))
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            .disabled(!viewModel.isFormValid || viewModel.isLoading)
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
    }

    private func submit() async {
        focusedField = nil
        await viewModel.submit()
    }
}
