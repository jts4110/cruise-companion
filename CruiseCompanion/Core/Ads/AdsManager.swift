//
//  AdsManager.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/4/26.
//

import Foundation
import Observation
import AppTrackingTransparency
import GoogleMobileAds
import UserMessagingPlatform

enum AdConfig {
    // Google's TEST banner ad unit. Replace it with your real banner ad unit ID from AdMob before release.
    static let bannerUnitID = "ca-app-pub-3940256099942544/2435281174"
}

// Handles consent, Apple's tracking prompt, and starting the ads SDK, in that order
@MainActor
@Observable
final class AdsManager {
    private(set) var canShowAds = false
    private(set) var privacyOptionsRequired = false
    @ObservationIgnored private var hasStarted = false

    func start() async {
        guard !hasStarted else { return }
        hasStarted = true

        // 1. Ask for consent where the law requires it. The form only appears in those regions.
        do {
            try await ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters())
            try await ConsentForm.loadAndPresentIfRequired(from: nil)
        } catch {
            // If this fails, any consent saved earlier is still used below
        }
        privacyOptionsRequired = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
        guard ConsentInformation.shared.canRequestAds else { return }

        // 2. Apple's tracking prompt
        _ = await ATTrackingManager.requestTrackingAuthorization()

        // 3. Start the ads SDK. This finishes when the SDK is ready, so wait for it.
        _ = await MobileAds.shared.start()
        canShowAds = true
    }

    // Lets people in regions that require it change their ad choices later
    func showPrivacyOptions() async {
        try? await ConsentForm.presentPrivacyOptionsForm(from: nil)
    }
}
