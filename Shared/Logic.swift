import Foundation

// الحسابات والتصنيف: نفس منطق logic.js في تطبيق الويب.

struct Period {
    var start: Date
    var end: Date
    var daysLeft: Int
}

struct Summary {
    var period: Period
    var txs: [Tx]
    var spent: Double
    var extraIn: Double
    var saved: Double
    var total: Double
    var remaining: Double
    var spentToday: Double
    var perDay: Double
    var canToday: Double
    var foreign: [Tx]

    /// نسبة الحلقة: كم باقي من حصة اليوم.
    var todayProgress: Double { perDay > 0 ? max(0, min(1, canToday / perDay)) : 0 }
    var monthProgress: Double { total > 0 ? max(0, min(1, (spent + saved) / total)) : 0 }
}

enum Logic {
    static var cal: Calendar = {
        var c = Calendar(identifier: .gregorian); c.timeZone = .current; return c
    }()

    private static func day(_ y: Int, _ m: Int, _ d: Int) -> Date {
        var comps = DateComponents(year: y, month: m, day: 1)
        let first = cal.date(from: comps)!
        let days = cal.range(of: .day, in: .month, for: first)!.count
        comps.day = min(d, days)
        return cal.date(from: comps)!
    }

    static func period(payday: Int, now: Date = .now) -> Period {
        let c = cal.dateComponents([.year, .month], from: now)
        var y = c.year!, m = c.month!
        var start = day(y, m, payday)
        if now < start { m -= 1; if m < 1 { m = 12; y -= 1 }; start = day(y, m, payday) }
        let sc = cal.dateComponents([.year, .month], from: start)
        var ny = sc.year!, nm = sc.month! + 1
        if nm > 12 { nm = 1; ny += 1 }
        let end = day(ny, nm, payday)
        let today = cal.startOfDay(for: now)
        let left = max(1, Int((end.timeIntervalSince(today) / 86_400).rounded()))
        return Period(start: start, end: end, daysLeft: left)
    }

    static func previous(_ p: Period, payday: Int) -> Period {
        period(payday: payday, now: p.start.addingTimeInterval(-86_400))
    }

    /// سداد بطاقة الائتمان مو صرف جديد (الصرف انحسب يوم الشراء)
    static func counts(_ t: Tx) -> Bool { t.currency == "QAR" && t.cat != "cardpay" }

    static func summary(_ data: AppData, now: Date = .now, cardId: String? = nil) -> Summary {
        let p = period(payday: data.settings.payday, now: now)
        let inP: (Date) -> Bool = { $0 >= p.start && $0 < p.end }
        let txs = data.tx.filter { inP($0.date) && (cardId == nil || $0.cardId == cardId) }.sorted { $0.date > $1.date }
        let qar = txs.filter { counts($0) }
        let spent = qar.filter { $0.kind == .out }.reduce(0) { $0 + $1.amount }
        // الراتب نفسه داخل «الدخل»، فما ننحسبه مرتين
        let extraIn = qar.filter { $0.kind == .in && $0.cat != "salary" }.reduce(0) { $0 + $1.amount }
        let saved = data.saves.filter { inP($0.date) }.reduce(0) { $0 + $1.amount }
        let total = data.settings.income + extraIn
        let remaining = total - spent - saved
        let spentToday = qar.filter { $0.kind == .out && cal.isDate($0.date, inSameDayAs: now) }.reduce(0) { $0 + $1.amount }
        let perDay = (remaining + spentToday) / Double(p.daysLeft)
        return Summary(period: p, txs: txs, spent: spent, extraIn: extraIn, saved: saved, total: total,
                       remaining: remaining, spentToday: spentToday, perDay: perDay,
                       canToday: perDay - spentToday,
                       foreign: txs.filter { $0.kind == .out && $0.currency != "QAR" })
    }

    static func byCategory(_ txs: [Tx]) -> [(id: String, total: Double)] {
        var m: [String: Double] = [:]
        for t in txs where t.kind == .out && counts(t) { m[t.cat, default: 0] += t.amount }
        return m.map { ($0.key, $0.value) }.sorted { $0.total > $1.total }
    }

    static func topMerchant(_ txs: [Tx]) -> (name: String, total: Double, count: Int)? {
        var m: [String: (String, Double, Int)] = [:]
        for t in txs where t.kind == .out && !t.merchant.isEmpty && t.currency == "QAR" && t.cat != "cash" {
            let k = normMerchant(t.merchant)
            let cur = m[k] ?? (t.merchant, 0, 0)
            m[k] = (cur.0, cur.1 + t.amount, cur.2 + 1)
        }
        return m.values.sorted { $0.1 > $1.1 }.first.map { ($0.0, $0.1, $0.2) }
    }

    static func spent(in p: Period, _ data: AppData, upTo: Date? = nil) -> Double {
        let end = upTo ?? p.end
        return data.tx.filter { $0.date >= p.start && $0.date < end && $0.kind == .out && $0.currency == "QAR" }
            .reduce(0) { $0 + $1.amount }
    }

    // MARK: التصنيف

    private static let keywords: [(String, String)] = [
        ("charity", "qatar charity|qcharity|charity|zakat|sadaqa|قطر الخيرية|الخيرية|زكاة|صدقة|تبرع"),
        ("coffee", "starbucks|costa|tim hortons|caribou|% arabica|arabica|karak|coffee|cafe|café|كرك|قهوة|كافيه"),
        ("delivery", "talabat|snoonu|rafeeq|deliveroo|keeta|careem\\s?food|طلبات|سنونو|رفيق"),
        ("fuel", "woqod|petrol|fuel|gas station|وقود|محطة"),
        ("transport", "uber|careem(?!\\s?food)|karwa|metro|taxi|bolt|parking|كروة|مترو|مواقف"),
        ("bills", "ooredoo|vodafone|kahramaa|internet|telecom|insurance|rent|اوريدو|فودافون|كهرماء|إيجار|ايجار"),
        ("health", "pharma|pharmacy|clinic|hospital|medical|dental|صيدلية|مستشفى|عيادة"),
        ("fun", "netflix|spotify|shahid|osn|playstation|steam|cinema|novo|vox|apple\\.com|itunes|google\\s?play|سينما"),
        ("food", "restaurant|mcdonald|kfc|burger|pizza|shawarma|bakery|مطعم|شاورما"),
        ("shopping", "lulu|carrefour|monoprix|al ?meera|almeera|spar|grand ?mall|hypermarket|supermarket|regency|exprs|express|grocery|baqala|بقالة|تموينات|amazon|noon|shein|ikea|zara|h&m|centrepoint|mall|لولو|كارفور|الميرة|مول"),
    ]

    static func normMerchant(_ m: String) -> String {
        var s = m.lowercased()
        s = s.replacingOccurrences(of: "[^a-z0-9\\u0600-\\u06FF]+", with: " ", options: .regularExpression)
        s = s.replacingOccurrences(of: "\\b\\d+\\b", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        return s.trimmingCharacters(in: .whitespaces)
    }

    static func guessCategory(_ merchant: String, learned: [String: String] = [:], sub: String = "purchase") -> String {
        if sub == "atm" { return "cash" }
        let k = normMerchant(merchant)
        if !k.isEmpty, let c = learned[k] { return c }
        for (cat, pattern) in keywords where merchant.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil {
            return cat
        }
        return "other"
    }

    static func looksLikeSalary(_ amount: Double, _ date: Date, _ s: Settings) -> Bool {
        guard s.income > 0 else { return false }
        let p = period(payday: s.payday, now: date)
        let near = abs(date.timeIntervalSince(p.start)) <= 3 * 86_400 || abs(p.end.timeIntervalSince(date)) <= 3 * 86_400
        return near && amount >= s.income * 0.8 && amount <= s.income * 1.2
    }
}

// MARK: الميزانيات، السلسلة، المتكرر، البطاقات

extension Logic {
    static func periodKey(_ p: Period) -> String { String(Int(p.start.timeIntervalSince1970)) }

    /// كم صرفت من كل تصنيف هالفترة مقابل ميزانيته.
    static func budgetStatus(_ data: AppData, now: Date = .now) -> [(cat: String, spent: Double, budget: Double)] {
        let byCat = Dictionary(uniqueKeysWithValues: byCategory(summary(data, now: now).txs).map { ($0.id, $0.total) })
        return data.budgets.filter { $0.value > 0 }.map { ($0.key, byCat[$0.key] ?? 0, $0.value) }
            .sorted { $0.spent / $0.budget > $1.spent / $1.budget }
    }

    /// أيام متتالية بدون صرف «اختياري» (الفواتير والصدقة والسداد ما تنحسب).
    static func noSpendStreak(_ data: AppData, now: Date = .now) -> Int {
        let fixed: Set<String> = ["bills", "cardpay", "charity"]
        let days = Set(data.tx.filter { $0.kind == .out && !fixed.contains($0.cat) }.map { cal.startOfDay(for: $0.date) })
        var d = cal.startOfDay(for: now)
        if days.contains(d) { return 0 }
        var n = 0
        while !days.contains(d) && n < 365 {
            guard let prev = cal.date(byAdding: .day, value: -1, to: d) else { break }
            n += 1; d = prev
            if data.tx.isEmpty || d < cal.startOfDay(for: data.tx.map(\.date).min() ?? now) { break }
        }
        return n
    }

    struct Recurring: Identifiable { var id: String; var name: String; var amount: Double; var next: Date; var cat: String }

    /// اشتراكات وفواتير تتكرر كل شهر بمبلغ قريب.
    static func recurring(_ data: AppData, now: Date = .now) -> [Recurring] {
        var out: [Recurring] = []
        let groups = Dictionary(grouping: data.tx.filter { $0.kind == .out && !$0.merchant.isEmpty && counts($0) && $0.cat != "cash" }) { normMerchant($0.merchant) }
        for (key, list) in groups where list.count >= 2 {
            let sorted = list.sorted { $0.date < $1.date }
            let months = Set(sorted.map { cal.dateComponents([.year, .month], from: $0.date) })
            guard months.count >= 2, months.count == sorted.count || months.count >= 3 else { continue }
            let amounts = sorted.map(\.amount), avg = amounts.reduce(0, +) / Double(amounts.count)
            guard amounts.allSatisfy({ abs($0 - avg) <= avg * 0.2 }) else { continue }
            let last = sorted.last!
            let next = cal.date(byAdding: .month, value: 1, to: last.date) ?? last.date
            out.append(Recurring(id: key, name: last.merchant, amount: avg, next: next, cat: last.cat))
        }
        return out.sorted { $0.next < $1.next }
    }

    /// كم صرف على بطاقة ائتمان من آخر سداد (تقريبي: هالفترة).
    static func creditUsed(_ data: AppData, card: Card, now: Date = .now) -> Double {
        summary(data, now: now, cardId: card.id).spent
    }

    /// المستحق على البطاقة: من آخر رسالة (الحد − المتاح) إذا موجود.
    static func creditOutstanding(_ card: Card) -> Double? {
        guard let l = card.limit, let a = card.available else { return nil }
        return max(0, l - a)
    }

    /// يطابق آخر أرقام الرسالة مع البطاقات المحفوظة.
    static func matchCard(_ r: ParsedSMS, cards: [Card]) -> Card? {
        func match(_ hint: String?) -> Card? {
            guard let h = hint, !h.isEmpty else { return nil }
            return cards.first { !$0.last.isEmpty && ($0.last.hasSuffix(h) || h.hasSuffix($0.last)) }
        }
        if r.isCredit, let c = match(r.cardHint).flatMap({ $0.kind == .credit ? $0 : nil }) { return c }
        if let c = match(r.cardHint) ?? match(r.accountHint) { return c }
        let credits = cards.filter { $0.kind == .credit }
        if r.isCredit && credits.count == 1 { return credits[0] }
        return nil
    }

    /// نص الملخص الأسبوعي.
    static func weeklyText(_ data: AppData, now: Date = .now) -> String? {
        let weekAgo = now.addingTimeInterval(-7 * 86_400), twoAgo = now.addingTimeInterval(-14 * 86_400)
        let spend: (Date, Date) -> [Tx] = { a, b in data.tx.filter { $0.kind == .out && counts($0) && $0.date >= a && $0.date < b } }
        let this = spend(weekAgo, now), prev = spend(twoAgo, weekAgo)
        guard !this.isEmpty else { return nil }
        let total = this.reduce(0) { $0 + $1.amount }
        var text = "صرفت هالأسبوع \(Fmt.money(total)) ر.ق"
        if let top = byCategory(this).first { text += "، أكثره على \(Categories.byId(top.id).name)" }
        let prevTotal = prev.reduce(0) { $0 + $1.amount }
        if prevTotal > 0 {
            let d = Int(((total - prevTotal) / prevTotal * 100).rounded())
            text += d > 0 ? " (أكثر من الأسبوع اللي قبل بـ \(d)٪)" : d < 0 ? " (أقل من الأسبوع اللي قبل بـ \(-d)٪ 👏)" : ""
        }
        return text + "."
    }
}

// MARK: إضافة العمليات (يستخدمها التطبيق والاختصارات)

enum Ledger {
    enum Result {
        case added(Tx)
        case merged(Tx)      // رسالة البنك لعملية Apple Pay مسجّلة قبل شوي
        case duplicate
        case failed(String)
    }

    static func make(kind: Kind, sub: String, amount: Double, currency: String = "QAR", merchant: String,
                     date: Date, src: String, card: String? = nil, cat: String? = nil, data: AppData) -> Tx {
        let category: String
        if let cat { category = cat }
        else if kind == .in {
            category = sub == "refund" ? "refund"
                : (sub == "salary" || Logic.looksLikeSalary(amount, date, data.settings)) ? "salary" : "income"
        } else {
            category = Logic.guessCategory(merchant, learned: data.learned, sub: sub)
        }
        return Tx(kind: kind, sub: sub, amount: (amount * 100).rounded() / 100, currency: currency,
                  merchant: merchant, date: date, src: src, cat: category, card: card)
    }

    static func insert(_ t: Tx, into d: inout AppData) {
        d.tx.append(t)
        d.tx.sort { $0.date > $1.date }
    }

    private static func remember(_ h: String, _ d: inout AppData) {
        d.seen.append(h)
        if d.seen.count > 2000 { d.seen = Array(d.seen.suffix(1500)) }
    }

    static func addSMS(_ text: String, src: String = "sms", into d: inout AppData, now: Date = .now) -> Result {
        let h = BankParser.hash(text)
        if d.seen.contains(h) { return .duplicate }
        let r = BankParser.parse(text, now: now)
        guard r.ok else { return .failed(r.reason) }
        let card = Logic.matchCard(r, cards: d.cards)
        if let b = r.balance {
            // رصيد رسالة الفيزا = المتاح من الحد، مو رصيد الحساب
            if r.isCredit || card?.kind == .credit {
                if let c = card, let i = d.cards.firstIndex(where: { $0.id == c.id }) { d.cards[i].available = b; d.cards[i].availableDate = r.date }
            } else {
                d.lastBalance = Balance(amount: b, date: r.date)
            }
        }
        remember(h, &d)
        // نفس العملية انسجّلت من Apple Pay قبل شوي؟ نكمّلها بدل ما نكررها
        if r.kind == .out, let i = d.tx.firstIndex(where: {
            $0.src == "applepay" && abs($0.amount - r.amount) < 0.01 && abs($0.date.timeIntervalSince(r.date)) < 45 * 60
        }) {
            d.tx[i].src = "applepay+sms"
            if d.tx[i].merchant.isEmpty { d.tx[i].merchant = r.merchant }
            return .merged(d.tx[i])
        }
        var t = make(kind: r.kind, sub: r.sub, amount: r.amount, currency: r.currency, merchant: r.merchant,
                     date: r.date, src: src, cat: r.sub == "cardpay" ? "cardpay" : nil, data: d)
        t.cardId = card?.id
        insert(t, into: &d)
        return .added(t)
    }

    /// تنبيه الميزانية: يرجّع نص لو التصنيف عدّى ٨٠٪ أو ١٠٠٪ لأول مرة في الفترة.
    static func budgetAlert(for cat: String, in d: inout AppData, now: Date = .now) -> String? {
        guard let budget = d.budgets[cat], budget > 0 else { return nil }
        let p = Logic.period(payday: d.settings.payday, now: now), key = Logic.periodKey(p)
        if d.prefs.budgetAlertPeriod != key { d.prefs.budgetAlertPeriod = key; d.prefs.lastBudgetAlerts = [:] }
        let spent = Logic.byCategory(Logic.summary(d, now: now).txs).first { $0.id == cat }?.total ?? 0
        let pct = spent / budget * 100
        let level = pct >= 100 ? 100 : pct >= 80 ? 80 : 0
        guard level > (d.prefs.lastBudgetAlerts[cat] ?? 0) else { return nil }
        d.prefs.lastBudgetAlerts[cat] = level
        let name = Categories.byId(cat).name
        return level == 100 ? "خلصت ميزانية \(name) لهالشهر (\(Fmt.money(spent)) من \(Fmt.money(budget)) ر.ق)."
                            : "وصلت ٨٠٪ من ميزانية \(name): باقي \(Fmt.money(budget - spent)) ر.ق."
    }

    /// «ادفع لنفسك أول»: أول ما تبدأ فترة راتب جديدة، يحوّل المبلغ للهدف مرة وحدة.
    @discardableResult
    static func applyAutoSave(_ d: inout AppData, now: Date = .now) -> String? {
        let amt = d.prefs.autoSave
        guard amt > 0, let gid = d.prefs.autoSaveGoalId, let gi = d.goals.firstIndex(where: { $0.id == gid }),
              d.settings.income > 0 else { return nil }
        let p = Logic.period(payday: d.settings.payday, now: now), key = Logic.periodKey(p)
        guard d.prefs.lastAutoSavePeriod != key else { return nil }
        d.prefs.lastAutoSavePeriod = key
        d.goals[gi].saved += amt
        d.saves.append(SaveMove(goalId: gid, amount: amt, date: max(p.start, now.addingTimeInterval(-1))))
        return "ادفع لنفسك أول: حطينا \(Fmt.money(amt)) ر.ق في «\(d.goals[gi].name)»"
    }

    /// من أتمتة «المعاملة» حق Apple Pay: المبلغ يجي كنص مثل «QAR 30.50» أو «٣٠٫٥٠ ر.ق».
    static func addApplePay(amountText: String, merchant: String, card: String?, into d: inout AppData, now: Date = .now) -> Result {
        guard let amount = parseAmount(amountText), amount > 0 else { return .failed("no-amount") }
        if d.tx.contains(where: {
            $0.kind == .out && $0.src != "manual" && abs($0.amount - amount) < 0.01 && abs($0.date.timeIntervalSince(now)) < 45 * 60
        }) { return .duplicate }
        let t = make(kind: .out, sub: "purchase", amount: amount, merchant: merchant.trimmingCharacters(in: .whitespaces),
                     date: now, src: "applepay", card: card, data: d)
        insert(t, into: &d)
        return .added(t)
    }

    static func parseAmount(_ s: String) -> Double? {
        let latin = s.map { ch -> Character in
            if let v = ch.wholeNumberValue, !ch.isASCII { return Character(String(v)) }
            if ch == "٫" { return "." }
            if ch == "٬" { return "," }
            return ch
        }
        let str = String(latin).replacingOccurrences(of: ",", with: "")
        guard let r = str.range(of: "\\d+(\\.\\d+)?", options: .regularExpression) else { return nil }
        return Double(str[r])
    }

    /// دمج نسخة احتياطية بدون تكرار.
    static func merge(_ cur: AppData, _ inc: AppData) -> AppData {
        func key(_ t: Tx) -> String {
            "\(Int(t.date.timeIntervalSince1970))|\(t.amount)|\(Logic.normMerchant(t.merchant))|\(t.kind.rawValue)"
        }
        var out = cur
        let ids = Set(cur.tx.map(\.id)), keys = Set(cur.tx.map(key))
        out.tx += inc.tx.filter { !ids.contains($0.id) && !keys.contains(key($0)) }
        out.tx.sort { $0.date > $1.date }
        let goalIds = Set(cur.goals.map(\.id)), saveIds = Set(cur.saves.map(\.id))
        out.goals += inc.goals.filter { !goalIds.contains($0.id) }.map { var g = $0; g.saved = 0; return g }
        out.saves += inc.saves.filter { !saveIds.contains($0.id) }
        for i in out.goals.indices {
            let moves = out.saves.filter { $0.goalId == out.goals[i].id }
            if !moves.isEmpty { out.goals[i].saved = moves.reduce(0) { $0 + $1.amount } }
        }
        out.learned = inc.learned.merging(cur.learned) { _, mine in mine }
        out.seen = Array(Set(cur.seen + inc.seen))
        out.lastBalance = [cur.lastBalance, inc.lastBalance].compactMap { $0 }.max { $0.date < $1.date }
        if cur.settings.income <= 0 { out.settings = inc.settings }
        return out
    }
}
