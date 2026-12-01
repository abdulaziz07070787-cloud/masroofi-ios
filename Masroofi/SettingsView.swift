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
                    Label("سوّ أتمتة «رسالة» تحتوي على QAR، وأضف إجراء «سجّل رسالة البنك» من مصروفي، واختر «إدخال الاختصار» للرسالة.",
                          systemImage: "text.bubble")
                    Label("للدفع بـ Apple Pay: أتمتة «المعاملة»، وإجراء «سجّل عملية Apple Pay» مع المبلغ والتاجر والبطاقة.",
                          systemImage: "wallet.pass")
                    Label("تقدر تسأل سيري: «كم باقي لي في مصروفي».", systemImage: "waveform")
                } header: { Text("التسجيل التلقائي") }
                .font(Theme.body(13))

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
