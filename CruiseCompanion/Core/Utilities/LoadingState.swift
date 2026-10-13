//
//  LoadingState.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 10/13/26.
//

import Foundation

// LoadingState wraps every state that async data can be in.
enum LoadingState<T> {
    case idle           // nothing started yet
    case loading        // request is running
    case loaded(T)      // it worked, the data lives inside the case
    case error(Error)   // it failed, the error lives inside the case

    // True only while a request is running
    var isLoading: Bool {
        if case .loading = self { return true }
        return false
    }

    // The data if we have it, otherwise nil. Safer than force unwrapping because
    // it can't crash when the state is .loading or .error
    var value: T? {
        if case .loaded(let value) = self { return value }
        return nil
    }

    // The error if the load failed, otherwise nil
    var error: Error? {
        if case .error(let error) = self { return error }
        return nil
    }
}
