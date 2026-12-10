//
//  HomeView.swift
//  FoodLens
//

import SwiftUI
import SwiftData

struct HomeView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Product.lastScanned, order: .reverse) private var products: [Product]

    @State private var path: [Product] = []
    @State private var showScanner = false
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var confirmClear = false
    @State private var notFoundCode: String?
    @State private var newProductCode: NewProductCode?

    private struct NewProductCode: Identifiable { let id: String }

    private var history: [Product] { products.filter(\.inHistory) }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    scanCard
                    recentList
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
        .fullScreenCover(isPresented: $showScanner) {
            ScanView { code in
                showScanner = false
                Task { await lookup(code) }
            }
        }
        .sheet(item: $newProductCode) { item in
            AddProductView(code: item.id) { product in path.append(product) }
        }
        .overlay {
            if isLoading {
                ZStack {
                    Color.black.opacity(0.25).ignoresSafeArea()
                    ProgressView(tr("Looking up product…"))
                        .padding(24)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
                }
            }
        }
        .alert(tr("Error"), isPresented: Binding(get: { errorMessage != nil },
                                              set: { if !$0 { errorMessage = nil } })) {
            Button(tr("OK"), role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .alert(tr("Product not found"), isPresented: Binding(get: { notFoundCode != nil },
                                                             set: { if !$0 { notFoundCode = nil } })) {
            Button(tr("Add it manually")) {
                if let code = notFoundCode { newProductCode = NewProductCode(id: code) }
            }
            Button(tr("Cancel"), role: .cancel) {}
        } message: {
            Text(tr("This barcode isn't in Open Food Facts. You can add it yourself; it is saved only on this iPhone."))
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemName: "leaf.fill")
                .font(.system(size: 46))
                .foregroundStyle(
                    LinearGradient(colors: [Color.flLight, Color.flDark],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .rotationEffect(.degrees(-10))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("Hello! Ready to scan?"))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(Color.flDark)
                Text(tr("Discover what's inside"))
                    .font(.system(size: 17, weight: .medium, design: .rounded))
                    .foregroundStyle(Color.flMuted)
            }
        }
    }

    private var scanCard: some View {
        Button { showScanner = true } label: {
            VStack(spacing: 6) {
                Image(systemName: "barcode.viewfinder")
                    .font(.system(size: 52, weight: .light))
                Text(tr("Scan a product"))
                    .font(.system(size: 24, weight: .bold, design: .rounded))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 28)
            .background(Color.flDark, in: RoundedRectangle(cornerRadius: 28))
        }
        .buttonStyle(.plain)
    }

    private var recentList: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(tr("Recently Scanned"))
                    .font(.headline)
                    .foregroundStyle(Color.flDark)
                Spacer()
                if !history.isEmpty {
                    Button(tr("Clear"), role: .destructive) { confirmClear = true }
                        .font(.subheadline)
                }
            }
            .confirmationDialog(tr("Clear history?"), isPresented: $confirmClear, titleVisibility: .visible) {
                Button(tr("Clear history"), role: .destructive) { clearHistory() }
            } message: {
                Text(tr("Favorites stay in the Favorites tab."))
            }

            if history.isEmpty {
                Text(tr("No products scanned yet."))
                    .foregroundStyle(Color.flMuted)
                    .padding(.top, 4)
            } else {
                ForEach(history.prefix(10)) { product in
                    NavigationLink(value: product) {
                        ProductRow(product: product) { product.removeFromHistory(in: context) }
                    }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(tr("Remove from history"), systemImage: "trash", role: .destructive) {
                                product.removeFromHistory(in: context)
                            }
                        }
                }
            }
        }
    }

    private func clearHistory() {
        for product in history { product.removeFromHistory(in: context) }
    }

    private func lookup(_ code: String) async {
        isLoading = true
        defer { isLoading = false }
        do {
            let product = try await OpenFoodFactsService.lookupAndStore(barcode: code, in: context)
            path.append(product)
        } catch LookupError.notFound {
            notFoundCode = code.filter(\.isNumber)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
