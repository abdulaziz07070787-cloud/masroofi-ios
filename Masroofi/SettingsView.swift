import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var income = ""
    @State private var payday = 26
    @State private var importing = false
    @State private var confirmWipe = false
    @State private var exportURL: URL?
    @State private var editCard: Card?
    @State private var newCard = false
    @State private var autoSave = ""
    @State private var autoGoal: String? = nil
    @State private var dailyGive: Double = 0
    @State private var lock = false
    @State private var weekly = true

    var body: some View {
        NavigationStack {
            Form {
                Section("الشهر") {
                    HStack {
                        Text("الدخل الشهري")
                        TextField("16000", text: $income).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                    }
                    Stepper("يوم الراتب: \(Fmt.ltr(String(payday)))", value: $payday, in: 1...31)
                }

                Section {
                    ForEach(store.data.cards) { c in
                        Button { editCard = c } label: {
                            HStack {
                                Label(c.name, systemImage: c.kind == .credit ? "creditcard.fill" : "building.columns.fill")
                                Spacer()
                                Text(c.last.isEmpty ? "" : Fmt.ltr("***\(c.last)")).foregroundStyle(Theme.muted)
                            }
                        }
                    }
                    Button { newCard = true } label: { Label("أضف بطاقة أو حساب", systemImage: "plus.circle") }
                } header: { Text("البطاقات والحسابات") } footer: {
                    Text("التطبيق يعرف من آخر أرقام البطاقة في رسالة البنك منها انصرفت. صرف الفيزا ينحسب يوم الشراء، وسداد البطاقة ما ينحسب مرة ثانية.")
                }

                Section {
                    HStack {
                        Text("المبلغ كل شهر")
                        TextField("0", text: $autoSave).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                    }
                    Picker("في هدف", selection: $autoGoal) {
                        Text("اختر هدف").tag(String?.none)
                        ForEach(store.data.goals) { g in Text(g.name).tag(Optional(g.id)) }
                    }
                } header: { Text("ادفع لنفسك أول") } footer: {
                    Text("أول ما تبدأ فترة الراتب، التطبيق يحط هالمبلغ في الهدف قبل ما تصرف منه.")
                }

                Section("الصدقة اليومية") {
                    Picker("تذكير يومي", selection: $dailyGive) {
                        Text("طافي").tag(0.0)
                        ForEach([1.0, 5, 10], id: \.self) { v in Text("\(Fmt.money(v)) ريال").tag(v) }
                    }
                }

                Section("الأمان والإشعارات") {
                    Toggle(isOn: $lock) { Label("قفل بـ Face ID", systemImage: "faceid") }
                    Toggle(isOn: $weekly) { Label("ملخص أسبوعي (الجمعة)", systemImage: "calendar") }
                }

                Section {
                    Button { dismiss(); store.showGuide = true } label: { Label("شرح التسجيل التلقائي", systemImage: "bolt.fill") }
                    Label("تقدر تسأل سيري: «كم باقي لي في مصروفي».", systemImage: "waveform")
                } header: { Text("التسجيل التلقائي") }

                Section {
                    Link(destination: URL(string: "https://abdulaziz07070787-cloud.github.io/masroofi/privacy.html")!) {
                        Label("سياسة الخصوصية", systemImage: "hand.raised.fill")
                    }
                }

                Section("نسخة احتياطية") {
                    Button { importing = true } label: { Label("ضيف من نسخة (من تطبيق الويب أو نسخة قديمة)", systemImage: "square.and.arrow.down") }
                    if let url = exportURL {
                        ShareLink(item: url) { Label("خذ نسخة", systemImage: "square.and.arrow.up") }
                    }
                }

                Section {
                    Button("امسح كل شي", role: .destructive) { confirmWipe = true }
                }
            }
            .font(Theme.body(15))
            .navigationTitle("الإعدادات").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("حفظ") {
                        store.update { d in
                            if let v = income.asAmount, v > 0 { d.settings.income = v }
                            d.settings.payday = payday
                            d.prefs.autoSave = autoSave.asAmount ?? 0
                            d.prefs.autoSaveGoalId = autoGoal
                            d.prefs.dailyGive = dailyGive
                            d.prefs.lockEnabled = lock
                            d.prefs.weeklySummary = weekly
                        }
                        dismiss()
                    }
                }
                ToolbarItem(placement: .cancellationAction) { Button("إغلاق") { dismiss() } }
            }
            .onAppear {
                income = Fmt.money(store.data.settings.income).replacingOccurrences(of: ",", with: "")
                payday = store.data.settings.payday
                exportURL = writeBackup()
                let p = store.data.prefs
                autoSave = p.autoSave > 0 ? Fmt.money(p.autoSave).replacingOccurrences(of: ",", with: "") : ""
                autoGoal = p.autoSaveGoalId; dailyGive = p.dailyGive; lock = p.lockEnabled; weekly = p.weeklySummary
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                guard case .success(let url) = result else { return }
                let ok = url.startAccessingSecurityScopedResource(); defer { if ok { url.stopAccessingSecurityScopedResource() } }
                guard let raw = try? Data(contentsOf: url),
                      let file = try? JSONCoding.decoder.decode(BackupFile.self, from: raw), file.app == "masroofi" else {
                    store.show("هذا الملف مو نسخة من مصروفي."); return
                }
                let before = store.data.tx.count
                store.update { d in d = Ledger.merge(d, file.data) }
                store.show("انضاف \(store.data.tx.count - before) عملية من النسخة")
                dismiss()
            }
            .sheet(item: $editCard) { CardSheet(card: $0) }
            .sheet(isPresented: $newCard) { CardSheet(card: nil) }
            .confirmationDialog("تمسح كل الصرف والأهداف والإعدادات؟ ما تقدر ترجعها إلا من نسخة احتياطية.",
                                isPresented: $confirmWipe, titleVisibility: .visible) {
                Button("امسح", role: .destructive) { store.update { $0 = AppData() }; dismiss() }
            }
        }
    }

    private func writeBackup() -> URL? {
        let name = "masroofi-\(Date().formatted(.iso8601.year().month().day())).json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        guard let raw = try? JSONCoding.encoder.encode(BackupFile(data: store.data)) else { return nil }
        try? raw.write(to: url)
        return url
    }
}
