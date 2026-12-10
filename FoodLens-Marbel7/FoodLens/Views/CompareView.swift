//
//  CompareView.swift
//  FoodLens
//

import SwiftUI
import SwiftData

/// Confronta due prodotti della cronologia, valori affiancati per 100 g.
struct CompareView: View {
    @Query(sort: \Product.lastScanned, order: .reverse) private var allProducts: [Product]

    private enum Slot: Identifiable {
        case left, right
        var id: Self { self }
    }

    @State private var selectedLeft: Product?
    @State private var selectedRight: Product?
    @State private var picking: Slot?

    /// Prodotti della cronologia (quelli tolti dalla cronologia non si propongono).
    private var products: [Product] { allProducts.filter(\.inHistory) }

    // Un prodotto eliminato dalla cronologia non deve più comparire nelle card.
    private var left: Product? { selectedLeft.flatMap { allProducts.contains($0) ? $0 : nil } }
    private var right: Product? { selectedRight.flatMap { allProducts.contains($0) ? $0 : nil } }

    /// Quale valore è "migliore" in una riga; `nil` = nessun giudizio (es. carboidrati).
    private enum Better { case lower, higher }

    private struct Row {
        let label: String
        let icon: String
        let better: Better?
        let raw: (Product) -> Double?
        let text: (Product) -> String
    }

    private var rows: [Row] {
        [
            Row(label: "Energy", icon: "flame.fill", better: .lower,
                raw: { $0.kcalPer100g }, text: { Format.kcal($0.kcalPer100g) }),
            Row(label: "Protein", icon: "bolt.fill", better: .higher,
                raw: { $0.proteinPer100g }, text: { Format.grams($0.proteinPer100g) }),
            Row(label: "Carbs", icon: "fork.knife", better: nil,
                raw: { $0.carbsPer100g }, text: { Format.grams($0.carbsPer100g) }),
            Row(label: "Fat", icon: "drop.fill", better: .lower,
                raw: { $0.fatPer100g }, text: { Format.grams($0.fatPer100g) }),
            Row(label: "Sugars", icon: "cube.fill", better: .lower,
                raw: { $0.sugarsPer100g }, text: { Format.gramsSpaced($0.sugarsPer100g) }),
            Row(label: "Salt", icon: "circle.grid.2x2.fill", better: .lower,
                raw: { $0.saltPer100g }, text: { Format.gramsSpaced($0.saltPer100g) })
        ]
    }

    /// Lato vincente della riga: `true` = sinistra, `false` = destra, `nil` = pari o dati mancanti.
    private func winner(_ row: Row, _ l: Product, _ r: Product) -> Bool? {
        guard let better = row.better, let a = row.raw(l), let b = row.raw(r), a != b else { return nil }
        return better == .lower ? a < b : a > b
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tr("Compare"))
                            .font(.largeTitle.weight(.bold))
                            .foregroundStyle(Color.flDark)
                        Text(tr("Discover the differences"))
                            .foregroundStyle(Color.flMuted)
                    }

                    HStack(alignment: .top, spacing: 12) {
                        card(for: left) { picking = .left }
                        card(for: right) { picking = .right }
                    }

                    if let left, let right {
                        table(left, right)
                    } else {
                        Text(tr("Select two products"))
                            .foregroundStyle(Color.flMuted)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 8)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .contentMargins(.bottom, 80, for: .scrollContent)
            .background(Color.flBackground)
            .toolbar(.hidden, for: .navigationBar)
        }
        .sheet(item: $picking) { slot in
            HistoryPicker(
                products: products.filter { $0 != (slot == .left ? right : left) }
            ) { product in
                if slot == .left { selectedLeft = product } else { selectedRight = product }
            }
        }
    }

    // MARK: Cards

    private func card(for product: Product?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                if let product {
                    ProductImage(url: product.imageURL, size: 80)
                    Text(product.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.flDark)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                } else {
                    Image(systemName: "plus")
                        .font(.title2)
                        .foregroundStyle(Color.flDark)
                        .frame(width: 52, height: 52)
                        .background(Color.flCarbs, in: Circle())
                    Text(tr("Product"))
                        .font(.headline)
                        .foregroundStyle(Color.flDark)
                    Text(tr("Add product"))
                        .font(.footnote)
                        .foregroundStyle(Color.flMuted)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 150)
            .padding(12)
            .background(.white, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.flDark.opacity(0.12)))
        }
        .buttonStyle(.plain)
    }

    // MARK: Side-by-side values

    private func table(_ left: Product, _ right: Product) -> some View {
        VStack(spacing: 0) {
            Text(basisLabel(left, right))
                .font(.footnote)
                .foregroundStyle(Color.flMuted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 8)

            ForEach(rows, id: \.label) { row in
                let win = winner(row, left, right)
                HStack {
                    value(row.text(left), highlighted: win == true)
                    VStack(spacing: 2) {
                        Image(systemName: row.icon)
                            .foregroundStyle(Color.flDark)
                        Text(tr(row.label))
                            .font(.caption)
                            .foregroundStyle(Color.flMuted)
                    }
                    .frame(width: 64)
                    .accessibilityElement(children: .combine)
                    value(row.text(right), highlighted: win == false)
                }
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(Color.flDark)
                .padding(.vertical, 14)
                .overlay(alignment: .bottom) { Divider() }
            }

            Text(tr("Best value in green: lower energy, fat, sugars and salt; higher protein."))
                .font(.caption)
                .foregroundStyle(Color.flMuted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 10)
        }
        .padding(16)
        .background(.white, in: RoundedRectangle(cornerRadius: 22))
    }

    private func value(_ text: String, highlighted: Bool) -> some View {
        Text(text)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(highlighted ? Color.flLight.opacity(0.35) : .clear, in: Capsule())
            .frame(maxWidth: .infinity)
    }

    /// "Per 100g", "Per 100ml" o, se le unità differiscono, "Per 100g / 100ml".
    private func basisLabel(_ l: Product, _ r: Product) -> String {
        l.unit == r.unit ? tr("Per 100%@", l.unit) : tr("Per 100%@ / 100%@", l.unit, r.unit)
    }
}

/// Elenco dei prodotti in cronologia, da cui scegliere.
private struct HistoryPicker: View {
    let products: [Product]
    var onPick: (Product) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    if products.isEmpty {
                        EmptyState(icon: "clock",
                                   title: "No products in history",
                                   message: "Scan a product from Home to compare it.")
                    } else {
                        ForEach(products) { product in
                            Button {
                                onPick(product)
                                dismiss()
                            } label: {
                                ProductRow(product: product, showsChevron: false)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(20)
            }
            .background(Color.flBackground)
            .navigationTitle(tr("Add product"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("Close")) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
