import SwiftUI

struct OnboardingView: View {
    @Environment(Store.self) private var store
    @State private var income = ""
    @State private var payday = 26
    @State private var error = ""

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Image(systemName: "banknote.fill").font(.system(size: 44)).foregroundStyle(Theme.gold).padding(.top, 40)
                Text("هلا بك في مصروفي").font(Theme.head(26, .heavy)).foregroundStyle(Theme.ink)
                Text("سؤالين بس، وبعدها أحسب لك كم باقي وكم تقدر تصرف كل يوم.")
                    .font(Theme.body(15)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                CardBox {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("كم دخلك بالشهر؟ (ر.ق)").font(Theme.body(14, .medium)).foregroundStyle(Theme.muted)
                        TextField("16000", text: $income)
                            .keyboardType(.decimalPad).font(Theme.head(30, .bold)).multilineTextAlignment(.center)
                            .environment(\.layoutDirection, .leftToRight)
                        Divider()
                        Stepper(value: $payday, in: 1...31) {
                            Text("يوم الراتب: \(Fmt.ltr(String(payday)))").font(Theme.body(15, .medium))
                        }
                        if !error.isEmpty { Text(error).font(Theme.body(13)).foregroundStyle(Theme.red) }
                    }
                }
                PrimaryButton(title: "ابدأ") {
                    guard let v = income.asAmount, v > 0 else { error = "اكتب دخلك الشهري."; return }
                    store.update { $0.settings = Settings(income: v, payday: payday) }
                    store.showGuide = true
                }
                Label("صرفك وحساباتك تنحفظ في جوالك بس، وما تطلع لأي مكان.", systemImage: "lock.fill")
                    .font(Theme.body(13)).foregroundStyle(Theme.muted)
            }
            .padding(20)
        }
        .background(Theme.bg)
    }
}

struct HomeView: View {
    @Environment(Store.self) private var store
    @State private var showSettings = false
    @State private var detail: String?

    var body: some View {
        let s = store.summary
        ZStack(alignment: .bottomTrailing) {
            ScrollView {
                VStack(spacing: 12) {
                    topChips(s)
                    CardPicker()
                    if let c = selected, c.kind == .credit {
                        CreditCardHero(card: c)
                    } else {
                        hero(s)
                        if selected == nil { todayCard(s) }
                    }
                    if s.canToday < 0 && s.remaining >= 0 {
                        Label("صرفت اليوم أكثر من حصتك بـ \(Fmt.ltr(Fmt.money(-s.canToday))) ر.ق، فحصة الأيام الجاية بتقل شوي.",
                              systemImage: "exclamationmark.triangle.fill")
                            .font(Theme.body(13, .medium)).foregroundStyle(Theme.red)
                            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.redSoft, in: RoundedRectangle(cornerRadius: 14))
                    }
                    if let b = store.data.lastBalance {
                        CardBox {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("رصيدك بالبنك (من آخر رسالة)").font(Theme.body(13)).foregroundStyle(Theme.muted)
                                    Text("\(Fmt.ltr(Fmt.money(b.amount))) ر.ق").font(Theme.head(18, .bold)).foregroundStyle(Theme.ink)
                                }
                                Spacer()
                                Text(Fmt.day(b.date)).font(Theme.body(12)).foregroundStyle(Theme.muted)
                            }
                        }
                    }
                    if selected == nil { CharityCard() }
                    SectionTitle(text: "آخر الصرف")
                    CardBox(padding: 12) {
                        if store.data.tx.isEmpty {
                            Text("ما فيه صرف للحين.\nاضغط + أو خل رسائل البنك تضيفه بروحها.")
                                .font(Theme.body(14)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity).padding(.vertical, 18)
                        } else {
                            VStack(spacing: 0) {
                                let recent = Array(store.data.tx.filter { selected == nil || $0.cardId == selected?.id }.prefix(5))
                                ForEach(recent) { t in
                                    Button { detail = t.id } label: { TxRow(tx: t) }.buttonStyle(.plain)
                                    if t.id != recent.last?.id { Divider() }
                                }
                            }
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 90)
            }
            .background(Theme.bg)
            AddFab()
        }
        .navigationTitle("هلا")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { store.showGuide = true } label: { Image(systemName: "bolt.fill").foregroundStyle(Theme.gold) }
                    .accessibilityLabel("التسجيل التلقائي")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { showSettings = true } label: { Image(systemName: "gearshape.fill").foregroundStyle(Theme.ink) }
                    .accessibilityLabel("الإعدادات")
            }
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(item: Binding(get: { detail.map { IdBox(id: $0) } }, set: { detail = $0?.id })) { TxDetailSheet(txId: $0.id) }
    }

    private var selected: Card? { store.data.cards.first { $0.id == store.selectedCard } }

    private func topChips(_ s: Summary) -> some View {
        let streak = Logic.noSpendStreak(store.data)
        return HStack(spacing: 8) {
            Text("باقي \(Fmt.days(s.period.daysLeft)) على الراتب")
                .font(Theme.body(13, .semibold)).foregroundStyle(Theme.gold)
                .padding(.horizontal, 12).padding(.vertical, 6).background(Theme.goldSoft, in: Capsule())
            if streak >= 1 {
                Label("\(Fmt.days(streak)) بدون صرف", systemImage: "flame.fill")
                    .font(Theme.body(13, .semibold)).foregroundStyle(Theme.red)
                    .padding(.horizontal, 12).padding(.vertical, 6).background(Theme.redSoft, in: Capsule())
            }
            Spacer(minLength: 0)
        }
    }

    private func hero(_ s: Summary) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(s.remaining < 0 ? "تجاوزت ميزانية الشهر بـ" : "الباقي لهالشهر").font(Theme.body(14)).opacity(0.85)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Fmt.ltr(Fmt.money(abs(s.remaining)))).font(Theme.head(44, .heavy)).minimumScaleFactor(0.6).lineLimit(1)
                Text("ر.ق").font(Theme.body(16, .semibold)).opacity(0.85)
            }
            ProgressView(value: s.monthProgress).tint(Theme.onNavy).scaleEffect(x: 1, y: 1.6)
            HStack {
                Text("صرفت \(Fmt.ltr(Fmt.money(s.spent))) من \(Fmt.ltr(Fmt.money(s.total)))")
                Spacer()
                Text("وفّرت \(Fmt.ltr(Fmt.money(s.saved)))")
            }
            .font(Theme.body(12)).opacity(0.9)
        }
        .foregroundStyle(Theme.onNavy)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(s.remaining < 0 ? Theme.red : Theme.navy, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func todayCard(_ s: Summary) -> some View {
        CardBox {
            HStack(spacing: 16) {
                RingView(progress: s.todayProgress, lineWidth: 8).frame(width: 66, height: 66)
                VStack(alignment: .leading, spacing: 2) {
                    Text("تقدر تصرف اليوم").font(Theme.body(13)).foregroundStyle(Theme.muted)
                    Text("\(Fmt.ltr(Fmt.money(max(0, s.canToday)))) ر.ق").font(Theme.head(24, .heavy))
                        .foregroundStyle(s.canToday < 0 ? Theme.red : Theme.gold)
                    Text("صرفت اليوم \(Fmt.ltr(Fmt.money(s.spentToday))) ر.ق").font(Theme.body(12)).foregroundStyle(Theme.muted)
                }
                Spacer()
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct AddFab: View {
    @Environment(Store.self) private var store
    var body: some View {
        Button { store.showAdd = true } label: {
            Image(systemName: "plus").font(.system(size: 24, weight: .bold)).foregroundStyle(Theme.onNavy)
                .frame(width: 58, height: 58)
                .background(Theme.navy, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: .black.opacity(0.2), radius: 10, y: 5)
        }
        .accessibilityLabel("أضف صرف")
        .padding(.horizontal, 18)
        .padding(.bottom, 12)
    }
}
