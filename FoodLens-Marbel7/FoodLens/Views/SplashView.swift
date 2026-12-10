//
//  SplashView.swift
//  FoodLens
//

import SwiftUI

struct SplashView: View {
    var body: some View {
        ZStack {
            Color.flBackground.ignoresSafeArea()
            VStack(spacing: 8) {
                Image(systemName: "leaf.fill")
                    .font(.system(size: 96))
                    .foregroundStyle(
                        LinearGradient(colors: [Color.flLight, Color.flDark],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                    .rotationEffect(.degrees(-10))
                    .padding(.bottom, 16)
                LogoText(size: 56)
                Text(tr("Scan. Understand. Choose."))
                    .font(.system(size: 18))
                    .foregroundStyle(Color.flMuted)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview { SplashView() }
