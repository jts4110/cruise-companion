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
        if let loadError = error as? PortsLoadError {
            return loadError.localizedDescription
        }
        if error is URLError {
            return "Network error. Check your connection and try again."
        }
        if String(describing: error).contains("invite code") {
            return "That invite code is invalid or has expired."
        }
        return "Something went wrong. Please try again."
    }

    // Technical details, shown only in Debug builds so problems are easy to report while developing
    static func details(for error: Error) -> String? {
        #if DEBUG
        return String(describing: error)
        #else
        return nil
        #endif
    }
}
