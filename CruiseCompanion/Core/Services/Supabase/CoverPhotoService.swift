//
//  CoverPhotoService.swift
//  CruiseCompanion
//
import Foundation
import Supabase

// The only class that talks to Supabase Storage.
final class CoverPhotoService: CoverPhotoServiceProtocol {
    private let bucket = "trip-covers"

    func upload(jpegData: Data, tripId: UUID) async throws -> String {
        // The first folder must match auth.uid() exactly, and that is lowercase
        let userId = try await supabase.auth.session.user.id.uuidString.lowercased()
        // A new file name every time, so the image cache never shows a stale photo
        let stamp = Int(Date().timeIntervalSince1970)
        let path = "\(userId)/\(tripId.uuidString.lowercased())-\(stamp).jpg"

        try await supabase.storage
            .from(bucket)
            .upload(path, data: jpegData, options: FileOptions(contentType: "image/jpeg"))
        return path
    }

    func publicURL(for path: String) -> URL? {
        try? supabase.storage.from(bucket).getPublicURL(path: path)
    }

    func delete(path: String) async {
        _ = try? await supabase.storage.from(bucket).remove(paths: [path])
    }
}
