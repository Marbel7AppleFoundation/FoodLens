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
                FoodLensMark(size: 146)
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
