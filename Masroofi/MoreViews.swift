import SwiftUI
import LocalAuthentication

// MARK: شرح التسجيل التلقائي (يطلع أول مرة، ومن زر ⚡)

struct AutomationGuideView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    private struct Step: Identifiable { let id: Int; let icon: String; let text: String }

    private let smsSteps: [Step] = [
        .init(id: 1, icon: "square.stack.3d.up.fill", text: "افتح تطبيق «الاختصارات»، وتحت اختر «المكتبة»."),
        .init(id: 2, icon: "clock.badge.checkmark", text: "اضغط «التحكم التلقائي»، وبعدها زر + اللي تحت."),
        .init(id: 3, icon: "hand.tap", text: "فوق اضغط الزر الأزرق «التحكم التلقائي»، واختر «رسالة» من قسم التواصل."),
        .init(id: 4, icon: "textformat", text: "غيّر «المرسل» إلى «رسالة»، واختر «تحتوي على» واكتب: QAR"),
        .init(id: 5, icon: "plus.magnifyingglass", text: "ابحث عن «سجّل رسالة البنك» وأضفه، ولـ«نص الرسالة» اختر «إدخال الاختصار»."),
        .init(id: 6, icon: "bolt.fill", text: "اضغط السهم جنب المحفّز: خل «التحكم التلقائي» شغّال و«التأكيد قبل التشغيل» طافي."),
    ]

    private let payStep = "سوّ أتمتة ثانية بنفس الطريقة لكن اختر «المعاملة» (Apple Pay)، وأضف «سجّل عملية Apple Pay»، ووصّل له المبلغ والتاجر والبطاقة."

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Image(systemName: "bolt.circle.fill").font(.system(size: 44)).foregroundStyle(Theme.gold)
                        Text("خل الصرف ينسجّل بروحه").font(Theme.head(22, .heavy)).foregroundStyle(Theme.ink)
                        Text("مرة وحدة بس، وبعدها كل رسالة من البنك تنضاف حتى والجوال مقفول، ويطلع لك إشعار صغير.")
                            .font(Theme.body(14)).foregroundStyle(Theme.muted)
                    }
                    status
                    SectionTitle(text: "رسائل البنك")
                    CardBox {
                        VStack(alignment: .leading, spacing: 14) {
                            ForEach(smsSteps) { s in
                                HStack(alignment: .top, spacing: 12) {
                                    Text(Fmt.ltr(String(s.id))).font(Theme.head(14, .bold)).foregroundStyle(Theme.onNavy)
                                        .frame(width: 28, height: 28).background(Theme.navy, in: Circle())
                                    VStack(alignment: .leading, spacing: 2) {
                                        Image(systemName: s.icon).foregroundStyle(Theme.gold)
                                        Text(s.text).font(Theme.body(14)).foregroundStyle(Theme.ink)
                                    }
                                }
                            }
                        }
                    }
                    SectionTitle(text: "الدفع بـ Apple Pay (اختياري)")
                    CardBox {
                        Label(payStep, systemImage: "wallet.pass.fill").font(Theme.body(14)).foregroundStyle(Theme.ink)
                    }
                    PrimaryButton(title: "افتح الاختصارات") {
                        if let u = URL(string: "shortcuts://") { openURL(u) }
                    }
                    Button("تمام، فهمت") { done() }
                        .font(Theme.body(15, .semibold)).foregroundStyle(Theme.navy).frame(maxWidth: .infinity)
                }
                .padding(16)
            }
            .background(Theme.bg)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("إغلاق") { done() } } }
        }
    }

    /// يوري إذا فيه رسائل وصلت بروحها.
    private var status: some View {
        let last = store.data.tx.filter { $0.src == "sms" || $0.src.hasPrefix("applepay") }.map(\.date).max()
        return Label(last.map { "التسجيل التلقائي شغّال ✓ آخر عملية: \(Fmt.day($0)) \(Fmt.time($0))" }
                     ?? "للحين ما وصلت ولا رسالة بروحها",
                     systemImage: last == nil ? "exclamationmark.circle" : "checkmark.seal.fill")
            .font(Theme.body(13, .semibold))
            .foregroundStyle(last == nil ? Theme.muted : Theme.green)
            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
    }

    private func done() {
        if !store.data.prefs.guideSeen { store.update { $0.prefs.guideSeen = true } }
        dismiss()
    }
}

// MARK: اختيار الحساب أو البطاقة في الرئيسية

struct CardPicker: View {
    @Environment(Store.self) private var store
    var body: some View {
        @Bindable var store = store
        if !store.data.cards.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    chip(title: "كل الحسابات", icon: "square.stack.fill", id: nil)
                    ForEach(store.data.cards) { c in
                        chip(title: c.name, icon: c.kind == .credit ? "creditcard.fill" : "building.columns.fill", id: c.id)
                    }
                }
            }
        }
    }

    private func chip(title: String, icon: String, id: String?) -> some View {
        let on = store.selectedCard == id
        return Button { withAnimation(.snappy) { store.selectedCard = id } } label: {
            Label(title, systemImage: icon).font(Theme.body(13, .semibold)).lineLimit(1)
                .padding(.horizontal, 12).padding(.vertical, 8)
                .foregroundStyle(on ? Theme.onNavy : Theme.ink)
                .background(on ? Theme.navy : Theme.card, in: Capsule())
                .overlay(Capsule().stroke(Theme.line))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// بطاقة الائتمان: المستخدم من الحد وموعد السداد.
struct CreditCardHero: View {
    @Environment(Store.self) private var store
    var card: Card
    var body: some View {
        let used = Logic.creditUsed(store.data, card: card)
        let limit = card.limit ?? 0
        VStack(alignment: .leading, spacing: 8) {
            Label(card.name, systemImage: "creditcard.fill").font(Theme.body(14)).opacity(0.85)
            Text("صرفت فيها هالشهر").font(Theme.body(13)).opacity(0.8)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Fmt.ltr(Fmt.money(used))).font(Theme.head(40, .heavy)).minimumScaleFactor(0.6).lineLimit(1)
                Text("ر.ق").font(Theme.body(16, .semibold)).opacity(0.85)
            }
            if limit > 0 {
                let owed = Logic.creditOutstanding(card) ?? used
                let avail = card.available ?? max(0, limit - used)
                ProgressView(value: min(1, owed / limit)).tint(Theme.onNavy).scaleEffect(x: 1, y: 1.6)
                HStack {
                    Text("المتاح \(Fmt.ltr(Fmt.money(avail))) من \(Fmt.ltr(Fmt.money(limit)))")
                    Spacer()
                    if let due = card.dueDay { Text("السداد يوم \(Fmt.ltr(String(due)))") }
                }
                .font(Theme.body(12)).opacity(0.9)
            }
        }
        .foregroundStyle(Theme.onNavy)
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [Theme.navy, Color(red: 0.36, green: 0.27, blue: 0.08)], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

// MARK: الصدقة اليومية

struct CharityCard: View {
    @Environment(Store.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var confirm = false

    var body: some View {
        let s = store.summary
        let given = s.txs.filter { $0.cat == "charity" }.reduce(0) { $0 + $1.amount }
        let daily = store.data.prefs.dailyGive
        CardBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: "heart.fill").foregroundStyle(Theme.green)
                        .frame(width: 34, height: 34).background(Theme.green.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("صدقتك هالشهر").font(Theme.body(13)).foregroundStyle(Theme.muted)
                        Text("\(Fmt.ltr(Fmt.money(given))) ر.ق").font(Theme.head(18, .bold)).foregroundStyle(Theme.ink)
                    }
                    Spacer()
                    if daily > 0 {
                        Text("يوميًا \(Fmt.ltr(Fmt.money(daily)))").font(Theme.body(12, .semibold)).foregroundStyle(Theme.green)
                            .padding(.horizontal, 10).padding(.vertical, 4).background(Theme.green.opacity(0.12), in: Capsule())
                    }
                }
                HStack(spacing: 8) {
                    Button { if let u = URL(string: "https://www.qcharity.org") { openURL(u) } } label: {
                        Label("تبرّع عبر قطر الخيرية", systemImage: "arrow.up.forward.app")
                            .font(Theme.body(13, .semibold)).frame(maxWidth: .infinity).padding(.vertical, 10)
                            .foregroundStyle(.white).background(Theme.green, in: RoundedRectangle(cornerRadius: 12))
                    }
                    Button { confirm = true } label: {
                        Text("سجّلت تبرّع").font(Theme.body(13, .semibold)).padding(.vertical, 10).padding(.horizontal, 12)
                            .foregroundStyle(Theme.green).overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.green))
                    }
                }
                .buttonStyle(.plain)
                Text("التبرّع يصير في موقع قطر الخيرية نفسه؛ مصروفي ما يستلم ولا يحوّل أي فلوس.")
                    .font(Theme.body(11)).foregroundStyle(Theme.muted)
            }
        }
        .confirmationDialog("كم تبرّعت؟", isPresented: $confirm, titleVisibility: .visible) {
            ForEach([1.0, 5, 10, 50, 100], id: \.self) { v in
                Button("\(Fmt.money(v)) ر.ق") { add(v) }
            }
        }
    }

    private func add(_ v: Double) {
        store.update { d in
            let t = Ledger.make(kind: .out, sub: "purchase", amount: v, merchant: "صدقة", date: .now, src: "manual", cat: "charity", data: d)
            Ledger.insert(t, into: &d)
        }
        store.show("تقبّل الله 🤍 سجّلت \(Fmt.money(v)) ر.ق صدقة")
    }
}

// MARK: البطاقات (الإعدادات)

struct CardSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let card: Card?
    @State private var name = ""
    @State private var kind: CardKind = .debit
    @State private var last = ""
    @State private var limit = ""
    @State private var dueDay = 15
    @State private var error = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("اسم البطاقة، مثل: الحساب الجاري", text: $name)
                    Picker("النوع", selection: $kind) {
                        Text("خصم / حساب").tag(CardKind.debit)
                        Text("ائتمانية (فيزا)").tag(CardKind.credit)
                    }
                    TextField("آخر الأرقام مثل ما تجي في رسالة البنك (مثلًا 1 أو 23)", text: $last).keyboardType(.numberPad)
                } footer: {
                    Text("في رسالة QIB تجي مثل «بطاقة ***1»؛ اكتب الرقم اللي بعد النجوم. ما نحتاج رقم البطاقة كامل أبد.")
                }
                if kind == .credit {
                    Section("بطاقة الائتمان") {
                        TextField("الحد الائتماني (ر.ق)", text: $limit).keyboardType(.decimalPad)
                        Stepper("يوم السداد: \(Fmt.ltr(String(dueDay)))", value: $dueDay, in: 1...31)
                    }
                }
                if !error.isEmpty { Text(error).foregroundStyle(Theme.red) }
                if let c = card {
                    Button("حذف البطاقة", role: .destructive) {
                        store.update { d in
                            d.cards.removeAll { $0.id == c.id }
                            for i in d.tx.indices where d.tx[i].cardId == c.id { d.tx[i].cardId = nil }
                        }
                        if store.selectedCard == c.id { store.selectedCard = nil }
                        dismiss()
                    }
                }
            }
            .font(Theme.body(15))
            .navigationTitle(card == nil ? "بطاقة جديدة" : "البطاقة").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("حفظ") { save() } }
            }
            .onAppear {
                guard let c = card else { return }
                name = c.name; kind = c.kind; last = c.last
                limit = c.limit.map { Fmt.money($0).replacingOccurrences(of: ",", with: "") } ?? ""
                dueDay = c.dueDay ?? 15
            }
        }
    }

    private func save() {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { error = "اكتب اسم البطاقة."; return }
        let digits = last.filter(\.isNumber)
        var c = card ?? Card(name: n)
        c.name = n; c.kind = kind; c.last = String(digits.suffix(4))
        c.limit = kind == .credit ? limit.asAmount : nil
        c.dueDay = kind == .credit ? dueDay : nil
        store.update { d in
            if let i = d.cards.firstIndex(where: { $0.id == c.id }) { d.cards[i] = c } else { d.cards.append(c) }
        }
        dismiss()
    }
}

// MARK: الميزانيات

struct BudgetsSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var values: [String: String] = [:]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(Categories.spend.filter { $0.id != "cardpay" }) { c in
                        HStack {
                            CategoryIcon(cat: c, size: 30)
                            Text(c.name)
                            Spacer()
                            TextField("بدون", text: Binding(get: { values[c.id] ?? "" }, set: { values[c.id] = $0 }))
                                .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 90)
                        }
                    }
                } footer: {
                    Text("ينبّهك التطبيق لما توصل ٨٠٪ من ميزانية أي تصنيف، ولما تخلص.")
                }
            }
            .font(Theme.body(15))
            .navigationTitle("ميزانية كل تصنيف").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") {
                        store.update { d in
                            d.budgets = [:]
                            for (k, v) in values { if let a = v.asAmount, a > 0 { d.budgets[k] = a } }
                        }
                        dismiss()
                    }
                }
            }
            .onAppear {
                values = store.data.budgets.mapValues { Fmt.money($0).replacingOccurrences(of: ",", with: "") }
            }
        }
    }
}

// MARK: قفل Face ID

struct LockView: View {
    var unlock: () -> Void
    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "lock.fill").font(.system(size: 42)).foregroundStyle(Theme.onNavy)
            Text("مصروفي مقفول").font(Theme.head(22, .heavy)).foregroundStyle(Theme.onNavy)
            Button { unlock() } label: {
                Label("افتح بـ Face ID", systemImage: "faceid").font(Theme.body(16, .semibold))
                    .padding(.horizontal, 22).padding(.vertical, 12)
                    .foregroundStyle(Theme.navy).background(Theme.onNavy, in: Capsule())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.navy.ignoresSafeArea())
    }
}

enum BioLock {
    static func authenticate(_ done: @escaping (Bool) -> Void) {
        let ctx = LAContext()
        var err: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &err) else { done(true); return }
        ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "افتح مصروفي") { ok, _ in
            DispatchQueue.main.async { done(ok) }
        }
    }
}
