import Foundation

// نفس شكل بيانات تطبيق الويب، عشان النسخة الاحتياطية تنتقل بين الاثنين.

enum Kind: String, Codable { case out, `in` }

struct Settings: Codable, Equatable {
    var income: Double = 0
    var payday: Int = 26

    init(income: Double = 0, payday: Int = 26) { self.income = income; self.payday = payday }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        income = try c.decodeIfPresent(Double.self, forKey: .income) ?? 0
        payday = try c.decodeIfPresent(Int.self, forKey: .payday) ?? 26
    }
}

struct Tx: Codable, Identifiable, Hashable {
    var id: String
    var kind: Kind
    var sub: String
    var amount: Double
    var currency: String
    var merchant: String
    var date: Date
    var src: String          // manual | sms | paste | applepay | applepay+sms
    var cat: String
    var card: String?

    init(id: String = UUID().uuidString, kind: Kind, sub: String = "purchase", amount: Double,
         currency: String = "QAR", merchant: String = "", date: Date = .now, src: String = "manual",
         cat: String, card: String? = nil) {
        self.id = id; self.kind = kind; self.sub = sub; self.amount = amount; self.currency = currency
        self.merchant = merchant; self.date = date; self.src = src; self.cat = cat; self.card = card
    }

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        kind = try c.decodeIfPresent(Kind.self, forKey: .kind) ?? .out
        sub = try c.decodeIfPresent(String.self, forKey: .sub) ?? "purchase"
        amount = try c.decodeIfPresent(Double.self, forKey: .amount) ?? 0
        currency = try c.decodeIfPresent(String.self, forKey: .currency) ?? "QAR"
        merchant = try c.decodeIfPresent(String.self, forKey: .merchant) ?? ""
        date = try c.decodeIfPresent(Date.self, forKey: .date) ?? .now
        src = try c.decodeIfPresent(String.self, forKey: .src) ?? "manual"
        cat = try c.decodeIfPresent(String.self, forKey: .cat) ?? "other"
        card = try c.decodeIfPresent(String.self, forKey: .card)
    }

    var fromBank: Bool { src != "manual" }
}

struct Goal: Codable, Identifiable, Hashable {
    var id: String = UUID().uuidString
    var name: String
    var target: Double
    var emoji: String = "📱"   // من تطبيق الويب؛ في التطبيق نعرض أيقونة بدالها
    var symbol: String? = nil
    var saved: Double = 0
}

struct SaveMove: Codable, Identifiable, Hashable {
    var id: String = UUID().uuidString
    var goalId: String
    var amount: Double
    var date: Date = .now
}

struct Balance: Codable, Hashable {
    var amount: Double
    var date: Date
}

struct AppData: Codable {
    var settings = Settings()
    var tx: [Tx] = []
    var goals: [Goal] = []
    var saves: [SaveMove] = []
    var learned: [String: String] = [:]
    var seen: [String] = []
    var lastBalance: Balance? = nil

    init() {}
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        settings = try c.decodeIfPresent(Settings.self, forKey: .settings) ?? Settings()
        tx = try c.decodeIfPresent([Tx].self, forKey: .tx) ?? []
        goals = try c.decodeIfPresent([Goal].self, forKey: .goals) ?? []
        saves = try c.decodeIfPresent([SaveMove].self, forKey: .saves) ?? []
        learned = try c.decodeIfPresent([String: String].self, forKey: .learned) ?? [:]
        seen = try c.decodeIfPresent([String].self, forKey: .seen) ?? []
        lastBalance = try c.decodeIfPresent(Balance.self, forKey: .lastBalance)
    }
}

/// ملف النسخة الاحتياطية: نفس صيغة تطبيق الويب.
struct BackupFile: Codable {
    var app = "masroofi"
    var v = 1
    var at = Date()
    var data: AppData
}

enum JSONCoding {
    private static let withFrac: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]; return f
    }()
    private static let plain = ISO8601DateFormatter()

    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { dec in
            let s = try dec.singleValueContainer().decode(String.self)
            if let x = withFrac.date(from: s) ?? plain.date(from: s) { return x }
            throw DecodingError.dataCorrupted(.init(codingPath: dec.codingPath, debugDescription: "تاريخ غير مفهوم: \(s)"))
        }
        return d
    }()

    static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .custom { date, enc in
            var c = enc.singleValueContainer(); try c.encode(withFrac.string(from: date))
        }
        return e
    }()
}
