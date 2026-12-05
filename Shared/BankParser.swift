import Foundation
import JavaScriptCore

/// قارئ رسائل البنك: نفس ملف parser.js حق تطبيق الويب بالحرف (مختبَر على رسائل QIB)،
/// يشتغل داخل JavaScriptCore عشان ما يصير عندنا نسختين تختلفان.
struct ParsedSMS {
    var ok: Bool
    var reason: String = ""
    var kind: Kind = .out
    var sub: String = "purchase"
    var amount: Double = 0
    var currency: String = "QAR"
    var merchant: String = ""
    var balance: Double? = nil
    var date: Date = .now
    var cardHint: String? = nil
    var accountHint: String? = nil
    var isCredit = false
}

enum BankParser {
    private static let lock = NSLock()
    private static var _ctx: JSContext?

    private static func context() -> JSContext? {
        if let c = _ctx { return c }
        guard let url = Bundle.main.url(forResource: "parser", withExtension: "js")
                ?? Bundle(for: Marker.self).url(forResource: "parser", withExtension: "js"),
              var src = try? String(contentsOf: url, encoding: .utf8),
              let ctx = JSContext() else { return nil }
        // الملف مكتوب كـ ES module؛ نشيل كلمة export عشان يشتغل كسكربت عادي.
        src = src.replacingOccurrences(of: "export function", with: "function")
                 .replacingOccurrences(of: "export const", with: "const")
        ctx.exceptionHandler = { _, e in print("parser.js:", e?.toString() ?? "?") }
        ctx.evaluateScript(src)
        _ctx = ctx
        return ctx
    }

    static func parse(_ text: String, now: Date = .now) -> ParsedSMS {
        lock.lock(); defer { lock.unlock() }
        guard let ctx = context(), let fn = ctx.objectForKeyedSubscript("parseBankSms"),
              let res = fn.call(withArguments: [text, now.timeIntervalSince1970 * 1000]),
              let dict = res.toDictionary() as? [String: Any] else {
            return ParsedSMS(ok: false, reason: "engine")
        }
        guard (dict["ok"] as? Bool) == true else {
            return ParsedSMS(ok: false, reason: dict["reason"] as? String ?? "unknown")
        }
        var r = ParsedSMS(ok: true)
        r.kind = (dict["kind"] as? String) == "in" ? .in : .out
        r.sub = dict["sub"] as? String ?? "purchase"
        r.amount = (dict["amount"] as? NSNumber)?.doubleValue ?? 0
        r.currency = dict["currency"] as? String ?? "QAR"
        r.merchant = dict["merchant"] as? String ?? ""
        r.balance = (dict["balance"] as? NSNumber)?.doubleValue
        r.cardHint = dict["cardHint"] as? String
        r.accountHint = dict["accountHint"] as? String
        r.isCredit = (dict["isCredit"] as? Bool) ?? false
        if let iso = dict["date"] as? String {
            let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            r.date = f.date(from: iso) ?? now
        }
        return r
    }

    static func hash(_ text: String) -> String {
        lock.lock(); defer { lock.unlock() }
        return context()?.objectForKeyedSubscript("hashText")?.call(withArguments: [text])?.toString() ?? String(text.hashValue)
    }

    static let failMessages: [String: String] = [
        "otp": "هذي رسالة رمز تحقق، مو عملية صرف.",
        "declined": "هذي عملية مرفوضة، ما انصرف شي.",
        "no-amount": "ما لقيت مبلغ في الرسالة.",
        "unknown": "ما عرفت إذا هذي عملية صرف أو دخل.",
        "empty": "الرسالة فاضية.",
        "engine": "صار خطأ في قارئ الرسائل.",
    ]

    private final class Marker {}
}
