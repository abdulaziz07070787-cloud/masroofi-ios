import Foundation

enum Fmt {
    /// عربي بأرقام إنجليزية، مثل ما يكتب البنك.
    static let locale = Locale(identifier: "ar@numbers=latn")

    static func money(_ v: Double) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "en_US")
        f.numberStyle = .decimal
        let r = (v * 100).rounded() / 100
        f.minimumFractionDigits = r.truncatingRemainder(dividingBy: 1) == 0 ? 0 : 2
        f.maximumFractionDigits = 2
        return f.string(from: NSNumber(value: r)) ?? String(r)
    }

    /// رقم معزول باتجاه اليسار لليمين عشان الإشارة ما تنقلب في الواجهة العربية.
    static func ltr(_ s: String) -> String { "\u{2066}\(s)\u{2069}" }
    static func signed(_ t: Tx) -> String { ltr((t.kind == .in ? "+" : "-") + money(t.amount)) }
    static func cur(_ c: String) -> String { c == "QAR" ? "ر.ق" : c }

    static func day(_ d: Date, now: Date = .now) -> String {
        let cal = Logic.cal
        if cal.isDate(d, inSameDayAs: now) { return "اليوم" }
        if let y = cal.date(byAdding: .day, value: -1, to: now), cal.isDate(d, inSameDayAs: y) { return "أمس" }
        return d.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(locale))
    }

    static func time(_ d: Date) -> String { d.formatted(.dateTime.hour().minute().locale(locale)) }
    static func shortDate(_ d: Date) -> String { d.formatted(.dateTime.day().month(.abbreviated).locale(locale)) }

    static func days(_ n: Int) -> String {
        n == 1 ? "يوم" : n == 2 ? "يومين" : (3...10).contains(n) ? "\(n) أيام" : "\(n) يوم"
    }
}
