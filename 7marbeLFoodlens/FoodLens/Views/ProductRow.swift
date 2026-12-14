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

/// Trascina la riga verso sinistra: compare un cestino rosso, un tocco elimina.
struct SwipeToDelete: ViewModifier {
    let label: String
    let onDelete: () -> Void
    private let reveal: CGFloat = 84
    @State private var offset: CGFloat = 0
    @State private var startOffset: CGFloat = 0
    @State private var dragging = false
    @State private var suppressTap = false

    func body(content: Content) -> some View {
        ZStack(alignment: .trailing) {
            Button {
                withAnimation(.easeOut(duration: 0.2)) { offset = 0 }
                onDelete()
            } label: {
                Image(systemName: "trash.fill")
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: reveal)
                    .frame(maxHeight: .infinity)
                    .background(Color.red, in: RoundedRectangle(cornerRadius: 18))
            }
            .buttonStyle(.plain)
            .opacity(offset < 0 ? 1 : 0)
            .accessibilityLabel(label)

            content
                .offset(x: offset)
                .allowsHitTesting(offset == 0 && !suppressTap)
                .overlay {
                    if offset < 0 {
                        Color.clear.contentShape(Rectangle()).offset(x: offset)
                            .onTapGesture { withAnimation(.easeOut(duration: 0.2)) { offset = 0 } }
                    }
                }
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 15)
                .onChanged { value in
                    if !dragging {
                        guard abs(value.translation.width) > abs(value.translation.height) else { return }
                        dragging = true
                        suppressTap = true
                        startOffset = offset
                    }
                    offset = min(0, max(-reveal - 20, startOffset + value.translation.width))
                }
                .onEnded { _ in
                    guard dragging else { return }
                    dragging = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { suppressTap = false }
                    withAnimation(.easeOut(duration: 0.2)) { offset = offset < -reveal / 2 ? -reveal : 0 }
                }
        )
        .accessibilityAction(named: label, onDelete)
    }
}

extension View {
    func swipeToDelete(label: String, perform: @escaping () -> Void) -> some View {
        modifier(SwipeToDelete(label: label, onDelete: perform))
    }
}

/// Riga usata in "Recently Scanned" e nei preferiti.
struct ProductRow: View {
    let product: Product
    /// `false` nel selettore del confronto: niente freccia e niente testo di riserva.
    var showsChevron = true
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
