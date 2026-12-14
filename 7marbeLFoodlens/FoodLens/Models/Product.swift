//
//  Product.swift
//  FoodLens
//

import Foundation
import SwiftData

/// Prodotto scansionato, salvato sul dispositivo.
/// I valori nutrizionali sono sempre per 100 g; quelli "per confezione"
/// si calcolano da `packageGrams`.
@Model
final class Product {
    @Attribute(.unique) var barcode: String
    var name: String
    var imageURLString: String?
    var packageGrams: Double?
    /// Marca (prima della lista restituita da Open Food Facts).
    var brand: String?
    /// Peso/volume della confezione inserito dall'utente quando il database non lo ha.
    var manualPackageAmount: Double?
    /// Porzione inserita dall'utente (g o ml); il database non la fornisce in modo affidabile.
    var manualPortionAmount: Double?

    var kcalPer100g: Double?
    var proteinPer100g: Double?
    var carbsPer100g: Double?
    var fatPer100g: Double?
    var sugarsPer100g: Double?
    var saltPer100g: Double?

    /// Liste salvate come testo separato da "|" (migrazione SwiftData leggera).
    var ingredientsRaw: String?
    var allergensRaw: String?
    var labelsRaw: String?
    var manufacturingPlaces: String?
    var ingredientsOrigin: String?

    /// "g" o "ml": unità della confezione (e dei valori "per 100"). `nil` = non nota, si assume "g".
    var packageUnitRaw: String?
    /// `true` se l'utente l'ha tolto dalla cronologia ma il prodotto è tra i preferiti.
    /// Opzionale per la migrazione leggera di SwiftData (`nil` = visibile).
    var removedFromHistory: Bool?
    /// `true` se l'ha creato l'utente a mano (prodotto non trovato online).
    var userAdded: Bool?

    var isFavorite: Bool
    var lastScanned: Date

    var unit: String { packageUnitRaw ?? "g" }

    /// Peso/volume della confezione: il dato del database, altrimenti quello inserito dall'utente.
    var packageAmount: Double? {
        if let g = packageGrams, g > 0 { return g }
        if let m = manualPackageAmount, m > 0 { return m }
        return nil
    }
    /// `true` se il valore mostrato l'ha inserito l'utente.
    var packageAmountIsManual: Bool { !(packageGrams ?? 0 > 0) && packageAmount != nil }

    /// Porzione inserita dall'utente, se valida.
    var portionAmount: Double? {
        if let p = manualPortionAmount, p > 0 { return p }
        return nil
    }

    /// "Ferrero · 400 g": solo dati reali; `nil` se non c'è nulla da mostrare.
    var subtitleLine: String? {
        let parts = [brand, packageAmount.map { Format.amount($0, unit: unit) }].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
    var inHistory: Bool { removedFromHistory != true }

    /// Toglie il prodotto dalla cronologia. Se è tra i preferiti resta salvato
    /// (solo nascosto dalla cronologia), altrimenti viene eliminato.
    func removeFromHistory(in context: ModelContext) {
        if isFavorite {
            removedFromHistory = true
        } else {
            context.delete(self)
        }
        try? context.save()   // subito, così non si perde se l'app si chiude
    }

    var ingredients: [String] { Self.split(ingredientsRaw) }
    var allergens: [String] { Self.split(allergensRaw) }
    var labels: [String] { Self.split(labelsRaw) }

    private static func split(_ raw: String?) -> [String] {
        raw?.split(separator: "|").map(String.init) ?? []
    }

    init(barcode: String, name: String) {
        self.barcode = barcode
        self.name = name
        self.isFavorite = false
        self.lastScanned = .now
    }

    var imageURL: URL? { imageURLString.flatMap(URL.init(string:)) }

    func apply(_ info: ProductInfo) {
        name = info.name
        imageURLString = info.imageURL
        packageGrams = info.packageGrams
        brand = info.brand
        packageUnitRaw = info.packageUnit
        kcalPer100g = info.kcal
        proteinPer100g = info.protein
        carbsPer100g = info.carbs
        fatPer100g = info.fat
        sugarsPer100g = info.sugars
        saltPer100g = info.salt
        ingredientsRaw = info.ingredients.joined(separator: "|")
        allergensRaw = info.allergens.joined(separator: "|")
        labelsRaw = info.labels.joined(separator: "|")
        manufacturingPlaces = info.manufacturingPlaces
        ingredientsOrigin = info.ingredientsOrigin
    }
}

/// Risultato "pulito" della chiamata a Open Food Facts.
struct ProductInfo {
    var barcode: String
    var name: String
    var imageURL: String?
    var packageGrams: Double?
    var brand: String?
    var packageUnit: String?
    var kcal: Double?
    var protein: Double?
    var carbs: Double?
    var fat: Double?
    var sugars: Double?
    var salt: Double?
    var ingredients: [String] = []
    var allergens: [String] = []
    var labels: [String] = []
    var manufacturingPlaces: String?
    var ingredientsOrigin: String?
}
