import SwiftUI

struct GoalsView: View {
    @Environment(Store.self) private var store
    @State private var editing: Goal?
    @State private var newGoal = false
    @State private var putInto: IdBox?

    var body: some View {
        let goals = store.data.goals
        ScrollView {
            VStack(spacing: 12) {
                Text("المجموع \(Fmt.ltr(Fmt.money(goals.reduce(0) { $0 + $1.saved }))) ر.ق")
                    .font(Theme.body(13, .semibold)).foregroundStyle(Theme.gold)
                    .padding(.horizontal, 12).padding(.vertical, 6).background(Theme.goldSoft, in: Capsule())
                    .frame(maxWidth: .infinity, alignment: .leading)
                if goals.isEmpty {
                    CardBox {
                        Text("ما عندك هدف للحين.\nسوّ هدف (جوال، سفرة، احتياطي) وحط فيه أول مبلغ.")
                            .font(Theme.body(14)).foregroundStyle(Theme.muted).multilineTextAlignment(.center).frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                }
                ForEach(goals) { g in
                    Button { editing = g } label: { goalCard(g) }.buttonStyle(.plain)
                }
                if !goals.isEmpty { PrimaryButton(title: "حط فلوس في هدف") { putInto = IdBox(id: goals[0].id) } }
                Button { newGoal = true } label: {
                    Text("هدف جديد").font(Theme.body(15, .semibold)).foregroundStyle(Theme.navy)
                        .frame(maxWidth: .infinity).padding(.vertical, 13)
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.navy, lineWidth: 1.5))
                }
                Text("اللي تحطه في هدف ينخصم من «الباقي» لهالشهر.").font(Theme.body(12)).foregroundStyle(Theme.muted)
            }
            .padding(16)
        }
        .background(Theme.bg)
        .navigationTitle("التوفير")
        .sheet(isPresented: $newGoal) { GoalSheet(goal: nil) }
        .sheet(item: $editing) { GoalSheet(goal: $0) }
        .sheet(item: $putInto) { PutSheet(goalId: $0.id, take: false) }
    }

    private func goalCard(_ g: Goal) -> some View {
        let pct = g.target > 0 ? min(1, g.saved / g.target) : 0
        return CardBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: g.symbol ?? Categories.symbol(forEmoji: g.emoji)).foregroundStyle(Theme.gold)
                        .frame(width: 34, height: 34).background(Theme.goldSoft, in: RoundedRectangle(cornerRadius: 10))
                    Text(g.name).font(Theme.head(16, .bold)).foregroundStyle(Theme.ink)
                    Spacer()
                    Text(Fmt.ltr("\(Int(pct * 100))%")).font(Theme.body(13, .semibold)).foregroundStyle(Theme.muted)
                }
                ProgressView(value: pct).tint(Theme.gold).scaleEffect(x: 1, y: 2)
                HStack {
                    Text("\(Fmt.ltr(Fmt.money(g.saved))) من \(Fmt.ltr(Fmt.money(g.target))) ر.ق")
                    Spacer()
                    Text(pct >= 1 ? "وصلت!" : "باقي \(Fmt.ltr(Fmt.money(g.target - g.saved)))")
                }
                .font(Theme.body(12)).foregroundStyle(Theme.muted)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct GoalSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let goal: Goal?
    @State private var name = ""
    @State private var target = ""
    @State private var symbol = "iphone"
    @State private var error = ""
    @State private var put: (Bool)? = nil
    @State private var confirmDelete = false

    private var putBinding: Binding<IdBox?> {
        Binding(get: { put.map { IdBox(id: $0 ? "take" : "put") } },
                set: { box in put = box.map { $0.id == "take" } })
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("اسم الهدف، مثلًا: آيفون جديد", text: $name).font(Theme.body(16)).padding(12)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
            TextField("كم تبي توفّر؟ (ر.ق)", text: $target).keyboardType(.decimalPad).font(Theme.body(16)).padding(12)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
            symbolGrid
        }
    }

    private var symbolGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 10) {
            ForEach(Categories.goalSymbols, id: \.self) { s in
                let on = symbol == s
                Button { symbol = s } label: {
                    Image(systemName: s).font(.system(size: 18)).frame(width: 48, height: 44)
                        .foregroundStyle(on ? Theme.onNavy : Theme.ink)
                        .background(on ? Theme.navy : Theme.card, in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func save() {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { error = "اكتب اسم الهدف."; return }
        guard let t = target.asAmount, t > 0 else { error = "اكتب المبلغ."; return }
        let n = name, sym = symbol, existing = goal
        store.update { d in
            if let g = existing, let i = d.goals.firstIndex(where: { $0.id == g.id }) {
                d.goals[i].name = n; d.goals[i].target = t; d.goals[i].symbol = sym
            } else {
                d.goals.append(Goal(name: n, target: t, symbol: sym))
            }
        }
        dismiss()
    }

    @ViewBuilder private var existingActions: some View {
        if let g = goal {
            HStack {
                Button("+ حط فيه فلوس") { put = false }.buttonStyle(.bordered)
                Button("سحبت منه") { put = true }.buttonStyle(.bordered)
            }
            .font(Theme.body(14, .semibold)).frame(maxWidth: .infinity)
            Button("حذف الهدف", role: .destructive) { confirmDelete = true }
                .frame(maxWidth: .infinity)
                .confirmationDialog("تحذف الهدف؟ المبلغ اللي فيه يرجع للباقي.", isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button("حذف", role: .destructive) { delete(g) }
                }
        }
    }

    private func delete(_ g: Goal) {
        store.update { d in
            d.saves.removeAll { $0.goalId == g.id }
            d.goals.removeAll { $0.id == g.id }
        }
        dismiss()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    fields
                    if !error.isEmpty { Text(error).font(Theme.body(13)).foregroundStyle(Theme.red) }
                    PrimaryButton(title: goal == nil ? "سوّ الهدف" : "حفظ") { save() }
                    existingActions
                }
                .padding(16)
            }
            .background(Theme.bg)
            .navigationTitle(goal == nil ? "هدف جديد" : "الهدف")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("إغلاق") { dismiss() } } }
            .onAppear(perform: load)
            .sheet(item: putBinding) { box in
                if let g = goal { PutSheet(goalId: g.id, take: box.id == "take") }
            }
        }
    }

    private func load() {
        guard let g = goal else { return }
        name = g.name
        target = Fmt.money(g.target).replacingOccurrences(of: ",", with: "")
        symbol = g.symbol ?? Categories.symbol(forEmoji: g.emoji)
    }
}

struct PutSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var goalId: String
    let take: Bool
    @State private var amount = ""
    @State private var error = ""

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Picker("الهدف", selection: $goalId) {
                    ForEach(store.data.goals) { g in Text(g.name).tag(g.id) }
                }
                .pickerStyle(.menu)
                TextField("0", text: $amount).keyboardType(.decimalPad).font(Theme.head(36, .heavy))
                    .multilineTextAlignment(.center).environment(\.layoutDirection, .leftToRight)
                    .padding(.vertical, 8).background(Theme.card, in: RoundedRectangle(cornerRadius: 16))
                if !error.isEmpty { Text(error).font(Theme.body(13)).foregroundStyle(Theme.red) }
                PrimaryButton(title: take ? "سجّل السحب" : "حطها") {
                    guard let v = amount.asAmount, v > 0, let g = store.data.goals.first(where: { $0.id == goalId }) else { error = "اكتب المبلغ."; return }
                    if take && v > g.saved { error = "اللي في الهدف \(Fmt.money(g.saved)) بس."; return }
                    let amt = take ? -v : v
                    store.update { d in
                        if let i = d.goals.firstIndex(where: { $0.id == goalId }) { d.goals[i].saved += amt }
                        d.saves.append(SaveMove(goalId: goalId, amount: amt))
                    }
                    store.show(take ? "سجّلت سحب \(Fmt.money(v)) من «\(g.name)»" : "حطيت \(Fmt.money(v)) ر.ق في «\(g.name)»")
                    dismiss()
                }
                Spacer()
            }
            .padding(16)
            .background(Theme.bg)
            .navigationTitle(take ? "سحبت من الهدف" : "حط فلوس في هدف").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } } }
        }
        .presentationDetents([.medium])
    }
}

struct ReportView: View {
    @Environment(Store.self) private var store

    var body: some View {
        let s = store.summary
        let cats = Logic.byCategory(s.txs)
        let top = cats.first?.id
        let prev = Logic.previous(s.period, payday: store.data.settings.payday)
        let elapsed = Date().timeIntervalSince(s.period.start)
        let prevSame = Logic.spent(in: prev, store.data, upTo: prev.start.addingTimeInterval(elapsed))
        ScrollView {
            VStack(spacing: 12) {
                CardBox {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("صرفت هالشهر").font(Theme.body(14)).foregroundStyle(Theme.muted)
                            Spacer()
                            Text("\(Fmt.ltr(Fmt.money(s.spent))) ر.ق").font(Theme.head(22, .heavy)).foregroundStyle(Theme.ink)
                        }
                        if cats.isEmpty {
                            Text("التقرير يبان أول ما تصرف.").font(Theme.body(14)).foregroundStyle(Theme.muted).padding(.vertical, 20)
                        } else {
                            // أعمدة مرسومة بـ SwiftUI: الاسم يمين، العمود، والمبلغ (أوضح بالعربي من محاور Charts)
                            VStack(spacing: 10) {
                                ForEach(cats, id: \.id) { c in
                                    let k = Categories.byId(c.id)
                                    let isTop = c.id == top
                                    HStack(spacing: 10) {
                                        Image(systemName: k.symbol).font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(isTop ? Theme.gold : k.color).frame(width: 18)
                                        Text(k.name).font(Theme.body(13, isTop ? .bold : .medium)).foregroundStyle(Theme.ink)
                                            .frame(width: 78, alignment: .leading).lineLimit(1)
                                        GeometryReader { g in
                                            Capsule().fill(isTop ? Theme.navy : Theme.line)
                                                .frame(width: max(6, g.size.width * CGFloat(c.total / max(1, cats[0].total))))
                                        }
                                        .frame(height: 12)
                                        Text(Fmt.ltr(Fmt.money(c.total.rounded()))).font(Theme.body(12, .semibold))
                                            .foregroundStyle(isTop ? Theme.gold : Theme.muted).frame(width: 52, alignment: .trailing)
                                    }
                                    .accessibilityElement(children: .combine)
                                }
                                if let t = top {
                                    Label("الأعلى هالشهر: \(Categories.byId(t).name)", systemImage: "crown.fill")
                                        .font(Theme.body(12, .semibold)).foregroundStyle(Theme.gold)
                                        .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 2)
                                }
                            }
                            .padding(.top, 4)
                        }
                    }
                }
                if prevSame > 0 {
                    let diff = (s.spent - prevSame) / prevSame * 100
                    Label(diff <= 0 ? "صرفت أقل من نفس الوقت بالشهر اللي قبل بـ \(Fmt.ltr("\(Int(-diff))%"))"
                                    : "صرفت أكثر من نفس الوقت بالشهر اللي قبل بـ \(Fmt.ltr("\(Int(diff))%"))",
                          systemImage: diff <= 0 ? "hand.thumbsup.fill" : "exclamationmark.triangle.fill")
                        .font(Theme.body(14, .semibold)).foregroundStyle(diff <= 0 ? Theme.gold : Theme.red)
                        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .background(diff <= 0 ? Theme.goldSoft : Theme.redSoft, in: RoundedRectangle(cornerRadius: 14))
                }
                if let m = Logic.topMerchant(s.txs) {
                    CardBox {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("أكثر محل صرفت فيه").font(Theme.body(13)).foregroundStyle(Theme.muted)
                                Text(m.name).font(Theme.head(16, .bold)).foregroundStyle(Theme.ink)
                            }
                            Spacer()
                            Text("\(Fmt.ltr(Fmt.money(m.total))) ر.ق · \(m.count) \(m.count == 1 ? "مرة" : "مرات")")
                                .font(Theme.body(14, .bold)).foregroundStyle(Theme.red)
                        }
                    }
                }
                budgetsSection
                recurringSection
                if !s.foreign.isEmpty {
                    Text("فيه \(s.foreign.count) عملية بعملة ثانية ما انحسبت. افتحها وحط مبلغها بالريال.")
                        .font(Theme.body(12)).foregroundStyle(Theme.muted)
                }
            }
            .padding(16)
        }
        .background(Theme.bg)
        .navigationTitle("التقرير")
        .sheet(isPresented: $showBudgets) { BudgetsSheet() }
    }

    @State private var showBudgets = false

    private var budgetsSection: some View {
        let rows = Logic.budgetStatus(store.data)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionTitle(text: "الميزانيات")
                Button(rows.isEmpty ? "حدّد ميزانية" : "تعديل") { showBudgets = true }
                    .font(Theme.body(13, .semibold)).foregroundStyle(Theme.navy)
            }
            if rows.isEmpty {
                Text("حط حد لكل تصنيف (مثلًا الطلبات ٥٠٠ ر.ق)، وأنبّهك قبل ما تخلص.").font(Theme.body(13)).foregroundStyle(Theme.muted)
            }
            ForEach(rows, id: \.cat) { r in
                let pct = r.spent / r.budget
                let k = Categories.byId(r.cat)
                CardBox(padding: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Label(k.name, systemImage: k.symbol).font(Theme.body(14, .semibold)).foregroundStyle(Theme.ink)
                            Spacer()
                            Text("\(Fmt.ltr(Fmt.money(r.spent))) من \(Fmt.ltr(Fmt.money(r.budget)))")
                                .font(Theme.body(12, .semibold)).foregroundStyle(pct >= 1 ? Theme.red : Theme.muted)
                        }
                        ProgressView(value: min(1, pct)).tint(pct >= 1 ? Theme.red : pct >= 0.8 ? Theme.gold : Theme.navy)
                    }
                }
            }
        }
    }

    private var recurringSection: some View {
        let rows = Logic.recurring(store.data)
        return Group {
            if !rows.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    SectionTitle(text: "فواتير واشتراكات تتكرر")
                    CardBox(padding: 12) {
                        VStack(spacing: 10) {
                            ForEach(rows) { r in
                                HStack {
                                    CategoryIcon(cat: Categories.byId(r.cat), size: 32)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(r.name).font(Theme.body(14, .semibold))
                                        Text("الجاية تقريبًا \(Fmt.shortDate(r.next))").font(Theme.body(12)).foregroundStyle(Theme.muted)
                                    }
                                    Spacer()
                                    Text("\(Fmt.ltr(Fmt.money(r.amount))) ر.ق").font(Theme.body(13, .bold))
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
