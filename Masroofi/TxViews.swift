import SwiftUI

struct TxListView: View {
    @Environment(Store.self) private var store
    @State private var showPaste = false
    @State private var detail: String?
    @State private var search = ""

    var body: some View {
        let s = store.summary
        let filtered = search.isEmpty ? s.txs : s.txs.filter {
            $0.merchant.localizedCaseInsensitiveContains(search) || Categories.byId($0.cat).name.contains(search)
        }
        let groups = Dictionary(grouping: filtered) { Logic.cal.startOfDay(for: $0.date) }.sorted { $0.key > $1.key }
        ZStack(alignment: .bottomTrailing) {
            List {
                Section {
                    Text("من \(Fmt.shortDate(s.period.start)) لين الراتب الجاي").font(Theme.body(13, .semibold)).foregroundStyle(Theme.gold)
                        .listRowBackground(Color.clear).listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
                }
                Section {
                    Button { showPaste = true } label: {
                        Label("الصق رسالة البنك", systemImage: "doc.on.clipboard")
                            .font(Theme.body(15, .semibold)).foregroundStyle(Theme.navy)
                    }
                }
                if !search.isEmpty {
                    let total = filtered.filter { $0.kind == .out && $0.currency == "QAR" }.reduce(0) { $0 + $1.amount }
                    Section { Text("المجموع: \(Fmt.ltr(Fmt.money(total))) ر.ق في \(filtered.count) عملية").font(Theme.body(14, .medium)) }
                }
                ForEach(groups, id: \.key) { day, items in
                    Section(Fmt.day(day)) {
                        ForEach(items) { t in
                            Button { detail = t.id } label: { TxRow(tx: t) }.buttonStyle(.plain)
                                .swipeActions {
                                    Button(role: .destructive) { store.update { $0.tx.removeAll { $0.id == t.id } } } label: {
                                        Label("حذف", systemImage: "trash")
                                    }
                                }
                        }
                    }
                }
                if groups.isEmpty {
                    Text("ما فيه صرف في هالشهر للحين.").font(Theme.body(14)).foregroundStyle(Theme.muted)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .searchable(text: $search, prompt: "دوّر على محل أو تصنيف")
            AddFab()
        }
        .navigationTitle("الصرف")
        .sheet(isPresented: $showPaste) { PasteSheet() }
        .sheet(item: Binding(get: { detail.map { IdBox(id: $0) } }, set: { detail = $0?.id })) { TxDetailSheet(txId: $0.id) }
    }
}

struct PasteSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var error = ""

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("انسخ رسالة QIB والصقها هنا. أنا أطلع المبلغ والمحل بروحي.").font(Theme.body(14)).foregroundStyle(Theme.muted)
                TextEditor(text: $text).font(Theme.body(14)).frame(minHeight: 150).padding(8)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 14)).overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line))
                if !error.isEmpty { Text(error).font(Theme.body(13)).foregroundStyle(Theme.red) }
                PrimaryButton(title: "أضف") {
                    switch store.addSMS(text, src: "paste") {
                    case .added, .merged: dismiss()
                    case .duplicate: error = "هالرسالة مضافة من قبل."
                    case .failed(let r): error = BankParser.failMessages[r] ?? "ما قدرت أقرأ الرسالة."
                    }
                }
                Spacer()
            }
            .padding(16)
            .background(Theme.bg)
            .navigationTitle("الصق رسالة البنك").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } } }
            .onAppear { if text.isEmpty, let clip = UIPasteboard.general.string, clip.contains("QAR") { text = clip } }
        }
    }
}

struct AddTxSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var kind: Kind = .out
    @State private var amount = ""
    @State private var merchant = ""
    @State private var cat = "food"
    @State private var error = ""
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Picker("النوع", selection: $kind) {
                        Text("صرف").tag(Kind.out)
                        Text("دخل").tag(Kind.in)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: kind) { _, k in cat = k == .in ? "income" : "food" }
                    TextField("0", text: $amount)
                        .keyboardType(.decimalPad).focused($focused)
                        .font(Theme.head(40, .heavy)).multilineTextAlignment(.center)
                        .environment(\.layoutDirection, .leftToRight)
                        .padding(.vertical, 10)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16)).overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line))
                        .accessibilityLabel("المبلغ بالريال")
                    TextField(kind == .out ? "وين صرفت؟ (اختياري)" : "من وين؟ (اختياري)", text: $merchant)
                        .font(Theme.body(16)).padding(12)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14)).overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line))
                        .onChange(of: merchant) { _, m in
                            if kind == .out { let g = Logic.guessCategory(m, learned: store.data.learned); if g != "other" { cat = g } }
                        }
                    Text("التصنيف").font(Theme.body(13)).foregroundStyle(Theme.muted)
                    CategoryPicker(kind: kind, selected: $cat)
                    if !error.isEmpty { Text(error).font(Theme.body(13)).foregroundStyle(Theme.red) }
                    PrimaryButton(title: "أضف") {
                        guard let v = amount.asAmount, v > 0 else { error = "اكتب المبلغ."; return }
                        let m = merchant.trimmingCharacters(in: .whitespaces)
                        var t: Tx?
                        store.update { d in
                            let x = Ledger.make(kind: kind, sub: kind == .in ? "credit" : "purchase", amount: v, merchant: m,
                                                date: .now, src: "manual", cat: cat, data: d)
                            Ledger.insert(x, into: &d); t = x
                        }
                        if let t { store.show("انضاف \(Fmt.ltr(Fmt.money(t.amount))) ر.ق · \(Categories.byId(t.cat).name)") }
                        dismiss()
                    }
                }
                .padding(16)
            }
            .background(Theme.bg)
            .navigationTitle("أضف بيدك").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("إلغاء") { dismiss() } } }
            .onAppear { focused = true }
        }
        .presentationDetents([.large])
    }
}

struct TxDetailSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    let txId: String
    @State private var merchant = ""
    @State private var cat = "other"
    @State private var qar = ""
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            if let t = store.data.tx.first(where: { $0.id == txId }) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        CardBox {
                            VStack(spacing: 4) {
                                Text("\(Fmt.day(t.date)) · \(Fmt.time(t.date))\(t.fromBank ? " · من البنك" : "")")
                                    .font(Theme.body(13)).foregroundStyle(Theme.muted)
                                Text("\(Fmt.signed(t)) \(Fmt.cur(t.currency))").font(Theme.head(36, .heavy))
                                    .foregroundStyle(t.kind == .in ? Theme.green : Theme.red)
                                if let card = t.card, !card.isEmpty {
                                    Label(card, systemImage: "creditcard").font(Theme.body(12)).foregroundStyle(Theme.muted)
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                        if t.currency != "QAR" {
                            Text("هذي العملية بـ \(t.currency). اكتب كم انخصم بالريال عشان تنحسب.").font(Theme.body(13)).foregroundStyle(Theme.red)
                            TextField("المبلغ بالريال", text: $qar).keyboardType(.decimalPad).padding(12)
                                .background(Theme.card, in: RoundedRectangle(cornerRadius: 14))
                        }
                        Text("المحل").font(Theme.body(13)).foregroundStyle(Theme.muted)
                        TextField("المحل", text: $merchant).font(Theme.body(16)).padding(12)
                            .background(Theme.card, in: RoundedRectangle(cornerRadius: 14)).overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line))
                        Text("التصنيف").font(Theme.body(13)).foregroundStyle(Theme.muted)
                        CategoryPicker(kind: t.kind, selected: $cat)
                        if cat != t.cat && t.kind == .out && !merchant.isEmpty {
                            Text("بتذكّر: «\(merchant)» دايمًا \(Categories.byId(cat).name).").font(Theme.body(12)).foregroundStyle(Theme.muted)
                        }
                        PrimaryButton(title: "حفظ") {
                            store.update { d in
                                guard let i = d.tx.firstIndex(where: { $0.id == txId }) else { return }
                                if let v = qar.asAmount, v > 0 { d.tx[i].amount = v; d.tx[i].currency = "QAR" }
                                let m = merchant.trimmingCharacters(in: .whitespaces)
                                if cat != d.tx[i].cat && d.tx[i].kind == .out && !m.isEmpty { d.learned[Logic.normMerchant(m)] = cat }
                                d.tx[i].merchant = m; d.tx[i].cat = cat
                            }
                            store.show("انحفظ")
                            dismiss()
                        }
                        Button(role: .destructive) { confirmDelete = true } label: {
                            Text("حذف العملية").font(Theme.body(15, .semibold)).frame(maxWidth: .infinity).padding(.vertical, 12)
                        }
                        .confirmationDialog("تحذف هالعملية؟", isPresented: $confirmDelete, titleVisibility: .visible) {
                            Button("حذف", role: .destructive) { store.update { $0.tx.removeAll { $0.id == txId } }; dismiss() }
                        }
                    }
                    .padding(16)
                }
                .background(Theme.bg)
                .navigationTitle("تفاصيل العملية").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("إغلاق") { dismiss() } } }
                .onAppear { merchant = t.merchant; cat = t.cat }
            } else {
                Text("العملية انحذفت.").onAppear { dismiss() }
            }
        }
    }
}
