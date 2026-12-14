//
//  ProductDetailView.swift
//  FoodLens
//

import SwiftUI

struct ProductDetailView: View {
    @Bindable var product: Product
    private enum Basis { case per100, portion, package }
    private enum Target: Identifiable {
        case package, portion
        var id: Self { self }
    }

    @State private var wantedBasis: Basis = .package
    @State private var editing: Target?
    @State private var amountText = ""
    @State private var showCorrection = false

    /// "Per package" è disponibile solo se conosciamo il peso della confezione.
    private var canShowPackage: Bool { (product.packageAmount ?? 0) > 0 }
    private var canShowPortion: Bool { (product.portionAmount ?? 0) > 0 }

    /// La base effettiva: se il dato richiesto manca si torna a "per 100".
    private var basis: Basis {
        switch wantedBasis {
        case .package: canShowPackage ? .package : .per100
        case .portion: canShowPortion ? .portion : .per100
        case .per100: .per100
        }
    }
    private var showingPackage: Bool { basis == .package }

    private var factor: Double {
        switch basis {
        case .per100: 1
        case .portion: (product.portionAmount ?? 100) / 100
        case .package: (product.packageAmount ?? 100) / 100
        }
    }

    private var basisText: String {
        switch basis {
        case .per100: tr("Per 100%@", product.unit)
        case .portion: tr("Per portion · %@", Format.amount(product.portionAmount, unit: product.unit))
        case .package: tr("Per package · %@", Format.amount(product.packageAmount, unit: product.unit))
        }
    }

    private var editingTitle: String { editing == .portion ? tr("Portion size") : tr("Package size") }

    private func scaled(_ v: Double?) -> Double? { v.map { $0 * factor } }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                ProductImage(url: product.imageURL, size: 150)

                Text(product.name)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(Color.flDark)
                    .multilineTextAlignment(.center)

                Text("Barcode: \(product.barcode)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(Color.flMuted)
                    .textSelection(.enabled)
                Button { showCorrection = true } label: {
                    Label("Wrong product? Correct details", systemImage: "square.and.pencil")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.flDark)
                }
                basisPicker
                packageSizeRow
                portionRow
                energyCard
                macrosCard
                sugarsSaltCard
                ProductInfoSections(product: product)
                if product.userAdded == true {
                    Text(tr("Label data entered by you. Stored on this iPhone."))
                        .font(.footnote)
                        .foregroundStyle(Color.flMuted)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(Color.flBackground)
        .sheet(isPresented: $showCorrection) {
            AddProductView(code: product.barcode, isCorrection: true) { _ in }
        }
        .navigationTitle(tr("Product Details"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .alert(editingTitle, isPresented: Binding(get: { editing != nil },
                                                  set: { if !$0 { editing = nil } })) {
            TextField(tr("Amount in %@", product.unit), text: $amountText)
                .keyboardType(.decimalPad)
            Button(tr("Save")) { saveAmount() }
            if editing == .portion, product.manualPortionAmount != nil {
                Button(tr("Remove"), role: .destructive) {
                    product.manualPortionAmount = nil
                    wantedBasis = .per100
                }
            } else if editing == .package, product.manualPackageAmount != nil {
                Button(tr("Remove"), role: .destructive) { product.manualPackageAmount = nil }
            }
            Button(tr("Cancel"), role: .cancel) {}
        } message: {
            Text(editing == .portion
                 ? tr("Enter the size of one portion, as you eat it.")
                 : tr("Enter the weight or volume printed on the package."))
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    product.isFavorite.toggle()
                } label: {
                    Image(systemName: product.isFavorite ? "star.fill" : "star")
                        .foregroundStyle(product.isFavorite ? Color.yellow : Color.flDark)
                }
                .accessibilityLabel(product.isFavorite ? tr("Remove from favorites") : tr("Add to favorites"))
            }
        }
    }

    /// Il database non ha il peso della confezione: l'utente può inserirlo a mano.
    @ViewBuilder
    private var packageSizeRow: some View {
        if product.packageGrams ?? 0 <= 0 {
            Button {
                amountText = product.manualPackageAmount.map { Format.amount($0, unit: "").trimmingCharacters(in: .whitespaces) } ?? ""
                editing = .package
            } label: {
                Label(product.packageAmountIsManual
                      ? tr("Package size: %@ (entered by you) · Edit", Format.amount(product.packageAmount, unit: product.unit))
                      : tr("Package size not available · Add it"),
                      systemImage: "square.and.pencil")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.flDark)
            }
        }
    }

    /// La porzione la sceglie l'utente: è sempre etichettata come inserita da lui.
    @ViewBuilder
    private var portionRow: some View {
        if basis == .portion {
            Button { startEditingPortion() } label: {
                Label(tr("Portion: %@ (entered by you) · Edit", Format.amount(product.portionAmount, unit: product.unit)),
                      systemImage: "square.and.pencil")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.flDark)
            }
        }
    }

    private func startEditingPortion() {
        amountText = product.manualPortionAmount.map { Format.amount($0, unit: "").trimmingCharacters(in: .whitespaces) } ?? ""
        editing = .portion
    }

    private func saveAmount() {
        let value = Double(amountText.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
        guard let value, value > 0, value < 100_000 else { return }
        if editing == .portion {
            product.manualPortionAmount = value
            wantedBasis = .portion
        } else {
            product.manualPackageAmount = value
        }
    }

    private var basisPicker: some View {
        HStack(spacing: 0) {
            segment(tr("Per 100%@", product.unit), selected: basis == .per100) { wantedBasis = .per100 }
            segment(tr("Per portion"), selected: basis == .portion) {
                if canShowPortion { wantedBasis = .portion } else { startEditingPortion() }
            }
            segment(tr("Per package"), selected: basis == .package) { wantedBasis = .package }
                .disabled(!canShowPackage)
                .opacity(canShowPackage ? 1 : 0.4)
        }
        .padding(4)
        .background(Color.flProtein.opacity(0.7), in: RoundedRectangle(cornerRadius: 14))
    }

    private func segment(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .foregroundStyle(selected ? .white : Color.flDark)
                .background(selected ? Color.flDark : .clear, in: RoundedRectangle(cornerRadius: 11))
        }
        .buttonStyle(.plain)
    }

    private var energyCaption: String {
        switch basis {
        case .per100: tr("Per 100%@", product.unit)
        case .portion: tr("One portion · %@", Format.amount(product.portionAmount, unit: product.unit))
        case .package: tr("Entire package · %@", Format.amount(product.packageAmount, unit: product.unit))
        }
    }

    private var energyCard: some View {
        VStack(spacing: 2) {
            Image(systemName: "flame.fill")
                .foregroundStyle(Color.flLight)
                .font(.title2)
            Text(tr("Energy")).font(.subheadline)
            Text(Format.kcal(scaled(product.kcalPer100g)))
                .font(.system(size: 44, weight: .bold, design: .rounded))
            Text(energyCaption)
                .font(.footnote)
                .foregroundStyle(Color.white.opacity(0.9))
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background(Color.flDark, in: RoundedRectangle(cornerRadius: 24))
    }

    private var macrosCard: some View {
        card(title: tr("Macronutrients")) {
            HStack(spacing: 10) {
                macro("bolt.fill", scaled(product.proteinPer100g), tr("Protein"), .flProtein)
                macro("fork.knife", scaled(product.carbsPer100g), tr("Carbs"), .flCarbs)
                macro("drop.fill", scaled(product.fatPer100g), tr("Fat"), .flFat)
            }
            Text(basisText)
                .font(.footnote)
                .foregroundStyle(Color.flMuted)
        }
    }

    private var sugarsSaltCard: some View {
        card(title: tr("Sugars & Salt")) {
            VStack(spacing: 0) {
                valueRow("cube.fill", tr("Sugars"), scaled(product.sugarsPer100g))
                Divider().padding(.vertical, 10)
                valueRow("circle.grid.2x2.fill", tr("Salt"), scaled(product.saltPer100g))
            }
        }
    }

    private func valueRow(_ icon: String, _ label: String, _ value: Double?) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).foregroundStyle(Color.flDark).frame(width: 22)
            Text(label).foregroundStyle(Color.flDark)
            Spacer()
            Text(Format.gramsSpaced(value))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.flDark)
        }
    }

    private func card<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.flDark)
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 22))
    }

    private func macro(_ icon: String, _ value: Double?, _ label: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon).foregroundStyle(Color.flDark)
            Text(Format.grams(value))
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundStyle(Color.flDark)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.subheadline)
                .foregroundStyle(Color.flDark)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color, in: RoundedRectangle(cornerRadius: 16))
    }
}
