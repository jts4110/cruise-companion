//
//  SupabaseClient.swift
//  CruiseCompanion
//

import Foundation
import Supabase

// Shared client the services use. Credentials come from AppConfig.
// emitLocalSessionAsInitialSession opts into the library's newer launch behavior: the saved
// session is emitted right away, and AuthService checks whether it has expired.
let supabase = SupabaseClient(
    supabaseURL: AppConfig.supabaseURL,
    supabaseKey: AppConfig.supabaseAnonKey,
    options: SupabaseClientOptions(
        auth: .init(emitLocalSessionAsInitialSession: true)
    )
)
