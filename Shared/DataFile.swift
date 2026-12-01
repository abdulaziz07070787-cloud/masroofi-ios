import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// البيانات كلها في ملف JSON واحد داخل App Group، يشوفه التطبيق والويدجت والاختصارات.
enum DataFile {
    static let appGroup = "group.io.github.abdulaziz07070787-cloud.masroofi"

    static var url: URL {
        let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("masroofi.json")
    }

    private static let lock = NSLock()

    static func load() -> AppData {
        lock.lock(); defer { lock.unlock() }
        guard let raw = try? Data(contentsOf: url),
              let data = try? JSONCoding.decoder.decode(AppData.self, from: raw) else { return AppData() }
        return data
    }

    static func save(_ data: AppData) {
        lock.lock(); defer { lock.unlock() }
        if let raw = try? JSONCoding.encoder.encode(data) {
            try? raw.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        }
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    /// تعديل آمن: يقرأ آخر نسخة من الملف، يعدّل، ويحفظ.
    @discardableResult
    static func mutate<T>(_ f: (inout AppData) -> T) -> T {
        var d = load()
        let r = f(&d)
        save(d)
        return r
    }
}
