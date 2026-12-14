//
//  FoodLensApp.swift
//  FoodLens
//
//  Created by AFP FED 025 on 02/12/2026.
//

import SwiftUI
import SwiftData

@main
struct FoodLensApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.light)   // la palette del design è solo per il tema chiaro
        }
        .modelContainer(for: Product.self)
    }
}
