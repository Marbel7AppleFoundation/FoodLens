//
//  CompareView.swift
//  FoodLens
//

import SwiftUI
import SwiftData

/// Compare two products from a fresh scan or history.
struct CompareView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Product.lastScanned, order: .reverse) private var allProducts: [Product]

    private enum Slot: Identifiable {
        case left, right
        var id: Self { self }
    }

    @State private var selectedLeft: Product?
    @State private var selectedRight: Product?
    @State private var picking: Slot?
    @State private var scanner: Slot?
    @State private var pendingScan: PendingScan?
    @State private var missing: PendingScan?
    @State private var manual: PendingScan?
    @State private var errorMessage: String?
    @State private var isLoading = false
    @State private var showComparison = false

    private struct PendingScan: Identifiable {
        let slot: Slot
        let code: String
        var id: String { code }
    }

    /// Prodotti della cronologia (quelli tolti dalla cronologia non si propongono).
    private var products: [Product] { allProducts.filter(\.inHistory) }

    // Un prodotto eliminato dalla cronologia non deve più comparire nelle card.
    private var left: Product? { selectedLeft.flatMap { allProducts.contains($0) && $0.inHistory ? $0 : nil } }
    private var right: Product? { selectedRight.flatMap { allProducts.contains($0) && $0.inHistory ? $0 : nil } }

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
        guard l.unit == r.unit, let better = row.better, let a = row.raw(l), let b = row.raw(r), a != b else { return nil }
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
                        slotCard(.left, product: left)
                        slotCard(.right, product: right)
                    }

                    Button {
                        withAnimation(.easeInOut) { showComparison = true }
                    } label: {
                        Label("Compare Now", systemImage: "arrow.left.arrow.right")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .foregroundStyle(.white)
                            .background(Color.flDark, in: RoundedRectangle(cornerRadius: 16))
                    }
                    .buttonStyle(.plain)
                    .disabled(left == nil || right == nil || isLoading)
                    .opacity(left == nil || right == nil || isLoading ? 0.45 : 1)

                    if showComparison, let left, let right {
                        table(left, right)
                        recommendationCard(left, right)
                    } else {
                        Text(tr(left == nil || right == nil ? "Select two products" : "Tap Compare Now to see the differences"))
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
                select(product, for: slot)
            }
        }
        .fullScreenCover(item: $scanner, onDismiss: {
            guard let request = pendingScan else { return }
            pendingScan = nil
            Task { await lookup(request) }
        }) { slot in
            ScanView { code in
                pendingScan = PendingScan(slot: slot, code: code)
                scanner = nil
            }
        }
        .sheet(item: $manual) { request in
            AddProductView(code: request.code) { product in
                select(product, for: request.slot)
            }
        }
        .overlay {
            if isLoading {
                ZStack {
                    Color.black.opacity(0.25).ignoresSafeArea()
                    ProgressView("Looking up product…")
                        .padding(24)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                }
            }
        }
        .alert("Error", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(errorMessage ?? "") }
        .alert("Product not verified", isPresented: Binding(get: { missing != nil }, set: { if !$0 { missing = nil } }), presenting: missing) { request in
            Button("Add it manually") { manual = request }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("No matching product could be verified in Open Food Facts. You can enter the label details yourself.")
        }
    }

    private func select(_ product: Product, for slot: Slot) {
        let other = slot == .left ? right : left
        if let other, Barcode.matches(product.barcode, other.barcode) {
            errorMessage = "Choose a different product for the other slot."
            return
        }
        if slot == .left { selectedLeft = product } else { selectedRight = product }
        showComparison = false
    }

    private func lookup(_ request: PendingScan) async {
        isLoading = true
        defer { isLoading = false }
        do {
            let product = try await OpenFoodFactsService.lookupAndStore(barcode: request.code, in: context)
            select(product, for: request.slot)
        } catch let error as LookupError where error == .notFound || error == .mismatchedBarcode {
            missing = request
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: Cards

    private func slotCard(_ slot: Slot, product: Product?) -> some View {
        VStack(spacing: 8) {
            card(for: product, onRemove: {
                if slot == .left { selectedLeft = nil } else { selectedRight = nil }
                showComparison = false
            }) { picking = slot }
            Button { scanner = slot } label: {
                Label(product == nil ? "Scan product" : "Scan again", systemImage: "barcode.viewfinder")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .foregroundStyle(Color.flDark)
                    .background(Color.flProtein, in: RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            if let product {
                NavigationLink {
                    ProductDetailView(product: product)
                        .toolbar(.visible, for: .navigationBar)
                } label: {
                    Text("View details")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Color.flDark)
                }
            } else {
                Text("View details").font(.footnote.weight(.medium)).hidden()
            }
        }
    }

    private func card(for product: Product?, onRemove: @escaping () -> Void, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                if let product {
                    ProductImage(url: product.imageURL, size: 80)
                    Text(product.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.flDark)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                    if let subtitle = product.subtitleLine {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(Color.flMuted)
                            .lineLimit(1)
                    }
                } else {
                    Image(systemName: "plus")
                        .font(.title2)
                        .foregroundStyle(Color.flDark)
                        .frame(width: 52, height: 52)
                        .background(Color.flCarbs, in: Circle())
                    Text(tr("Product"))
                        .font(.headline)
                        .foregroundStyle(Color.flDark)
                    Text(tr("Choose from history"))
                        .font(.footnote)
                        .foregroundStyle(Color.flMuted)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 165)
            .padding(12)
            .background(.white, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.flDark.opacity(0.12)))
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) {
            if product != nil {
                Button(action: onRemove) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(Color.white, Color.flMuted)
                        .padding(8)
                }
                .accessibilityLabel(tr("Remove from comparison"))
            }
        }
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

            Text(tr(left.unit == right.unit ? "Green highlights lower energy, fat, sugars and salt, or higher protein. Not an overall health rating." : "Different units: values are shown without ranking."))
                .font(.caption)
                .foregroundStyle(Color.flMuted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 10)
        }
        .padding(16)
        .background(.white, in: RoundedRectangle(cornerRadius: 22))
    }

    // MARK: Nutrition recommendation

    private func recommendationCard(_ left: Product, _ right: Product) -> some View {
        let result = NutritionRecommendation.evaluate(
            .init(name: left.name, unit: left.packageUnitRaw,
                  energy: left.kcalPer100g, sugars: left.sugarsPer100g, salt: left.saltPer100g),
            .init(name: right.name, unit: right.packageUnitRaw,
                  energy: right.kcalPer100g, sugars: right.sugarsPer100g, salt: right.saltPer100g)
        )
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: result.hasPick ? "leaf.fill" : "info.circle")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Color.flDark)
                    .frame(width: 42, height: 42)
                    .background(.white, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("FoodLens Recommendation")
                        .font(.headline)
                        .foregroundStyle(Color.flDark)
                    Text(result.hasPick ? "Nutrition pick" : "Nutrition summary")
                        .font(.caption)
                        .foregroundStyle(Color.flMuted)
                }
                Spacer(minLength: 0)
            }
            Text(result.title)
                .font(.title3.weight(.bold))
                .foregroundStyle(Color.flDark)
                .fixedSize(horizontal: false, vertical: true)
            Text(result.reason)
                .font(.subheadline)
                .foregroundStyle(Color.flDark)
                .fixedSize(horizontal: false, vertical: true)
            Divider()
            Text("Based on energy, sugars and salt. For similar foods only; this is not a complete health rating or personalised advice.")
                .font(.caption)
                .foregroundStyle(Color.flMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(result.hasPick ? Color.flProtein : Color.white, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.flDark.opacity(0.12)))
        .accessibilityElement(children: .combine)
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
                                   message: "Close this list and tap Scan product to add a new product.")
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

// MARK: - Local, deterministic nutrition summary (not an official nutrition score)

private enum NutritionRecommendation {
    struct Input {
        let name: String
        let unit: String?
        let energy: Double?
        let sugars: Double?
        let salt: Double?
    }

    struct Result {
        let title: String
        let reason: String
        let hasPick: Bool
    }

    private struct Metric {
        let label: String
        let left: Double?
        let right: Double?
        let tolerance: Double
        let maximum: Double
    }

    static func evaluate(_ left: Input, _ right: Input) -> Result {
        guard let unit = left.unit, ["g", "ml"].contains(unit), unit == right.unit else {
            return Result(title: "No direct recommendation", reason: "The nutrition units differ or are unknown. Compare products with the same confirmed serving basis.", hasPick: false)
        }
        let metrics = [
            Metric(label: "sugars", left: left.sugars, right: right.sugars, tolerance: 0.1, maximum: 100),
            Metric(label: "salt", left: left.salt, right: right.salt, tolerance: 0.01, maximum: 100),
            Metric(label: "energy", left: left.energy, right: right.energy, tolerance: 1, maximum: 1000)
        ]
        var leftBetter: [String] = []
        var rightBetter: [String] = []
        for metric in metrics {
            guard let a = metric.left, let b = metric.right,
                  a.isFinite, b.isFinite, a >= 0, b >= 0,
                  a <= metric.maximum, b <= metric.maximum else {
                return Result(title: "Not enough reliable data", reason: "Both products need valid energy, sugar and salt values before a nutrition pick can be made.", hasPick: false)
            }
            // Ignore tiny differences that may only reflect label rounding.
            if b - a > metric.tolerance + 0.0000001 { leftBetter.append(metric.label) }
            if a - b > metric.tolerance + 0.0000001 { rightBetter.append(metric.label) }
        }
        let basis = "per 100 \(unit)"
        if leftBetter.isEmpty && rightBetter.isEmpty {
            return Result(title: "Very similar nutrition", reason: "Energy, sugars and salt are similar \(basis). Neither product has a clear advantage on these measures.", hasPick: false)
        }
        if !leftBetter.isEmpty && !rightBetter.isEmpty {
            return Result(title: "Both have advantages", reason: "\(left.name) is lower in \(join(leftBetter)); \(right.name) is lower in \(join(rightBetter)) \(basis). There is no clear overall pick on these measures.", hasPick: false)
        }
        let pick = leftBetter.isEmpty ? right : left
        let advantages = leftBetter.isEmpty ? rightBetter : leftBetter
        let rest = advantages.count == metrics.count ? "" : " The other measured values are similar."
        return Result(title: pick.name, reason: "For similar foods, this may be the better nutritional choice: it is lower in \(join(advantages)) \(basis)." + rest, hasPick: true)
    }

    private static func join(_ items: [String]) -> String {
        switch items.count {
        case 0: return ""
        case 1: return items[0]
        case 2: return items.joined(separator: " and ")
        default: return items.dropLast().joined(separator: ", ") + " and " + items[items.count - 1]
        }
    }
}
