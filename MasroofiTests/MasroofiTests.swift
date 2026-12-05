import XCTest
@testable import Masroofi

/// نفس اختبارات تطبيق الويب: رسائل بشكل QIB (الأرقام وهمية) والحسابات.
final class ParserTests: XCTestCase {
    let now = Calendar(identifier: .gregorian).date(from: DateComponents(year: 2026, month: 11, day: 27, hour: 18))!

    func testSalary() {
        let r = BankParser.parse("إيداع الراتب بمبلغ 9,876.00 QAR\nإلى الحساب الجاري 000000***00\nالرصيد الجديد: 12,345.67 QAR\n26/11/26 04:48", now: now)
        XCTAssertTrue(r.ok); XCTAssertEqual(r.kind, .in); XCTAssertEqual(r.sub, "salary")
        XCTAssertEqual(r.amount, 9876); XCTAssertEqual(r.balance, 12345.67)
        XCTAssertEqual(Logic.cal.component(.day, from: r.date), 26)
    }

    func testPurchase() {
        let r = BankParser.parse("تم خصم QAR 30.50\nمن بطاقة ***0 لدى SAMPLE SUPERMARKET       DOHA من الحساب الجاري 000000***00\nالرصيد الجديد: 12,315.17 QAR\nفي حال الشك في العملية يرجى الاتصال 40000000\n27/11/26 12:16", now: now)
        XCTAssertTrue(r.ok); XCTAssertEqual(r.kind, .out); XCTAssertEqual(r.amount, 30.5)
        XCTAssertEqual(r.merchant, "SAMPLE SUPERMARKET"); XCTAssertEqual(r.balance, 12315.17)
        XCTAssertEqual(Logic.guessCategory(r.merchant), "shopping")
    }

    func testMerchantCleanup() {
        let r = BankParser.parse("تم خصم QAR 99.00\nمن الحساب الجاري 000000***00 لدى Ooredoo عن طريق الجوال المصرفي\n29/11/26 08:52", now: now)
        XCTAssertEqual(r.merchant, "Ooredoo"); XCTAssertEqual(Logic.guessCategory(r.merchant), "bills")
    }

    func testOtpRejected() {
        let r = BankParser.parse("Your OTP for purchase of QAR 120.00 at NOON is 482913.", now: now)
        XCTAssertFalse(r.ok); XCTAssertEqual(r.reason, "otp")
    }

    func testDuplicateAndApplePayMerge() {
        var d = AppData(); d.settings = Settings(income: 16000, payday: 26)
        guard case .added = Ledger.addApplePay(amountText: "QAR 30.50", merchant: "Sample Supermarket", card: "QIB Visa", into: &d, now: now) else { return XCTFail() }
        let sms = "تم خصم QAR 30.50\nمن بطاقة ***0 لدى SAMPLE SUPERMARKET DOHA من الحساب الجاري 000000***00\n27/11/26 18:00"
        guard case .merged = Ledger.addSMS(sms, into: &d, now: now) else { return XCTFail("expected merge") }
        XCTAssertEqual(d.tx.count, 1)
        guard case .duplicate = Ledger.addSMS(sms, into: &d, now: now) else { return XCTFail("expected duplicate") }
    }

    func testCardMatchingAndCardPay() {
        var d = AppData(); d.settings = Settings(income: 16000, payday: 26)
        d.cards = [Card(name: "الجاري", kind: .debit, last: "0"), Card(name: "فيزا", kind: .credit, last: "23", limit: 10000)]
        let sms = "تم خصم QAR 75.00 من بطاقة الائتمان ***23 لدى SAMPLE CAFE\n27/11/26 17:00"
        guard case .added(let t) = Ledger.addSMS(sms, into: &d, now: now) else { return XCTFail() }
        XCTAssertEqual(t.cardId, d.cards[1].id)
        let debit = "تم خصم QAR 30.50\nمن بطاقة ***0 لدى SAMPLE SUPERMARKET DOHA من الحساب الجاري 000000***00\n27/11/26 16:00"
        guard case .added(let t2) = Ledger.addSMS(debit, into: &d, now: now) else { return XCTFail() }
        XCTAssertEqual(t2.cardId, d.cards[0].id)
        XCTAssertEqual(Logic.summary(d, now: now, cardId: d.cards[1].id).spent, 75)
    }

    func testVisaKeepsBankBalance() {
        var d = AppData(); d.settings = Settings(income: 16000, payday: 26)
        d.cards = [Card(name: "فيزا", kind: .credit, last: "1234", limit: 5000)]
        d.lastBalance = Balance(amount: 12000, date: now)
        let visa = "خصم QAR 69.99\nمن البطاقة الائتمانية **1234\nلدى APPLE.COM/BILL ITUNES.COM\nالرصيد: QAR 4,000.00\nللإستفسار 40000000\n27/11/26 10:25"
        guard case .added(let t) = Ledger.addSMS(visa, into: &d, now: now) else { return XCTFail() }
        XCTAssertEqual(t.merchant, "APPLE.COM/BILL ITUNES.COM")
        XCTAssertEqual(t.cat, "fun")
        XCTAssertEqual(t.cardId, d.cards[0].id)
        XCTAssertEqual(d.lastBalance?.amount, 12000)
        XCTAssertEqual(d.cards[0].available, 4000)
        XCTAssertEqual(Logic.creditOutstanding(d.cards[0]), 1000)
    }

    func testBudgetAlertOnce() {
        var d = AppData(); d.settings = Settings(income: 16000, payday: 26); d.budgets = ["food": 100]
        let n = now
        Ledger.insert(Tx(kind: .out, amount: 85, date: n, cat: "food"), into: &d)
        XCTAssertNotNil(Ledger.budgetAlert(for: "food", in: &d, now: n))
        XCTAssertNil(Ledger.budgetAlert(for: "food", in: &d, now: n))
        Ledger.insert(Tx(kind: .out, amount: 20, date: n, cat: "food"), into: &d)
        XCTAssertNotNil(Ledger.budgetAlert(for: "food", in: &d, now: n))
    }

    func testAutoSaveOncePerPeriod() {
        var d = AppData(); d.settings = Settings(income: 16000, payday: 26)
        d.goals = [Goal(name: "آيفون", target: 4000)]; d.prefs.autoSave = 500; d.prefs.autoSaveGoalId = d.goals[0].id
        XCTAssertNotNil(Ledger.applyAutoSave(&d, now: now))
        XCTAssertNil(Ledger.applyAutoSave(&d, now: now))
        XCTAssertEqual(d.goals[0].saved, 500)
    }

    func testArabicAmount() {
        XCTAssertEqual(Ledger.parseAmount("٣٠٫٥٠ ر.ق"), 30.5)
        XCTAssertEqual(Ledger.parseAmount("QAR 1,250.00"), 1250)
    }
}

final class LogicTests: XCTestCase {
    func d(_ y: Int, _ m: Int, _ day: Int, _ h: Int = 12) -> Date {
        Logic.cal.date(from: DateComponents(year: y, month: m, day: day, hour: h))!
    }

    func testPeriodBeforePayday() {
        let p = Logic.period(payday: 27, now: d(2026, 11, 23))
        XCTAssertEqual(Logic.cal.component(.month, from: p.start), 10)
        XCTAssertEqual(p.daysLeft, 4)
    }

    func testShortMonth() {
        let p = Logic.period(payday: 31, now: d(2026, 3, 1))
        XCTAssertEqual(Logic.cal.component(.day, from: p.start), 28)
        XCTAssertEqual(Logic.cal.component(.day, from: p.end), 31)
    }

    func testSummary() {
        var data = AppData(); data.settings = Settings(income: 8000, payday: 27)
        data.tx = [
            Tx(kind: .out, amount: 4490, date: d(2026, 10, 30), cat: "bills"),
            Tx(kind: .out, amount: 120, date: d(2026, 11, 23, 10), cat: "food"),
            Tx(kind: .in, amount: 300, date: d(2026, 11, 20), cat: "income"),
            Tx(kind: .in, amount: 8000, date: d(2026, 10, 27, 8), cat: "salary"),
            Tx(kind: .out, amount: 50, currency: "USD", date: d(2026, 11, 21), cat: "fun"),
        ]
        data.saves = [SaveMove(goalId: "g", amount: 1050, date: d(2026, 11, 1))]
        let s = Logic.summary(data, now: d(2026, 11, 23, 18))
        XCTAssertEqual(s.spent, 4610); XCTAssertEqual(s.total, 8300)
        XCTAssertEqual(s.remaining, 8300 - 4610 - 1050)
        XCTAssertEqual(s.canToday, (2640 + 120) / 4 - 120, accuracy: 0.001)
        XCTAssertEqual(s.foreign.count, 1)
    }

    func testBackupMergeAndWebFormat() throws {
        let json = """
        {"app":"masroofi","v":1,"at":"2026-11-29T10:00:00.000Z","data":{"settings":{"income":16000,"payday":26},
        "tx":[{"id":"a","kind":"out","sub":"purchase","amount":284.8,"currency":"QAR","merchant":"Ooredoo","date":"2026-11-29T05:52:00.000Z","src":"sms","cat":"bills"}],
        "goals":[],"saves":[],"learned":{},"seen":["h1"],"lastBalance":null,"view":"home"}}
        """
        let file = try JSONCoding.decoder.decode(BackupFile.self, from: Data(json.utf8))
        XCTAssertEqual(file.data.tx.first?.amount, 284.8)
        var cur = AppData(); cur.tx = [file.data.tx[0]]
        let merged = Ledger.merge(cur, file.data)
        XCTAssertEqual(merged.tx.count, 1)
        XCTAssertEqual(merged.settings.income, 16000)
    }
}
