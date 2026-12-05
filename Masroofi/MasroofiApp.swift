import SwiftUI
import UserNotifications
import WidgetKit
import AppIntents

@main
struct MasroofiApp: App {
    @State private var store: Store
    @State private var locked = true
    @Environment(\.scenePhase) private var phase

    init() {
        Theme.registerFonts()
        Ads.start()
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-demo") { DataFile.save(Store.demoData()) }
        if args.contains("-reset") { DataFile.save(AppData()) }
        _store = State(initialValue: Store())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Fmt.locale)
                .tint(Theme.navy)
                .onOpenURL { url in handle(url) }
                .overlay { if store.data.prefs.lockEnabled && locked { LockView { unlock() } } }
                .onChange(of: phase) { _, p in
                    if p == .background { locked = true }
                    if p == .active { store.reload(); if store.data.prefs.lockEnabled && locked { unlock() } }
                }
                .task {
                    // في صور المعاينة ما نطلب الإذن عشان النافذة ما تغطي الشاشة
                    let args = ProcessInfo.processInfo.arguments
                    guard !args.contains("-demo"), !args.contains("-reset") else { return }
                    _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge])
                }
        }
    }

    private func unlock() {
        guard store.data.prefs.lockEnabled else { locked = false; return }
        BioLock.authenticate { ok in if ok { locked = false } }
    }

    /// masroofi://add  ·  masroofi://sms?text=...
    private func handle(_ url: URL) {
        guard url.scheme == "masroofi" else { return }
        switch url.host() {
        case "add": store.showAdd = true
        case "sms":
            let text = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "text" }?.value ?? ""
            if case .failed(let r) = store.addSMS(text, src: "sms") { store.show(BankParser.failMessages[r] ?? "ما قدرت أقرأ الرسالة.") }
        default: break
        }
    }
}

struct MasroofiShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: RemainingIntent(),
                    phrases: ["كم باقي لي في \(.applicationName)", "\(.applicationName) كم باقي", "كم أقدر أصرف اليوم في \(.applicationName)"],
                    shortTitle: "كم باقي لي", systemImageName: "banknote")
        AppShortcut(intent: LogBankMessageIntent(),
                    phrases: ["سجّل رسالة البنك في \(.applicationName)"],
                    shortTitle: "سجّل رسالة البنك", systemImageName: "text.bubble")
        AppShortcut(intent: OpenAddIntent(),
                    phrases: ["أضف صرف في \(.applicationName)"],
                    shortTitle: "أضف صرف", systemImageName: "plus.circle")
    }
}
