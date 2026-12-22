import SwiftUI

/// "Feed the cat": pick a tip and the cat fills up to match. The cat is
/// off-white here because lime means a live mic.
struct SupportPage: View {
    @Environment(TipStore.self) private var store
    @State private var selectedID: String?
    let onBack: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                PageHeader(onBack: onBack)
                Spacer()
            }
            FedCat(fill: store.showsThankYou ? 1 : fill, isHappy: store.isCelebrating)
                .accessibilityHidden(true)
            VStack(spacing: 5) {
                Text(store.showsThankYou ? "Thank you!" : "Feed the cat")
                    .font(Theme.title(28))
                    .accessibilityAddTraits(.isHeader)
                Text(store.showsThankYou
                    ? "The cat is full, and you’re helping keep Mewt free for everyone."
                    : "Mewt is free and stays free. A tip supports its development.")
                    .foregroundStyle(Theme.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2, reservesSpace: true)
                    .padding(.horizontal, 24)
            }
            .padding(.top, 8)

            tips.padding(.top, 12)
            tipButton.padding(.top, 14)
            note
                .font(.system(size: 12))
                .foregroundStyle(Theme.secondary)
                .frame(height: 16)
                .padding(.top, 10)
        }
        .font(.system(size: 13))
        .padding(Theme.pagePadding)
        .task { await store.loadProductsIfNeeded() }
        .onDisappear { store.dismissThankYou() }
    }

    // MARK: - Tips

    private var tips: some View {
        VStack(spacing: 0) {
            ThemeDivider()
            ForEach(isLoading ? Self.placeholders : store.products) { product in
                TipRow(product: product, isSelected: product.id == selected?.id) { selectedID = product.id }
                    .overlay(alignment: .bottom) { ThemeDivider() }
            }
            .redacted(reason: isLoading ? .placeholder : [])
            .disabled(isLoading || store.isPurchasing)
        }
        // Holds the page's height when there is nothing to list.
        .frame(height: 1 + TipRow.height * CGFloat(TipStore.productIDs.count), alignment: .top)
        .overlay {
            if store.phase == .failed {
                Text("Tips are unavailable right now").foregroundStyle(Theme.secondary)
            }
        }
    }

    private var tipButton: some View {
        Button {
            Task {
                if store.phase == .failed {
                    await store.loadProductsIfNeeded()
                } else if let selected {
                    await store.purchase(selected)
                }
            }
        } label: {
            if store.phase == .failed {
                Text("Try again")
            } else if store.isPurchasing || isLoading {
                ProgressView().controlSize(.small)
                    .accessibilityLabel(isLoading ? "Loading tips" : "Buying")
            } else if let selected {
                Text("Tip \(selected.displayPrice)")
            }
        }
        .buttonStyle(PrimaryButtonStyle(fill: Theme.text))
        .disabled(isLoading || store.isPurchasing)
    }

    @ViewBuilder private var note: some View {
        if store.purchaseFailed {
            Text("The tip didn’t go through. Please try again.").foregroundStyle(Theme.warning)
        } else if store.phase == .pending {
            Label("Waiting for approval…", systemImage: "hourglass")
        } else {
            Text("One-time. Tips unlock nothing.")
        }
    }

    private var isLoading: Bool { store.phase == .idle || store.phase == .loading }

    /// The middle tip until the user picks one.
    private var selected: TipProduct? {
        store.products.first { $0.id == selectedID }
            ?? (store.products.isEmpty ? nil : store.products[store.products.count / 2])
    }

    private var fill: Double {
        Self.fill(index: store.products.firstIndex { $0.id == selected?.id }, count: store.products.count)
    }

    /// From a nibble for the smallest tip to a full cat for the largest.
    static func fill(index: Int?, count: Int) -> Double {
        guard let index else { return 0 }
        guard count > 1 else { return 1 }
        return 0.4 + 0.6 * Double(index) / Double(count - 1)
    }

    private static let placeholders: [TipProduct] = zip(TipStore.productIDs, ["Treat", "Tuna Can", "Cat Tower"]).map {
        TipProduct(id: $0, displayName: $1, displayPrice: "$0.00", price: 0)
    }
}

private struct TipRow: View {
    static let height: CGFloat = 40
    let product: TipProduct
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 10) {
                Circle()
                    .strokeBorder(isSelected ? Theme.text : Theme.text.opacity(0.4), lineWidth: isSelected ? 4.5 : 1.5)
                    .frame(width: 14, height: 14)
                Text(product.displayName).lineLimit(1)
                Spacer()
                Text(product.displayPrice)
                    .fontWeight(isSelected ? .semibold : .regular)
                    .foregroundStyle(isSelected ? Theme.text : Theme.secondary)
                    .monospacedDigit()
            }
        }
        .buttonStyle(RowButtonStyle(minHeight: Self.height))
        .accessibilityLabel("\(product.displayName), \(product.displayPrice)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct FedCat: View {
    let fill: Double
    let isHappy: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: !isHappy || reduceMotion)) { context in
            let isWiggling = isHappy && !reduceMotion
            let phase = context.date.timeIntervalSinceReferenceDate * 9
            FilledCat(fill: fill, color: Theme.text, size: 112)
                .rotationEffect(.degrees(isWiggling ? 4 * sin(phase) : 0), anchor: .bottom)
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.45), value: fill)
    }
}
