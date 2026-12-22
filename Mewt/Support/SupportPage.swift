import SwiftUI

/// "Support Mewt" sub-page, opened from the heart in the main popover
/// footer. Layout B from prototype #5.
struct SupportPage: View {
    @Environment(TipStore.self) private var store
    let onBack: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PageHeader(title: "Support Mewt", onBack: onBack)

            Text("Mewt is free and stays free. If you enjoy having Mewt on your menu bar, you can support its development with a tip.")
                .foregroundStyle(Theme.secondary)
                .fixedSize(horizontal: false, vertical: true)

            tips

            Text("Tips are one-time and unlock nothing.")
                .font(.system(size: 11))
                .foregroundStyle(Theme.secondary)

            if store.phase == .pending {
                Label("Waiting for approval…", systemImage: "hourglass")
                    .foregroundStyle(Theme.secondary)
            }
            if store.purchaseFailed {
                Text("The purchase didn't go through. Please try again.")
                    .foregroundStyle(Theme.warning)
            }
            if store.showsThankYou {
                ThankYouBanner(reacting: store.isCelebrating)
            }
        }
        .task { await store.loadProductsIfNeeded() }
        .onDisappear { store.dismissThankYou() }
        .animation(.smooth, value: store.showsThankYou)
        .font(.system(size: 13))
        .padding(Theme.pagePadding)
    }

    @ViewBuilder private var tips: some View {
        switch store.phase {
        case .idle, .loading:
            HStack(spacing: 8) {
                ForEach(Self.placeholders) { TipCard(product: $0, busy: false, action: {}) }
            }
            .redacted(reason: .placeholder)
            .disabled(true)
        case .failed:
            Text("Tips are unavailable right now.")
                .foregroundStyle(Theme.warning)
        case .ready, .purchasing, .pending:
            HStack(spacing: 8) {
                ForEach(store.products) { product in
                    TipCard(product: product, busy: store.phase == .purchasing(product.id)) {
                        Task { await store.purchase(product) }
                    }
                    .disabled(store.isPurchasing)
                }
            }
        }
    }

    private static let placeholders: [TipProduct] = zip(TipStore.productIDs, ["Treat", "Tuna Can", "Cat Tower"]).map {
        TipProduct(id: $0, displayName: $1, displayPrice: "฿00", price: 0)
    }
}

private struct TipCard: View {
    let product: TipProduct
    let busy: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Text(Self.emoji(for: product.id)).font(.largeTitle)
                Text(product.displayName)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Group {
                    if busy { ProgressView().controlSize(.mini) } else { Text(product.displayPrice) }
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.live)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(Theme.text.opacity(0.08), in: .rect(cornerRadius: 12))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(product.displayName) tip, \(product.displayPrice)")
    }

    private static func emoji(for id: String) -> String {
        if id.hasSuffix(".treat") { return "🐟" }
        if id.hasSuffix(".tuna") { return "🥫" }
        return "🏰"
    }
}

private struct ThankYouBanner: View {
    let reacting: Bool

    var body: some View {
        HStack(spacing: 8) {
            if reacting {
                HappyCat()
                    .transition(.scale.combined(with: .opacity))
            }
            Text("Thank you for supporting Mewt! ❤️")
                .fixedSize(horizontal: false, vertical: true)
        }
        .animation(.smooth, value: reacting)
    }
}

/// The meter cat bobbing as if it were purring along.
private struct HappyCat: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 15, paused: reduceMotion)) { context in
            let phase = context.date.timeIntervalSinceReferenceDate * 6
            VectorPoseView(status: .talking, amplitude: 0.35 + 0.25 * sin(phase), size: 32)
        }
    }
}
