//
//  CoverPhotoServiceProtocol.swift
//  CruiseCompanion
//


import Foundation

protocol CoverPhotoServiceProtocol {
    // Uploads the image and returns its storage path
    func upload(jpegData: Data, tripId: UUID) async throws -> String
    func publicURL(for path: String) -> URL?
    // Best effort: a failed delete only leaves an unused file behind
    func delete(path: String) async
}
