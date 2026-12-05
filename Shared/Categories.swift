import SwiftUI

struct Category: Identifiable, Hashable {
    let id: String
    let name: String
    let symbol: String
    let color: Color
}

enum Categories {
    static let spend: [Category] = [
        .init(id: "food",      name: "أكل ومطاعم", symbol: "fork.knife",            color: Theme.dyn(0xB4232A, 0xF2777C)),
        .init(id: "coffee",    name: "قهوة",       symbol: "cup.and.saucer.fill",   color: Theme.dyn(0x7C4A1E, 0xD9A066)),
        .init(id: "delivery",  name: "طلبات",      symbol: "scooter",               color: Theme.dyn(0xA16207, 0xE2B65C)),
        .init(id: "shopping",  name: "تسوّق",      symbol: "cart.fill",             color: Theme.dyn(0x5B3FA8, 0xA78BFA)),
        .init(id: "fuel",      name: "بنزين",      symbol: "fuelpump.fill",         color: Theme.dyn(0x1E4FA3, 0x7AA7F5)),
        .init(id: "bills",     name: "فواتير",     symbol: "doc.text.fill",         color: Theme.dyn(0x0F1B3D, 0xC9D3EA)),
        .init(id: "transport", name: "مواصلات",    symbol: "car.fill",              color: Theme.dyn(0x0E7490, 0x5CC8DC)),
        .init(id: "health",    name: "صحة",        symbol: "cross.case.fill",       color: Theme.dyn(0xBE185D, 0xF48FB8)),
        .init(id: "fun",       name: "ترفيه",      symbol: "gamecontroller.fill",   color: Theme.dyn(0x6D5D3F, 0xC8B78F)),
        .init(id: "cash",      name: "سحب كاش",    symbol: "banknote.fill",         color: Theme.dyn(0x3F7A3A, 0x8BD17F)),
        .init(id: "charity",   name: "صدقة",       symbol: "heart.fill",            color: Theme.dyn(0x0F7A55, 0x4FD1A1)),
        .init(id: "cardpay",   name: "سداد بطاقة", symbol: "creditcard.fill",       color: Theme.dyn(0x475569, 0x94A3B8)),
        .init(id: "other",     name: "غيرها",      symbol: "shippingbox.fill",      color: Theme.dyn(0x64748B, 0x94A3B8)),
    ]
    static let income: [Category] = [
        .init(id: "income", name: "دخل",     symbol: "arrow.down.circle.fill",     color: Theme.green),
        .init(id: "refund", name: "استرداد", symbol: "arrow.uturn.backward.circle.fill", color: Theme.green),
        .init(id: "salary", name: "راتب",    symbol: "briefcase.fill",             color: Theme.green),
    ]

    static func byId(_ id: String) -> Category {
        spend.first { $0.id == id } ?? income.first { $0.id == id } ?? spend.last!
    }

    static func list(for kind: Kind) -> [Category] { kind == .in ? income : spend }

    static let goalSymbols = ["iphone", "airplane", "lifepreserver", "car.fill", "gift.fill", "house.fill",
                              "graduationcap.fill", "laptopcomputer", "applewatch", "heart.fill"]

    /// يحوّل إيموجي الأهداف من تطبيق الويب إلى أيقونة.
    static func symbol(forEmoji e: String) -> String {
        ["📱": "iphone", "✈️": "airplane", "🛟": "lifepreserver", "🚗": "car.fill", "🎁": "gift.fill",
         "🏠": "house.fill", "💍": "heart.fill", "🎓": "graduationcap.fill", "💻": "laptopcomputer",
         "⌚": "applewatch"][e] ?? "star.fill"
    }
}
