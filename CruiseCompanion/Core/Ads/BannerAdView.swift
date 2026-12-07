//
//  BannerAdView.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/4/26.
//

import SwiftUI
import GoogleMobileAds

// A standard 320 by 50 banner
struct BannerAdView: UIViewRepresentable {
    let adUnitID: String

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: AdSizeBanner)
        banner.adUnitID = adUnitID
        banner.rootViewController = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }
            .first
        banner.load(Request())
        return banner
    }

    func updateUIView(_ uiView: BannerView, context: Context) { }
}
