import SwiftUI

struct CardBox<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: () -> Content
    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.line, lineWidth: 1))
    }
}

struct CategoryIcon: View {
    var cat: Category
    var size: CGFloat = 40
    var body: some View {
        Image(systemName: cat.symbol)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(cat.color)
            .frame(width: size, height: size)
            .background(cat.color.opacity(0.12), in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
            .accessibilityHidden(true)
    }
}

struct TxRow: View {
    var tx: Tx
    var body: some View {
        let c = Categories.byId(tx.cat)
        HStack(spacing: 12) {
            CategoryIcon(cat: c)
            VStack(alignment: .leading, spacing: 2) {
                Text(tx.merchant.isEmpty ? c.name : tx.merchant)
                    .font(Theme.body(15, .semibold)).foregroundStyle(Theme.ink).lineLimit(1)
                HStack(spacing: 6) {
                    Text("\(c.name) · \(Fmt.time(tx.date))").font(Theme.body(12)).foregroundStyle(Theme.muted)
                    if tx.fromBank {
                        Text(tx.src.hasPrefix("applepay") ? "Apple Pay" : "QIB")
                            .font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.gold)
                            .padding(.horizontal, 6).padding(.vertical, 1)
                            .background(Theme.goldSoft, in: Capsule())
                    }
                    if tx.currency != "QAR" {
                        Text("\(tx.currency) ما ينحسب").font(.system(size: 10)).foregroundStyle(Theme.red)
                    }
                }
            }
            Spacer(minLength: 8)
            Text(Fmt.signed(tx))
                .font(Theme.body(15, .bold))
                .foregroundStyle(tx.kind == .in ? Theme.green : Theme.red)
                .monospacedDigit()
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct SectionTitle: View {
    var text: String
    var body: some View {
        Text(text).font(Theme.head(16, .bold)).foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
    }
}

struct PrimaryButton: View {
    var title: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(Theme.body(16, .semibold)).frame(maxWidth: .infinity).padding(.vertical, 14)
                .foregroundStyle(Theme.onNavy)
                .background(Theme.navy, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct CategoryPicker: View {
    var kind: Kind
    @Binding var selected: String
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) {
            ForEach(Categories.list(for: kind)) { c in
                Button { selected = c.id } label: {
                    HStack(spacing: 6) {
                        Image(systemName: c.symbol).font(.system(size: 13, weight: .semibold))
                        Text(c.name).font(Theme.body(13, .medium)).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .foregroundStyle(selected == c.id ? Theme.onNavy : Theme.ink)
                    .background(selected == c.id ? Theme.navy : Theme.card, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected == c.id ? .isSelected : [])
            }
        }
    }
}

extension String {
    /// أرقام عربية/هندية → إنجليزية، ويشيل الفواصل.
    var asAmount: Double? { Ledger.parseAmount(self) }
}
