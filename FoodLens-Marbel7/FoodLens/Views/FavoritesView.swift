//
//  FavoritesView.swift
//  FoodLens
//

import SwiftUI
import SwiftData

/// Prodotti contrassegnati con la stella.
struct FavoritesView: View {
    @Query(filter: #Predicate<Product> { $0.isFavorite },
           sort: \Product.name) private var favorites: [Product]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(tr("Favorites"))
                        .font(.largeTitle.weight(.bold))
                        .foregroundStyle(Color.flDark)

                    if favorites.isEmpty {
                        EmptyState(icon: "star",
                                   title: "No favorites yet",
                                   message: "Tap the star on a product page to save it here.")
                    } else {
                        ForEach(favorites) { product in
                            NavigationLink(value: product) { ProductRow(product: product) }
                                .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .contentMargins(.bottom, 80, for: .scrollContent)
            .background(Color.flBackground)
            .navigationDestination(for: Product.self) { ProductDetailView(product: $0) }
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}
