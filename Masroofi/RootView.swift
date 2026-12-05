import SwiftUI

struct RootView: View {
    @Environment(Store.self) private var store
    @State private var tab: Int = {
        let a = ProcessInfo.processInfo.arguments
        if let i = a.firstIndex(of: "-tab"), i + 1 < a.count, let n = Int(a[i + 1]) { return n }
        return 0
    }()
    private let gallery = ProcessInfo.processInfo.arguments.contains("-gallery")

    var body: some View {
        @Bindable var store = store
        Group {
            if gallery {
                WidgetGallery()
            } else if !store.isSetUp {
                OnboardingView()
            } else {
                VStack(spacing: 0) {
                TabView(selection: $tab) {
                    Tab("الرئيسية", systemImage: "house.fill", value: 0) { NavigationStack { HomeView() } }
                    Tab("الصرف", systemImage: "list.bullet", value: 1) { NavigationStack { TxListView() } }
                    Tab("التوفير", systemImage: "target", value: 2) { NavigationStack { GoalsView() } }
                    Tab("التقرير", systemImage: "chart.bar.fill", value: 3) { NavigationStack { ReportView() } }
                }
                if !store.data.prefs.adsRemoved { AdBanner() }
                }
            }
        }
        .background(Theme.bg)
        .sheet(isPresented: $store.showAdd) { AddTxSheet() }
        .sheet(isPresented: $store.showGuide) { AutomationGuideView() }
        .task {
            let a = ProcessInfo.processInfo.arguments
            if a.contains("-guide") { store.showGuide = true }
            if a.contains("-credit") { store.selectedCard = store.data.cards.first { $0.kind == .credit }?.id }
        }
        .overlay(alignment: .top) {
            if let t = store.toast {
                ToastView(toast: t)
                    .padding(.horizontal, 16)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }
}

struct ToastView: View {
    @Environment(Store.self) private var store
    var toast: Store.Toast
    @State private var editing: String?

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.onNavy)
            Text(toast.text).font(Theme.body(14, .medium)).foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading)
            if let id = toast.txId {
                Button("غيّر التصنيف") { editing = id }
                    .font(Theme.body(12, .semibold)).buttonStyle(.borderedProminent).tint(Theme.onNavy)
                    .foregroundStyle(Theme.navy)
            }
        }
        .padding(14)
        .background(Theme.navy, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
        .sheet(item: Binding(get: { editing.map { IdBox(id: $0) } }, set: { editing = $0?.id })) { box in
            TxDetailSheet(txId: box.id)
        }
    }
}

struct IdBox: Identifiable { let id: String }

/// يعرض الويدجت داخل التطبيق (لصور المعاينة).
struct WidgetGallery: View {
    let s = WidgetSnapshot.sample
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Text("الويدجت").font(Theme.head(22, .heavy)).frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 14) {
                    tile { RemainingSmallView(s: s) }
                    tile { TodaySmallView(s: s) }
                }
                tile(width: 338) { QuickAddMediumView(s: s) { AddBadge() } }
                Text("شاشة القفل").font(Theme.head(18, .bold)).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
                HStack(spacing: 12) {
                    TodayCircularView(s: s).frame(width: 72, height: 72).padding(6)
                        .background(.black.opacity(0.75), in: Circle()).foregroundStyle(.white)
                    RemainingRectView(s: s).padding(12).frame(width: 180)
                        .background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 16)).foregroundStyle(.white)
                }
            }
            .padding(20)
        }
        .background(LinearGradient(colors: [Color(white: 0.55), Color(red: 0.78, green: 0.72, blue: 0.65)], startPoint: .top, endPoint: .bottom))
    }

    private func tile<V: View>(width: CGFloat = 162, @ViewBuilder _ v: () -> V) -> some View {
        v().padding(15).frame(width: width, height: 162)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: .black.opacity(0.15), radius: 10, y: 4)
    }
}
