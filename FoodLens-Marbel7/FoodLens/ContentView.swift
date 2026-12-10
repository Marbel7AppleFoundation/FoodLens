//
//  ContentView.swift
//  FoodLens
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @State private var showSplash = true

    var body: some View {
        ZStack {
            MainTabView()
            if showSplash {
                SplashView()
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(1.8))
            withAnimation(.easeOut(duration: 0.4)) { showSplash = false }
        }
    }
}

struct MainTabView: View {
    var body: some View {
        TabView {
            Tab(tr("Home"), systemImage: "house.fill") {
                HomeView()
            }
            Tab(tr("Compare"), systemImage: "arrow.left.arrow.right") {
                CompareView()
            }
            Tab(tr("Favorites"), systemImage: "star.fill") {
                FavoritesView()
            }
        }
        .tint(Color.flDark)
    }
}

#Preview {
    ContentView()
        .modelContainer(for: Product.self, inMemory: true)
}
