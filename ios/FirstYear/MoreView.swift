import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ExportItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct ActivityView: UIViewControllerRepresentable {
    let url: URL
    let onDone: (Bool) -> Void
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let vc = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        vc.completionWithItemsHandler = { _, completed, _, _ in onDone(completed) }
        return vc
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct MoreView: View {
    @EnvironmentObject var store: Store
    let cfg: BabyConfig
    @State private var item: ExportItem? = nil
    @State private var importing = false
    @State private var message = ""
    @State private var editingSetup = false

    var body: some View {
        let d = store.data
        NavigationStack {
            List {
                Section("Baby details") {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Born \(Fmt.long(cfg.birth))").font(.body.bold())
                        Text("Birth weight \(Fmt.lbOz(cfg.birthWeightG))").font(.subheadline)
                        if let l = cfg.birthLengthCm { Text("Birth length \(String(format: "%g", (l / 2.54 * 4).rounded() / 4)) in").font(.subheadline) }
                    }
                    Button("Change baby details") { editingSetup = true }
                }
                Section("Weekly file") {
                    Text("Makes one file with everything in the app. Send it in the project chat each week. It is also your backup.")
                        .font(.subheadline)
                    Button {
                        if let url = Exporter.writeFile(store.data) { item = ExportItem(url: url) } else { message = "Could not make the file." }
                    } label: {
                        Label("Send this week's file", systemImage: "square.and.arrow.up")
                    }
                    Text(d.lastExport.map { "Last sent \(Fmt.long($0))." } ?? "Not sent yet.")
                        .font(.footnote).foregroundColor(.fyMute)
                    if !message.isEmpty { Text(message).font(.footnote) }
                }
                Section("Restore") {
                    Button { importing = true } label: { Label("Restore from a file", systemImage: "arrow.down.doc") }
                    Text("Adds anything from the file that is missing here. Nothing is deleted.").font(.footnote).foregroundColor(.fyMute)
                }
            }
            .navigationTitle("More")
            .sheet(item: $item) { it in
                ActivityView(url: it.url) { ok in
                    if ok {
                        store.data.lastExport = Date()
                        message = "Sent."
                    }
                }
            }
            .sheet(isPresented: $editingSetup) {
                NavigationStack { SetupView(existing: cfg) }.environmentObject(store)
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                switch result {
                case .success(let url):
                    let ok = url.startAccessingSecurityScopedResource()
                    defer { if ok { url.stopAccessingSecurityScopedResource() } }
                    do {
                        let raw = try Data(contentsOf: url)
                        var copy = store.data
                        let n = try Exporter.restore(from: raw, into: &copy)
                        store.data = copy
                        message = "Restored \(n) entries."
                    } catch {
                        message = "That file is not from this app."
                    }
                case .failure:
                    message = "Could not open that file."
                }
            }
        }
    }
}

struct SetupView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let existing: BabyConfig?
    @State private var birth = Date()
    @State private var birthTouched = false
    @State private var lb = ""
    @State private var oz = ""
    @State private var lenIn = ""
    @State private var gaWeeks = 40
    @State private var gaDays = 0
    @State private var feeding = "exclusively breastfed"
    @State private var loaded = false
    @State private var error = ""
    @State private var pending: BabyConfig? = nil
    @State private var confirming = false

    private var bornToday: Bool { Cal.days(from: birth, to: Date()) == 0 }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    BowEmblem().frame(width: 56, height: 56)
                    Text(existing == nil ? "Enter his birth details once. They stay on this phone and set every date in the app." : "Fix any birth detail here. Every date and percentile updates.")
                }
            }
            Section {
                DatePicker("Birth date", selection: Binding(get: { birth }, set: { birth = $0; birthTouched = true }), in: ...Date(), displayedComponents: .date)
                if bornToday {
                    Text("This says he was born today. Tap the date to change it if he was born earlier.")
                        .font(.footnote).foregroundColor(.fyCoral)
                }
            } header: {
                Text("Birth date")
            }
            Section {
                HStack {
                    TextField("8", text: $lb).keyboardType(.numberPad).multilineTextAlignment(.trailing)
                    Text("lb").foregroundColor(.fyMute)
                    TextField("9", text: $oz).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                    Text("oz").foregroundColor(.fyMute)
                }
            } header: {
                Text("Birth weight (pounds and ounces)")
            }
            Section {
                HStack {
                    TextField("20.5", text: $lenIn).keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                    Text("inches").foregroundColor(.fyMute)
                }
            } header: {
                Text("Birth length (optional)")
            }
            Section {
                Picker("Weeks", selection: $gaWeeks) {
                    ForEach(24...44, id: \.self) { Text("\($0) weeks").tag($0) }
                }
                Picker("Days", selection: $gaDays) {
                    ForEach(0...6, id: \.self) { Text("\($0) days").tag($0) }
                }
            } header: {
                Text("Born at (gestation), e.g. 38 weeks 3 days")
            }
            Section {
                Picker("Feeding", selection: $feeding) {
                    ForEach(["exclusively breastfed", "formula", "mixed"], id: \.self) { Text($0).tag($0) }
                }
            }
            Section {
                Text("Growth charts use the WHO boys' standards. Built for a full-term baby; no age correction.").font(.footnote).foregroundColor(.fyMute)
                if !error.isEmpty { Text(error).foregroundColor(.fyCoral) }
                Button(existing == nil ? "Check and save" : "Check and save changes") { check() }.bold()
            }
        }
        .navigationTitle(existing == nil ? "Welcome" : "Baby details")
        .toolbar {
            if existing != nil {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .alert("Is this right?", isPresented: $confirming, presenting: pending) { cfg in
            Button("Yes, save") { commit(cfg) }
            Button("Change something", role: .cancel) {}
        } message: { cfg in
            Text(summary(cfg))
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let e = existing {
                birth = e.birth
                birthTouched = true
                let totalOz = e.birthWeightG / 28.3495
                let l = Int(totalOz / 16)
                lb = "\(l)"
                oz = String(format: "%.0f", (totalOz - Double(l) * 16).rounded())
                lenIn = e.birthLengthCm.map { String(format: "%.2f", $0 / 2.54) } ?? ""
                let parts = e.gestation.lowercased().split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
                if let w = parts.first, (24...44).contains(w) { gaWeeks = w }
                if parts.count > 1, (0...6).contains(parts[1]) { gaDays = parts[1] }
                feeding = e.feeding
            }
        }
    }

    private func summary(_ c: BabyConfig) -> String {
        var s = "Born \(Fmt.weekday(c.birth)), \(Calendar.current.component(.year, from: c.birth))"
        if bornToday { s += " (today)" }
        s += "\nWeight \(Fmt.lbOz(c.birthWeightG))"
        if let l = c.birthLengthCm { s += "\nLength \(String(format: "%.2f", l / 2.54)) in" }
        s += "\nBorn at \(gaWeeks) weeks \(gaDays) days\n\(c.feeding.capitalized)"
        return s
    }

    private func check() {
        error = ""
        guard let l = parseNumber(lb), l >= 2, l <= 15 else { error = "Enter his birth weight: pounds in the first box, ounces in the second."; return }
        let o = parseNumber(oz) ?? 0
        guard o < 16 else { error = "Ounces must be under 16."; return }
        let grams = ((l * 16 + o) * 28.3495).rounded()
        let len = parseNumber(lenIn).map { ($0 * 2.54 * 10).rounded() / 10 }
        pending = BabyConfig(birth: Cal.day0(birth), birthWeightG: grams, birthLengthCm: len, gestation: "\(gaWeeks)w\(gaDays)d", feeding: feeding)
        confirming = true
    }

    private func commit(_ cfg: BabyConfig) {
        store.data.config = cfg
        if existing != nil { dismiss() }
    }
}
