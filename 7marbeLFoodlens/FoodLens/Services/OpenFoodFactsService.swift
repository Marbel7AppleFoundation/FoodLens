//
//  OpenFoodFactsService.swift
//  FoodLens
//

import Foundation
import SwiftData

enum LookupError: LocalizedError {
    case notFound
    case network
    case invalidBarcode
    case mismatchedBarcode

    var errorDescription: String? {
        switch self {
        case .notFound: tr("Product not found in the Open Food Facts database.")
        case .network: tr("Couldn't reach Open Food Facts. Check your connection.")
        case .invalidBarcode: tr("Invalid barcode. Check the digits and scan again.")
        case .mismatchedBarcode: tr("The database returned a different barcode. Scan again or enter the correct product manually.")
        }
    }
}

enum OpenFoodFactsService {
    static func fetch(barcode: String) async throws -> ProductInfo {
        guard let digits = Barcode.validated(barcode) else { throw LookupError.invalidBarcode }
        let fields = "code,product_name,product_name_en,image_front_url,image_url,product_quantity,quantity,brands,nutriments,"
            + "ingredients_text,ingredients_text_en,allergens_tags,labels_tags,manufacturing_places,origins"
        guard let url = URL(string: "https://world.openfoodfacts.org/api/v2/product/\(digits).json?lc=en&fields=\(fields)") else {
            throw LookupError.notFound
        }

        var request = URLRequest(url: url)
        // Open Food Facts chiede uno User-Agent identificativo dell'app.
        request.setValue("FoodLens-iOS/1.0", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15
        request.cachePolicy = .reloadIgnoringLocalCacheData

        let data: Data
        do {
            let (d, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw LookupError.network }
            if http.statusCode == 404 { throw LookupError.notFound }
            guard (200...299).contains(http.statusCode) else { throw LookupError.network }
            data = d
        } catch let error as LookupError {
            throw error
        } catch {
            throw LookupError.network
        }

        guard let decoded = try? JSONDecoder().decode(Response.self, from: data) else { throw LookupError.network }
        guard decoded.status == 1, let p = decoded.product else { throw LookupError.notFound }
        guard let returned = p.code ?? decoded.code, Barcode.matches(digits, returned) else {
            throw LookupError.mismatchedBarcode
        }

        let name = clean(p.product_name_en) ?? clean(p.product_name)
        let n = p.nutriments
        return ProductInfo(
            barcode: digits,
            name: name ?? tr("Product %@", digits),
            imageURL: p.image_front_url ?? p.image_url,
            packageGrams: p.product_quantity?.value,
            brand: firstBrand(p.brands),
            packageUnit: unit(fromQuantity: p.quantity),
            kcal: n?.kcal?.value,
            protein: n?.proteins?.value,
            carbs: n?.carbohydrates?.value,
            fat: n?.fat?.value,
            sugars: n?.sugars?.value,
            salt: n?.salt?.value,
            ingredients: splitIngredients(clean(p.ingredients_text_en) ?? p.ingredients_text),
            allergens: (p.allergens_tags ?? []).map(prettyTag),
            labels: (p.labels_tags ?? []).map(prettyTag),
            manufacturingPlaces: clean(p.manufacturing_places),
            ingredientsOrigin: clean(p.origins)
        )
    }

    // MARK: - Parsing

    private static func clean(_ s: String?) -> String? {
        guard let t = s?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return nil }
        return t
    }

    /// "Ferrero,Nutella" → "Ferrero"
    private static func firstBrand(_ text: String?) -> String? {
        text?.split(separator: ",").first
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .flatMap { $0.isEmpty ? nil : $0 }
    }

    /// Dal testo "330 ml", "1,5 L", "33 cl" → "ml"; "400 g" → "g"; testo assente → nil.
    private static func unit(fromQuantity text: String?) -> String? {
        guard let q = text?.lowercased(), !q.isEmpty else { return nil }
        if q.contains("ml") || q.contains("cl") || q.contains("dl") { return "ml" }
        if q.range(of: #"\d\s*(l|lt|litre|liter|litri|litro)\b"#, options: .regularExpression) != nil { return "ml" }
        return "g"
    }

    /// "en:gluten-free" → "Gluten free"
    private static func prettyTag(_ tag: String) -> String {
        let name = tag.split(separator: ":").last.map(String.init) ?? tag
        let spaced = name.replacingOccurrences(of: "-", with: " ")
        return spaced.prefix(1).uppercased() + spaced.dropFirst()
    }

    /// Divide "latte, fermenti (a, b), sale" sulle virgole fuori dalle parentesi.
    private static func splitIngredients(_ text: String?) -> [String] {
        guard let text else { return [] }
        var parts: [String] = []
        var current = ""
        var depth = 0
        for ch in text.replacingOccurrences(of: "_", with: "") {
            switch ch {
            case "(", "[": depth += 1; current.append(ch)
            case ")", "]": depth = max(0, depth - 1); current.append(ch)
            case "," where depth == 0:
                parts.append(current); current = ""
            default: current.append(ch)
            }
        }
        parts.append(current)
        return parts
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: " .;")) }
            .filter { !$0.isEmpty }
            .map { $0.prefix(1).uppercased() + $0.dropFirst() }
    }

    /// Cerca (o crea) il prodotto in locale, lo aggiorna con i dati online
    /// e ne aggiorna la data di ultima scansione.
    @MainActor
    static func lookupAndStore(barcode: String, in context: ModelContext) async throws -> Product {
        guard let code = Barcode.validated(barcode) else { throw LookupError.invalidBarcode }
        let all = try context.fetch(FetchDescriptor<Product>())
        let existing = all.first { $0.barcode == code } ?? all.first { Barcode.matches($0.barcode, code) }

        // Explicit label corrections take priority over an incorrect online record.
        if let existing, existing.userAdded == true {
            existing.removedFromHistory = nil
            existing.lastScanned = .now
            try context.save()
            return existing
        }

        let info: ProductInfo
        do {
            info = try await fetch(barcode: code)
        } catch let error as LookupError {
            // Senza connessione (o se non è online) un prodotto già salvato si apre con i dati locali.
            guard let existing, error == .network || existing.userAdded == true else { throw error }
            existing.removedFromHistory = nil
            existing.lastScanned = .now
            try context.save()
            return existing
        }

        let product = existing ?? Product(barcode: code, name: info.name)
        product.apply(info)
        product.userAdded = nil   // ora ci sono dati online
        product.removedFromHistory = nil
        product.lastScanned = .now
        if existing == nil { context.insert(product) }
        pruneHistory(in: context)
        try context.save()
        return product
    }

    /// Tiene al massimo `historyLimit` prodotti in cronologia (i più recenti).
    static let historyLimit = 80

    @MainActor
    private static func pruneHistory(in context: ModelContext) {
        let descriptor = FetchDescriptor<Product>(sortBy: [SortDescriptor(\.lastScanned, order: .reverse)])
        guard let all = try? context.fetch(descriptor) else { return }
        let visible = all.filter(\.inHistory)
        for old in visible.dropFirst(historyLimit) { old.removeFromHistory(in: context) }
    }

    // MARK: - DTO

    private struct Response: Decodable {
        let status: Int?
        let code: String?
        let product: Item?
    }

    private struct Item: Decodable {
        let code: String?
        let product_name: String?
        let product_name_en: String?
        let image_front_url: String?
        let image_url: String?
        let product_quantity: FlexibleDouble?
        let quantity: String?
        let brands: String?
        let nutriments: Nutriments?
        let ingredients_text: String?
        let ingredients_text_en: String?
        let allergens_tags: [String]?
        let labels_tags: [String]?
        let manufacturing_places: String?
        let origins: String?
    }

    private struct Nutriments: Decodable {
        let kcal: FlexibleDouble?
        let proteins: FlexibleDouble?
        let carbohydrates: FlexibleDouble?
        let fat: FlexibleDouble?
        let sugars: FlexibleDouble?
        let salt: FlexibleDouble?

        enum CodingKeys: String, CodingKey {
            case kcal = "energy-kcal_100g"
            case proteins = "proteins_100g"
            case carbohydrates = "carbohydrates_100g"
            case fat = "fat_100g"
            case sugars = "sugars_100g"
            case salt = "salt_100g"
        }
    }

    /// L'API restituisce a volte numeri, a volte stringhe.
    private struct FlexibleDouble: Decodable {
        let value: Double?

        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            let parsed: Double?
            if let d = try? c.decode(Double.self) {
                parsed = d
            } else if let s = try? c.decode(String.self) {
                parsed = Double(s.replacingOccurrences(of: ",", with: "."))
            } else {
                parsed = nil
            }
            value = parsed.flatMap { $0.isFinite && $0 >= 0 && $0 < 1_000_000 ? $0 : nil }
        }
    }
}
