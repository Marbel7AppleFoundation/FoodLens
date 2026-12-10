//
//  ProductRow.swift
//  FoodLens
//

import SwiftUI

struct ProductImage: View {
    let url: URL?
    var size: CGFloat = 52

    var body: some View {
        AsyncImage(url: url) { phase in
            if let image = phase.image {
                image.resizable().scaledToFit()
            } else if phase.error != nil || url == nil {
                // Nessuna foto o download fallito.
                Image(systemName: "fork.knife")
                    .foregroundStyle(Color.flDark.opacity(0.4))
            } else {
                ProgressView()   // in caricamento
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Riga usata in "Recently Scanned" e nei preferiti.
struct ProductRow: View {
    let product: Product
    /// `false` nel selettore del confronto: niente freccia e niente testo di riserva.
    var showsChevron = true
    /// Se presente, mostra un cestino per eliminare solo questo prodotto.
    var onDelete: (() -> Void)?

    /// Marca e quantità reali se ci sono, altrimenti il testo di riserva.
    private var subtitle: String? {
        product.subtitleLine ?? (showsChevron ? tr("View product details") : nil)
    }

    var body: some View {
        HStack(spacing: 14) {
            ProductImage(url: product.imageURL)
            VStack(alignment: .leading, spacing: 4) {
                Text(product.name)
                    .font(.headline)
                    .foregroundStyle(Color.flDark)
                    .lineLimit(1)
                if let subtitle {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(Color.flMuted)
                }
            }
            Spacer()
            if let onDelete {
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.body)
                        .foregroundStyle(Color.flMuted)
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(tr("Remove from history"))
            }
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.flDark)
            }
        }
        .padding(14)
        .background(.white, in: RoundedRectangle(cornerRadius: 18))
    }
}

/// Stato vuoto con testi ad alto contrasto (al posto di `ContentUnavailableView`, troppo chiaro).
struct EmptyState: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 44))
                .foregroundStyle(Color.flDark.opacity(0.6))
            Text(tr(title))
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.flDark)
            Text(tr(message))
                .font(.callout)
                .foregroundStyle(Color.flMuted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
        .accessibilityElement(children: .combine)
    }
}
