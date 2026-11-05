//
//  UserFacingError.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/23/26.
//

import Foundation

// One place that turns raw errors into messages a person can read
enum UserFacingError {
    static func message(for error: Error) -> String {
        #if DEBUG
        print("Error: \(error)")
        #endif
        if error is URLError {
            return "Network error. Check your connection and try again."
        }
        return "Something went wrong. Please try again."
    }
}
