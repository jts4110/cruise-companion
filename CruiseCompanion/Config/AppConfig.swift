//
//  AppConfig.swift
//  CruiseCompanion
//

import Foundation

enum AppEnvironment: String {
    case development
    case production
}

// One place that reads the Info.plist values, so no other file touches Bundle
// directly and nothing secret is typed into Swift code.
struct AppConfig {
    static var supabaseURL: URL {
        guard let rawHost = Bundle.main.infoDictionary?["SUPABASE_HOST"] as? String else {
            fatalError("SUPABASE_HOST not configured in Info.plist")
        }
        let host = rawHost.trimmingCharacters(in: .whitespaces)
        guard !host.isEmpty, let url = URL(string: "https://\(host)") else {
            fatalError("SUPABASE_HOST is not a valid host: '\(rawHost)'")
        }
        return url
    }

    static var supabaseAnonKey: String {
        guard let key = Bundle.main.infoDictionary?["SUPABASE_ANON_KEY"] as? String,
              !key.isEmpty else {
            fatalError("SUPABASE_ANON_KEY not configured in Info.plist")
        }
        return key
    }

    // Defaults to development so a missing value never accidentally means production
    static var environment: AppEnvironment {
        guard let envString = Bundle.main.infoDictionary?["APP_ENVIRONMENT"] as? String,
              let env = AppEnvironment(rawValue: envString) else {
            return .development
        }
        return env
    }

    static var isProduction: Bool { environment == .production }
}
