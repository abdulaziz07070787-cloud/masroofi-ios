import SwiftUI
import Observation

@MainActor
@Observable
final class Store {
    var data: AppData
    var toast: Toast?
    var showAdd = false
    var showGuide = false
    var selectedCard: String? = nil   // nil = كل الحسابات

    struct Toast: Identifiable, Equatable {
        let id = UUID()
        var text: String
        var txId: String? = nil
    }

    init() { data = DataFile.load() }

    var summary: Summary { Logic.summary(data, cardId: selectedCard) }
    var isSetUp: Bool { data.settings.income > 0 }

    /// الاختصارات تكتب في الملف وهي بالخلفية؛ نقرأه من جديد لما يرجع التطبيق.
    func reload() {
        data = DataFile.load()
        var msg: String?
        if data.prefs.autoSave > 0 { update { msg = Ledger.applyAutoSave(&$0) } }
        if let msg { show(msg) }
        Notifier.reschedule(data)
        if UserDefaults(suiteName: DataFile.appGroup)?.bool(forKey: "openAdd") == true {
            UserDefaults(suiteName: DataFile.appGroup)?.set(false, forKey: "openAdd")
            showAdd = true
        }
    }

    func update(_ f: (inout AppData) -> Void) {
        var d = DataFile.load()   // آخر نسخة، لو اختصار كتب شي قبل شوي
        f(&d)
        DataFile.save(d)
        data = d
        Notifier.reschedule(d)
    }

    /// بعد أي صرف: تنبيه الميزانية لو عدّى ٨٠٪ أو ١٠٠٪.
    func checkBudget(_ cat: String) {
        var alert: String?
        update { alert = Ledger.budgetAlert(for: cat, in: &$0) }
        if let alert { show(alert); Notifier.post("تنبيه الميزانية", alert) }
    }

    func show(_ text: String, tx: String? = nil) {
        withAnimation(.snappy) { toast = Toast(text: text, txId: tx) }
        let id = toast?.id
        Task { try? await Task.sleep(for: .seconds(tx == nil ? 2.5 : 5))
            if toast?.id == id { withAnimation(.snappy) { toast = nil } } }
    }

    func addSMS(_ text: String, src: String) -> Ledger.Result {
        var result = Ledger.Result.failed("empty")
        update { result = Ledger.addSMS(text, src: src, into: &$0) }
        switch result {
        case .added(let t), .merged(let t):
            if t.kind == .out { checkBudget(t.cat) }
            show("انضاف من رسالة البنك: \(t.merchant.isEmpty ? Categories.byId(t.cat).name : t.merchant) \(Fmt.ltr(Fmt.money(t.amount))) ر.ق", tx: t.id)
        case .duplicate: show("هالرسالة مضافة من قبل")
        case .failed: break
        }
        return result
    }

    // بيانات تجريبية للصور (أرقام وهمية)
    static func demoData(now: Date = .now) -> AppData {
        var d = AppData()
        d.settings = Settings(income: 16000, payday: Logic.cal.component(.day, from: now.addingTimeInterval(-6 * 86_400)))
        let h: (Double) -> Date = { now.addingTimeInterval(-$0 * 3600) }
        let items: [(Kind, String, Double, String, Double, String)] = [
            (.out, "Talabat", 48.5, "delivery", 1.5, "sms"),
            (.out, "Woqod", 71.5, "fuel", 4.8, "sms"),
            (.out, "Karak House", 6, "coffee", 7, "applepay+sms"),
            (.out, "Monoprix", 30.5, "shopping", 26, "sms"),
            (.out, "Ooredoo", 284.8, "bills", 30, "sms"),
            (.out, "Al Meera", 212, "shopping", 52, "sms"),
            (.out, "Starbucks", 24, "coffee", 75, "applepay"),
            (.out, "Burger Boutique", 96, "food", 80, "sms"),
            (.out, "Kahramaa", 420, "bills", 100, "sms"),
            (.out, "سحب صراف", 1000, "cash", 120, "sms"),
            (.in, "", 300, "income", 60, "sms"),
        ]
        for (k, m, a, c, hrs, src) in items {
            d.tx.append(Tx(kind: k, sub: c == "cash" ? "atm" : "purchase", amount: a, merchant: m, date: h(hrs), src: src, cat: c))
        }
        d.tx.sort { $0.date > $1.date }
        d.goals = [Goal(name: "آيفون جديد", target: 4000, symbol: "iphone", saved: 1650),
                   Goal(name: "سفرة الصيف", target: 6000, symbol: "airplane", saved: 900)]
        d.saves = [SaveMove(goalId: d.goals[0].id, amount: 600, date: h(20)), SaveMove(goalId: d.goals[1].id, amount: 350, date: h(40))]
        d.lastBalance = Balance(amount: 12345.67, date: h(1.5))
        d.cards = [Card(name: "الحساب الجاري", kind: .debit, last: "1"),
                   Card(name: "فيزا الائتمانية", kind: .credit, last: "23", limit: 10000, dueDay: 15)]
        for i in d.tx.indices { d.tx[i].cardId = d.tx[i].cat == "coffee" ? d.cards[1].id : d.cards[0].id }
        d.tx.append(Tx(kind: .out, amount: 10, merchant: "قطر الخيرية", date: h(30), src: "manual", cat: "charity", cardId: d.cards[0].id))
        d.tx.sort { $0.date > $1.date }
        d.budgets = ["delivery": 60, "food": 600, "coffee": 150]
        d.prefs.guideSeen = true
        d.prefs.dailyGive = 1
        return d
    }
}
