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
        guard let urlString = Bundle.main.infoDictionary?["SUPABASE_URL"] as? String,
              let url = URL(string: urlString) else {
            // Missing config means the app can't work, so crash early with a clear message
            fatalError("SUPABASE_URL not configured in Info.plist")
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
