//
//  TripCoverViewModel.swift
//  CruiseCompanion
//
import Foundation
import Observation

@MainActor
@Observable
final class TripCoverViewModel {
    private(set) var coverPath: String?
    private(set) var isUploading = false
    var errorMessage: String?

    private let tripId: UUID
    private let tripService: any TripServiceProtocol
    private let coverService: any CoverPhotoServiceProtocol

    // The default services are created here, inside the initializer, which runs on the main actor
    init(
        trip: Trip,
        tripService: (any TripServiceProtocol)? = nil,
        coverService: (any CoverPhotoServiceProtocol)? = nil
    ) {
        self.tripId = trip.id
        self.coverPath = trip.coverPhotoPath
        self.tripService = tripService ?? TripService()
        self.coverService = coverService ?? CoverPhotoService()
    }

    var coverURL: URL? {
        guard let coverPath else { return nil }
        return coverService.publicURL(for: coverPath)
    }

    // The view loads the chosen photo and passes its bytes here. Nil means it could not be read.
    func setPhoto(data: Data?) async {
        isUploading = true
        errorMessage = nil
        defer { isUploading = false }

        guard let data, let jpeg = ImageCompressor.jpegData(from: data) else {
            errorMessage = "That photo couldn't be read. Try a different one."
            return
        }

        do {
            let oldPath = coverPath
            let newPath = try await coverService.upload(jpegData: jpeg, tripId: tripId)
            do {
                try await tripService.updateCoverPhotoPath(tripId: tripId, path: newPath)
            } catch {
                await coverService.delete(path: newPath)   // do not leave an orphaned file behind
                throw error
            }

            coverPath = newPath
            if let oldPath {
                await coverService.delete(path: oldPath)
            }
        } catch {
            errorMessage = UserFacingError.message(for: error)
        }
    }
}
