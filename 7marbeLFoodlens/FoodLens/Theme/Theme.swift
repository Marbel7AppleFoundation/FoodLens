//
//  Theme.swift
//  FoodLens
//

import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    static let flDark = Color(hex: 0x235442)        // verde scuro (card, titoli)
    static let flLight = Color(hex: 0x9CC83F)       // verde chiaro ("Lens")
    static let flBackground = Color(hex: 0xF8F8F4)
    static let flProtein = Color(hex: 0xE3EDE3)
    static let flCarbs = Color(hex: 0xEAF1DA)
    static let flFat = Color(hex: 0xF7EBDC)
    static let flMuted = Color(hex: 0x56655D)       // testo secondario leggibile (contrasto ~6:1 su bianco)
}

/// Logotipo "FoodLens": "Food" verde scuro + "Lens" verde chiaro.
struct LogoText: View {
    var size: CGFloat

    var body: some View {
        Text("\(Text("Food").foregroundStyle(Color.flDark))\(Text("Lens").foregroundStyle(Color.flLight))")
            .font(.system(size: size, weight: .bold, design: .rounded))
    }
}

enum Format {
    /// Alias di `gramsSpaced`: tutti i grammi hanno lo stesso formato ("15 g", "5.4 g").
    static func grams(_ value: Double?) -> String { gramsSpaced(value) }

    /// "5.4 g", "0.15 g" (fino a 2 decimali, senza zeri finali)
    static func gramsSpaced(_ value: Double?) -> String {
        guard let value else { return "—" }
        var s = String(format: value >= 10 ? "%.0f" : "%.2f", value)
        if s.contains(".") {
            while s.hasSuffix("0") { s.removeLast() }
            if s.hasSuffix(".") { s.removeLast() }
        }
        return s + " g"
    }

    /// "400 g", "330 ml"
    static func amount(_ value: Double?, unit: String) -> String {
        guard let value else { return "—" }
        return trimmed(value) + " " + unit
    }

    static func kcal(_ value: Double?) -> String {
        guard let value else { return "—" }
        return "\(Int(value.rounded())) kcal"
    }

    private static func trimmed(_ value: Double) -> String {
        if value >= 10 { return String(Int(value.rounded())) }
        let s = String(format: "%.1f", value)
        return s.hasSuffix(".0") ? String(s.dropLast(2)) : s
    }
}

/// The same scanned-leaf mark used in the app icon, Home and launch screen.
struct FoodLensMark: View {
    var size: CGFloat
    var body: some View {
        Image("FoodLensMark")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
