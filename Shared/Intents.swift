import AppIntents
import Foundation
import UserNotifications

// إجراءات الاختصارات: تشتغل بالخلفية بدون ما ينفتح التطبيق.

enum Notifier {
    static func post(_ title: String, _ body: String) {
        let c = UNMutableNotificationContent()
        c.title = title
        c.body = body
        c.sound = nil
        c.interruptionLevel = .passive
        let req = UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil)
        UNUserNotificationCenter.current().add(req)
    }

    /// ملخص أسبوعي (الجمعة ٨ المسا) وتذكير الصدقة اليومية (٨ المسا). ينعاد ترتيبهم كل ما تتغيّر البيانات.
    static func reschedule(_ d: AppData) {
        let c = UNUserNotificationCenter.current()
        c.removePendingNotificationRequests(withIdentifiers: ["weekly", "give"])
        if d.prefs.weeklySummary, let text = Logic.weeklyText(d) {
            let n = UNMutableNotificationContent(); n.title = "ملخص أسبوعك"; n.body = text
            var when = DateComponents(); when.weekday = 6; when.hour = 20
            c.add(UNNotificationRequest(identifier: "weekly", content: n, trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false)))
        }
        if d.prefs.dailyGive > 0 {
            let n = UNMutableNotificationContent(); n.title = "صدقة اليوم"
            n.body = "\(Fmt.money(d.prefs.dailyGive)) ريال اليوم صدقة؟ «ما نقص مال من صدقة»."
            var when = DateComponents(); when.hour = 20
            c.add(UNNotificationRequest(identifier: "give", content: n, trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: true)))
        }
    }

    static func describe(_ r: Ledger.Result) -> (title: String, body: String, ok: Bool) {
        switch r {
        case .added(let t), .merged(let t):
            let c = Categories.byId(t.cat)
            let what = t.kind == .in ? "دخل" : "صرف"
            let name = t.merchant.isEmpty ? c.name : t.merchant
            let s = Logic.summary(DataFile.load())
            return ("سجّلنا \(what) \(Fmt.money(t.amount)) \(Fmt.cur(t.currency))",
                    "\(name) · \(c.name) — الباقي \(Fmt.money(s.remaining)) ر.ق", true)
        case .duplicate:
            return ("مسجّلة من قبل", "هالعملية موجودة في مصروفي.", false)
        case .failed(let reason):
            return ("ما انسجّلت", BankParser.failMessages[reason] ?? "ما قدرت أقرأ الرسالة.", false)
        }
    }
}

struct LogBankMessageIntent: AppIntent {
    static let title: LocalizedStringResource = "سجّل رسالة البنك"
    static let description = IntentDescription("يقرأ رسالة البنك ويضيف الصرف في مصروفي بدون ما يفتح التطبيق.")
    static let openAppWhenRun = false

    @Parameter(title: "نص الرسالة")
    var message: String

    init() {}
    init(message: String) { self.message = message }

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        var alert: String?
        let r = DataFile.mutate { data -> Ledger.Result in
            let res = Ledger.addSMS(message, src: "sms", into: &data)
            if case .added(let t) = res, t.kind == .out { alert = Ledger.budgetAlert(for: t.cat, in: &data) }
            return res
        }
        if let alert { Notifier.post("تنبيه الميزانية", alert) }
        let d = Notifier.describe(r)
        // رمز التحقق والرسائل اللي مو صرف ما نزعجه فيها بإشعار
        if case .failed(let reason) = r, reason == "otp" || reason == "unknown" {
            return .result(value: d.body, dialog: "\(d.body)")
        }
        if case .duplicate = r { return .result(value: d.title, dialog: "\(d.title)") }
        Notifier.post(d.title, d.body)
        return .result(value: d.title, dialog: "\(d.title)")
    }
}

struct LogApplePayIntent: AppIntent {
    static let title: LocalizedStringResource = "سجّل عملية Apple Pay"
    static let description = IntentDescription("للأتمتة «المعاملة»: يسجّل المبلغ والمحل لحظة الدفع بـ Apple Pay.")
    static let openAppWhenRun = false

    @Parameter(title: "المبلغ") var amount: String
    @Parameter(title: "المحل") var merchant: String
    @Parameter(title: "البطاقة") var card: String?

    init() {}

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        var alert: String?
        let r = DataFile.mutate { data -> Ledger.Result in
            let res = Ledger.addApplePay(amountText: amount, merchant: merchant, card: card, into: &data)
            if case .added(let t) = res { alert = Ledger.budgetAlert(for: t.cat, in: &data) }
            return res
        }
        if let alert { Notifier.post("تنبيه الميزانية", alert) }
        let d = Notifier.describe(r)
        if d.ok { Notifier.post(d.title, d.body) }
        return .result(value: d.title, dialog: "\(d.title)")
    }
}

struct RemainingIntent: AppIntent {
    static let title: LocalizedStringResource = "كم باقي لي"
    static let description = IntentDescription("يقول لك الباقي لهالشهر وكم تقدر تصرف اليوم.")
    static let openAppWhenRun = false

    init() {}

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let data = DataFile.load()
        guard data.settings.income > 0 else {
            return .result(value: "", dialog: "افتح مصروفي أول مرة واكتب دخلك الشهري.")
        }
        let s = Logic.summary(data)
        let text = "باقي لك \(Fmt.money(s.remaining)) ريال لين الراتب بعد \(Fmt.days(s.period.daysLeft))، وتقدر تصرف اليوم \(Fmt.money(max(0, s.canToday))) ريال."
        return .result(value: text, dialog: "\(text)")
    }
}

/// يفتح التطبيق على شاشة «أضف صرف» (زر الويدجت وسيري).
struct OpenAddIntent: AppIntent {
    static let title: LocalizedStringResource = "أضف صرف"
    static let openAppWhenRun = true
    init() {}
    @MainActor
    func perform() async throws -> some IntentResult {
        UserDefaults(suiteName: DataFile.appGroup)?.set(true, forKey: "openAdd")
        return .result()
    }
}
