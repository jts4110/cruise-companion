//
//  SupabaseClient.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.

import Foundation
import Supabase

// Shared client the services use. Credentials come from AppConfig.
let supabase = SupabaseClient(
    supabaseURL: AppConfig.supabaseURL,
    supabaseKey: AppConfig.supabaseAnonKey
)
