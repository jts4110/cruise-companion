//
//  WidgetStyle.swift
//  CruiseCompanion
//
//  Created by Jonathan Smith on 12/7/26.
//

import SwiftUI
import UIKit

// The widget's look. It lives in the widget target, which can't see the app's Theme file.
enum WidgetPalette {
    static let deepSea = Color(red: 11 / 255, green: 60 / 255, blue: 93 / 255)
    static let shallows = Color(red: 11 / 255, green: 122 / 255, blue: 158 / 255)
    // A warm orange that reads clearly on the dark ocean colors
    static let sunset = Color(red: 1.0, green: 0.62, blue: 0.35)

    static var oceanGradient: LinearGradient {
        LinearGradient(colors: [deepSea, shallows], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

struct WidgetWaveShape: Shape {
    var amplitude: CGFloat = 8
    var phase: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.height))
        for x in stride(from: CGFloat(0), through: rect.width, by: 4) {
            let progress = x / rect.width
            let y = amplitude * sin(progress * .pi * 3 + phase) + rect.height * 0.5
            path.addLine(to: CGPoint(x: x, y: y))
        }
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.closeSubpath()
        return path
    }
}

// The cover photo with a dark fade for readable text, or the ocean gradient with waves
struct WidgetBackdrop: View {
    let snapshot: WidgetSnapshot?

    private var coverImage: UIImage? {
        guard snapshot?.coverKey != nil, let url = WidgetSnapshot.coverFileURL else { return nil }
        return UIImage(contentsOfFile: url.path)
    }

    var body: some View {
        ZStack {
            WidgetPalette.oceanGradient

            if let image = coverImage {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                LinearGradient(
                    colors: [.black.opacity(0.25), .black.opacity(0.75)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            } else {
                VStack {
                    Spacer()
                    WidgetWaveShape(amplitude: 8, phase: 0)
                        .fill(.white.opacity(0.08))
                        .frame(height: 70)
                }
                Image(systemName: "ferry.fill")
                    .font(.system(size: 80))
                    .foregroundStyle(.white.opacity(0.10))
                    .offset(x: 50, y: -30)
            }
        }
    }
}
