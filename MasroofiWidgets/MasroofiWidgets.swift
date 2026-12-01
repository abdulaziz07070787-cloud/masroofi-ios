import WidgetKit
import SwiftUI
import AppIntents

struct Entry: TimelineEntry {
    let date: Date
    let snap: WidgetSnapshot
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: .now, snap: .sample) }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        let s = WidgetSnapshot.make()
        completion(Entry(date: .now, snap: context.isPreview && !s.configured ? .sample : s))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let now = Date()
        // يتحدّث لما تنضاف عملية (التطبيق والاختصارات يطلبون التحديث)، وبعد نص الليل عشان «اليوم» يتجدد
        let midnight = Logic.cal.startOfDay(for: now.addingTimeInterval(86_400)).addingTimeInterval(60)
        let entries = [Entry(date: now, snap: .make(now: now)),
                       Entry(date: midnight, snap: .make(now: midnight))]
        completion(Timeline(entries: entries, policy: .after(midnight.addingTimeInterval(6 * 3600))))
    }
}

private extension View {
    func card() -> some View { containerBackground(Theme.card, for: .widget) }
}

struct RemainingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "remaining", provider: Provider()) { e in
            EntryView(entry: e)
        }
        .configurationDisplayName("الباقي لهالشهر")
        .description("كم باقي لك لين الراتب.")
        .supportedFamilies([.systemSmall, .accessoryRectangular, .accessoryInline])
    }
}

private struct EntryView: View {
    @Environment(\.widgetFamily) var family
    let entry: Entry
    var body: some View {
        switch family {
        case .accessoryRectangular:
            RemainingRectView(s: entry.snap).containerBackground(.clear, for: .widget)
        case .accessoryInline:
            Text("الباقي \(Fmt.ltr(Fmt.money(entry.snap.remaining))) ر.ق").containerBackground(.clear, for: .widget)
        default:
            RemainingSmallView(s: entry.snap).card()
        }
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "today", provider: Provider()) { e in
            TodayEntryView(entry: e)
        }
        .configurationDisplayName("تقدر تصرف اليوم")
        .description("حلقة تنقص كل ما صرفت اليوم.")
        .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}

private struct TodayEntryView: View {
    @Environment(\.widgetFamily) var family
    let entry: Entry
    var body: some View {
        if family == .accessoryCircular {
            TodayCircularView(s: entry.snap).containerBackground(.clear, for: .widget)
        } else {
            TodaySmallView(s: entry.snap).card()
        }
    }
}

struct QuickAddWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "quickadd", provider: Provider()) { e in
            QuickAddMediumView(s: e.snap) {
                Button(intent: OpenAddIntent()) { AddBadge() }.buttonStyle(.plain)
            }
            .card()
        }
        .configurationDisplayName("اليوم + إضافة")
        .description("كم تقدر تصرف اليوم، وزر يضيف صرف بسرعة.")
        .supportedFamilies([.systemMedium])
    }
}

@main
struct MasroofiWidgetBundle: WidgetBundle {
    init() { Theme.registerFonts() }
    var body: some Widget {
        RemainingWidget()
        TodayWidget()
        QuickAddWidget()
    }
}
