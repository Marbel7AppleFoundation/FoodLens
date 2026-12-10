//
//  ProductInfoSections.swift
//  FoodLens
//

import SwiftUI

/// Sezioni informative sotto "Sugars & Salt". Mostra SOLO ciò che
/// Open Food Facts restituisce per il prodotto: le sezioni senza dati
/// non vengono visualizzate.
struct ProductInfoSections: View {
    let product: Product

    private let maxIngredientCards = 8

    private var hasOrigin: Bool {
        product.manufacturingPlaces != nil || product.ingredientsOrigin != nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !product.ingredients.isEmpty { ingredients }
            if !product.allergens.isEmpty { allergens }
            if hasOrigin { origin }
            if !product.labels.isEmpty { certifications }
        }
    }

    // MARK: Ingredients & allergens

    private var ingredients: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading(tr("Ingredients"))
            ForEach(Array(product.ingredients.prefix(maxIngredientCards).enumerated()), id: \.offset) { _, name in
                nameCard(icon: "leaf", title: display(name))
            }
            let rest = product.ingredients.count - maxIngredientCards
            if rest > 0 {
                Text(tr("and %d more: %@", rest, product.ingredients.dropFirst(maxIngredientCards).map(display).joined(separator: ", ")))
                    .font(.footnote)
                    .foregroundStyle(Color.flMuted)
            }
        }
    }

    /// Solo in visualizzazione: "PASTA" → "Pasta". I dati salvati non cambiano.
    private func display(_ name: String) -> String {
        guard name == name.uppercased() else { return name }
        let lower = name.lowercased()
        return lower.prefix(1).uppercased() + lower.dropFirst()
    }

    private var allergens: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color(hex: 0xB7791F))
            VStack(alignment: .leading, spacing: 4) {
                Text(tr("Allergen information"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color(hex: 0x8A5A12))
                Text(tr("Contains %@.", product.allergens.map { $0.lowercased() }.joined(separator: ", ")))
                    .font(.callout)
                    .foregroundStyle(Color(hex: 0x8A5A12))
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.flFat.opacity(0.8), in: RoundedRectangle(cornerRadius: 14))
    }

    // MARK: Origin

    private var origin: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading(tr("Origin & Production"))

            VStack(spacing: 0) {
                if let places = product.manufacturingPlaces {
                    originRow(icon: "globe", label: tr("Country of production"), value: places)
                }
                if product.manufacturingPlaces != nil, product.ingredientsOrigin != nil {
                    Divider().padding(.vertical, 10)
                }
                if let origins = product.ingredientsOrigin {
                    originRow(icon: "shippingbox", label: tr("Ingredients origin"), value: origins)
                }
            }
            .padding(14)
            .background(cardBackground)
        }
    }

    private func originRow(icon: String, label: String, value: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Color.flDark)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.caption).foregroundStyle(Color.flMuted)
                Text(value)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.flDark)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: Certifications

    private var certifications: some View {
        VStack(alignment: .leading, spacing: 10) {
            heading(tr("Certifications"))
            VStack(alignment: .leading, spacing: 6) {
                Label(tr("Product certifications"), systemImage: "magnifyingglass")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.flDark)
                Text(product.labels.joined(separator: ", "))
                    .font(.footnote)
                    .foregroundStyle(Color.flMuted)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground)
        }
    }

    // MARK: Building blocks

    private func heading(_ title: String) -> some View {
        Text(title)
            .font(.title3.weight(.semibold))
            .foregroundStyle(Color.flDark)
            .padding(.top, 8)
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 14)
            .fill(.white)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.flDark.opacity(0.15)))
    }

    private func nameCard(icon: String, title: String) -> some View {
        Label(title, systemImage: icon)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.flDark)
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(cardBackground)
    }
}
