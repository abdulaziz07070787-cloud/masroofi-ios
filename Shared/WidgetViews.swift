import SwiftUI

/// اللي يحتاجه الويدجت بس، محسوب من البيانات.
struct WidgetSnapshot {
    var configured: Bool
    var remaining: Double
    var canToday: Double
    var todayProgress: Double
    var daysLeft: Int
    var lastName: String
    var lastAmount: String

    static func make(_ data: AppData = DataFile.load(), now: Date = .now) -> WidgetSnapshot {
        guard data.settings.income > 0 else {
            return .init(configured: false, remaining: 0, canToday: 0, todayProgress: 0, daysLeft: 0, lastName: "", lastAmount: "")
        }
        let s = Logic.summary(data, now: now)
        let last = data.tx.first { $0.kind == .out }
        return .init(configured: true, remaining: s.remaining, canToday: max(0, s.canToday), todayProgress: s.todayProgress,
                     daysLeft: s.period.daysLeft,
                     lastName: last.map { $0.merchant.isEmpty ? Categories.byId($0.cat).name : $0.merchant } ?? "",
                     lastAmount: last.map { Fmt.money($0.amount) } ?? "")
    }

    static let sample = WidgetSnapshot(configured: true, remaining: 9840, canToday: 410, todayProgress: 0.62,
                                       daysLeft: 24, lastName: "Talabat", lastAmount: "48.50")
}

private struct NotSetUp: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "banknote").font(.title2).foregroundStyle(Theme.gold)
            Text("افتح مصروفي واكتب دخلك").font(Theme.body(12, .medium)).multilineTextAlignment(.center)
                .foregroundStyle(Theme.muted)
        }
    }
}

/// صغير: الباقي لهالشهر.
struct RemainingSmallView: View {
    var s: WidgetSnapshot
    var body: some View {
        if !s.configured { NotSetUp() } else {
            VStack(alignment: .leading, spacing: 4) {
                Text("الباقي لهالشهر").font(Theme.body(12, .medium)).foregroundStyle(Theme.muted)
                Spacer(minLength: 0)
                Text(Fmt.ltr(Fmt.money(s.remaining))).font(Theme.head(28, .heavy)).foregroundStyle(s.remaining < 0 ? Theme.red : Theme.ink)
                    .minimumScaleFactor(0.6).lineLimit(1)
                Text("ر.ق · \(Fmt.days(s.daysLeft))").font(Theme.body(12, .semibold)).foregroundStyle(Theme.gold)
                Spacer(minLength: 0)
                if !s.lastName.isEmpty {
                    Text("آخر صرف: \(s.lastName) \(Fmt.ltr(s.lastAmount))").font(Theme.body(10)).foregroundStyle(Theme.muted).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
}

/// صغير: حلقة «تقدر تصرف اليوم».
struct TodaySmallView: View {
    var s: WidgetSnapshot
    var body: some View {
        if !s.configured { NotSetUp() } else {
            VStack(spacing: 6) {
                ZStack {
                    RingView(progress: s.todayProgress, lineWidth: 9)
                    Image(systemName: "calendar").font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.gold)
                }
                .frame(width: 70, height: 70)
                Text("\(Fmt.ltr(Fmt.money(s.canToday))) ر.ق").font(Theme.head(19, .heavy)).foregroundStyle(Theme.ink)
                    .minimumScaleFactor(0.6).lineLimit(1)
                Text("تقدر تصرف اليوم").font(Theme.body(11)).foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// متوسط: الحلقة والأرقام وزر إضافة.
struct QuickAddMediumView<AddButton: View>: View {
    var s: WidgetSnapshot
    @ViewBuilder var addButton: () -> AddButton
    var body: some View {
        if !s.configured { NotSetUp() } else {
            HStack(spacing: 14) {
                RingView(progress: s.todayProgress, lineWidth: 11).frame(width: 92, height: 92)
                VStack(alignment: .leading, spacing: 3) {
                    Text("تقدر تصرف اليوم").font(Theme.body(12)).foregroundStyle(Theme.muted)
                    Text("\(Fmt.ltr(Fmt.money(s.canToday))) ر.ق").font(Theme.head(26, .heavy)).foregroundStyle(Theme.ink)
                        .minimumScaleFactor(0.6).lineLimit(1)
                    Text("الباقي \(Fmt.ltr(Fmt.money(s.remaining))) · \(Fmt.days(s.daysLeft))").font(Theme.body(12)).foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                addButton()
            }
        }
    }
}

struct AddBadge: View {
    var body: some View {
        Image(systemName: "plus").font(.system(size: 22, weight: .bold)).foregroundStyle(Theme.onNavy)
            .frame(width: 46, height: 46).background(Theme.navy, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .accessibilityLabel("أضف صرف")
    }
}

/// شاشة القفل: دائري.
struct TodayCircularView: View {
    var s: WidgetSnapshot
    var body: some View {
        ZStack {
            RingView(progress: s.todayProgress, lineWidth: 5, color: .primary, track: .primary.opacity(0.25))
            VStack(spacing: 0) {
                Text(Fmt.ltr(Fmt.money(s.canToday.rounded()))).font(.system(size: 14, weight: .bold)).minimumScaleFactor(0.5)
                Text("اليوم").font(.system(size: 9))
            }
        }
    }
}

/// شاشة القفل: مستطيل.
struct RemainingRectView: View {
    var s: WidgetSnapshot
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("الباقي لهالشهر").font(.system(size: 12)).opacity(0.8)
            Text("\(Fmt.ltr(Fmt.money(s.remaining))) ر.ق").font(.system(size: 18, weight: .bold)).minimumScaleFactor(0.6)
            Text("اليوم \(Fmt.ltr(Fmt.money(s.canToday.rounded()))) · \(Fmt.days(s.daysLeft))").font(.system(size: 11)).opacity(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
