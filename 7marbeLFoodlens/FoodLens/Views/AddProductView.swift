//
//  AddProductView.swift
//  FoodLens
//
//  Modulo per aggiungere un prodotto che non esiste su Open Food Facts.
//  Resta salvato solo sul telefono; i campi lasciati vuoti restano "non disponibili".
//

import SwiftUI
import SwiftData

struct AddProductView: View {
    let code: String
    var isCorrection = false
    var onSave: (Product) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var brand = ""
    @State private var amount = ""
    @State private var unit = "g"
    @State private var kcal = ""
    @State private var protein = ""
    @State private var carbs = ""
    @State private var fat = ""
    @State private var sugars = ""
    @State private var salt = ""
    @State private var ingredients = ""
    @State private var confirmed = false
    @State private var message = ""

    private var canSave: Bool {
        confirmed && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(tr("Barcode: %@", code)).font(.headline)
                    Text(tr("Copy the values from the label. Leave a field empty if you don't know it: it will show as unavailable, never as zero."))
                        .font(.footnote)
                        .foregroundStyle(Color.flMuted)
                }

                Section(tr("Product information")) {
                    TextField(tr("Product name (required)"), text: $name)
                    TextField(tr("Brand"), text: $brand)
                    HStack {
                        TextField(tr("Package amount"), text: $amount)
                            .keyboardType(.decimalPad)
                        Picker(tr("Unit"), selection: $unit) {
                            Text("g").tag("g")
                            Text("ml").tag("ml")
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 110)
                    }
                }

                Section(tr("Nutrition per 100 %@", unit)) {
                    field("Energy (kcal)", $kcal)
                    field("Protein (g)", $protein)
                    field("Carbs (g)", $carbs)
                    field("Fat (g)", $fat)
                    field("Sugars (g)", $sugars)
                    field("Salt (g)", $salt)
                }

                Section(tr("Ingredients")) {
                    TextField(tr("Ingredients (comma separated)"), text: $ingredients, axis: .vertical)
                        .lineLimit(2...6)
                }

                Section {
                    Toggle(tr("I checked these values against the label."), isOn: $confirmed)
                    Button(tr("Save product")) { save() }
                        .disabled(!canSave)
                    if !message.isEmpty {
                        Text(message).font(.footnote).foregroundStyle(.red)
                    }
                }
            }
            .tint(Color.flDark)
            .navigationTitle(tr(isCorrection ? "Correct product" : "Add a product"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(tr("Cancel")) { dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(tr("Done")) {
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),
                                                        to: nil, from: nil, for: nil)
                    }
                }
            }
        }
    }

    private func field(_ label: String, _ text: Binding<String>) -> some View {
        HStack {
            Text(tr(label))
            Spacer()
            TextField(tr("Unknown"), text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 110)
        }
    }

    /// Testo → numero (virgola o punto). Vuoto = `nil`; non valido o negativo = `.failure`.
    private func parse(_ raw: String) -> Result<Double?, Never>? {
        let t = raw.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        if t.isEmpty { return .success(nil) }
        guard let v = Double(t), v.isFinite, v >= 0, v < 100_000 else { return nil }
        return .success(v)
    }

    private func save() {
        guard let amountValue = parse(amount),
              let kcalValue = parse(kcal), let proteinValue = parse(protein),
              let carbsValue = parse(carbs), let fatValue = parse(fat),
              let sugarsValue = parse(sugars), let saltValue = parse(salt) else {
            message = tr("Check the nutrition values: they must be numbers, not negative.")
            return
        }
        if case .success(let a) = amountValue, a == 0 {
            message = tr("Enter a valid package amount.")
            return
        }

        // Se esiste già un record con lo stesso codice (es. nascosto) lo aggiorna.
        let all = (try? context.fetch(FetchDescriptor<Product>())) ?? []
        let existing = all.first { $0.barcode == code } ?? all.first { Barcode.matches($0.barcode, code) }
        let product = existing ?? Product(barcode: code, name: "")
        // Old online fields may belong to a different variant. Do not retain them.
        product.imageURLString = nil
        product.packageGrams = nil
        product.manualPortionAmount = nil
        product.allergensRaw = nil
        product.labelsRaw = nil
        product.manufacturingPlaces = nil
        product.ingredientsOrigin = nil
        product.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        product.removedFromHistory = nil
        product.lastScanned = .now
        let trimmedBrand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
        product.brand = trimmedBrand.isEmpty ? nil : trimmedBrand
        if case .success(let a) = amountValue { product.manualPackageAmount = a }
        product.packageUnitRaw = unit
        if case .success(let v) = kcalValue { product.kcalPer100g = v }
        if case .success(let v) = proteinValue { product.proteinPer100g = v }
        if case .success(let v) = carbsValue { product.carbsPer100g = v }
        if case .success(let v) = fatValue { product.fatPer100g = v }
        if case .success(let v) = sugarsValue { product.sugarsPer100g = v }
        if case .success(let v) = saltValue { product.saltPer100g = v }
        let list = ingredients.split(whereSeparator: { $0 == "," || $0 == "\n" })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { $0.prefix(1).uppercased() + $0.dropFirst() }
        product.ingredientsRaw = list.isEmpty ? nil : list.joined(separator: "|")
        product.userAdded = true

        if existing == nil { context.insert(product) }
        do {
            try context.save()
            dismiss()
            onSave(product)
        } catch {
            context.rollback()
            message = "Couldn't save this product. Please try again."
        }
    }
}

#if DEBUG
#Preview("Add product") {
    AddProductView(code: "1234567890123") { _ in }
        .modelContainer(PreviewData.container)
}
#endif
