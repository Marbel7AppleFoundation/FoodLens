//
//  PreviewData.swift
//  FoodLens
//
//  Dati di prova SOLO per le anteprime di Xcode: vivono in un database in
//  memoria e non toccano mai i dati salvati dall'utente. Non finiscono nell'app.
//

#if DEBUG
import SwiftUI
import SwiftData

@MainActor
enum PreviewData {
    /// Database in memoria con due prodotti di esempio.
    static var container: ModelContainer = {
        let container = try! ModelContainer(
            for: Product.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let spread = Product(barcode: "0000000000001", name: "Sample spread")
        spread.brand = "Sample brand"
        spread.packageGrams = 400
        spread.kcalPer100g = 539
        spread.proteinPer100g = 6.3
        spread.carbsPer100g = 58
        spread.fatPer100g = 31
        spread.sugarsPer100g = 56
        spread.saltPer100g = 0.11
        spread.isFavorite = true

        let drink = Product(barcode: "0000000000002", name: "Sample drink")
        drink.packageGrams = 330
        drink.packageUnitRaw = "ml"
        drink.kcalPer100g = 44
        drink.proteinPer100g = 0
        drink.carbsPer100g = 11
        drink.fatPer100g = 0
        drink.sugarsPer100g = 11
        drink.saltPer100g = 0

        container.mainContext.insert(spread)
        container.mainContext.insert(drink)
        return container
    }()

    static var first: Product {
        let all = (try? container.mainContext.fetch(FetchDescriptor<Product>(sortBy: [SortDescriptor(\.barcode)]))) ?? []
        return all[0]
    }
}

#Preview("Home") {
    HomeView().modelContainer(PreviewData.container)
}

#Preview("Compare") {
    CompareView().modelContainer(PreviewData.container)
}

#Preview("Favorites") {
    FavoritesView().modelContainer(PreviewData.container)
}

#Preview("Product details") {
    NavigationStack { ProductDetailView(product: PreviewData.first) }
        .modelContainer(PreviewData.container)
}
#endif
