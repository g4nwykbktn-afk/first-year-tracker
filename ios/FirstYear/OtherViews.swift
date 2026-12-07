import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct FlagsView: View {
    let cfg: BabyConfig
    var body: some View {
        let c = BabyContent(config: cfg)
        let fever = c.feverLine(day: c.dayOf(Date()))
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Fever line for his age today").font(.subheadline).foregroundColor(.fyMute)
                        Text(fever.line).font(.title.bold()).foregroundColor(.fyCoral)
                        Text(fever.note)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.fyCard)
                    .clipShape(RoundedRectangle(cornerRadius: 14))

                    ForEach(Array(BabyContent.flagTiers.enumerated()), id: \.offset) { _, tier in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(tier.1).font(.title3.bold())
                            ForEach(tier.2, id: \.self) { item in
                                HStack(alignment: .top, spacing: 8) {
                                    Text("•")
                                    Text(item)
                                }
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(tier.0 == .warn ? Color.fyCoralBG : (tier.0 == .info ? Color.fyAmberBG : Color.fyCard))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(tier.0 == .warn ? Color.fyCoral : (tier.0 == .info ? Color.fyAmber : Color.fyLine), lineWidth: 2))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    Text("* Standard emergency signs that were not yet checked against a primary source; they err toward calling. The tiers are built from AAP and children's hospital guidance. When unsure, call. If a concern stays after talking to the doctor, you can contact early intervention yourself at cdc.gov/FindEI; no referral needed.")
                        .font(.footnote).foregroundColor(.fyMute)
                    Link("Open cdc.gov/FindEI", destination: URL(string: "https://www.cdc.gov/FindEI")!)
                        .font(.footnote)
                }
                .padding()
                .padding(.bottom, 70)
            }
            .navigationTitle("Red flags")
        }
    }
}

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

struct ExportView: View {
    @EnvironmentObject var store: Store
    let cfg: BabyConfig
    @State private var item: ExportItem? = nil
    @State private var importing = false
    @State private var message = ""
    @State private var editingSetup = false

    var body: some View {
        let d = store.data
        let newNotes = d.lastExport.map { le in d.notes.filter { $0.created > le }.count } ?? d.notes.count
        NavigationStack {
            List {
                Section {
                    Text("One file with every note, measurement (with WHO percentile) and milestone date. Send it to the project chat each week so the master trend file gets updated. It is also your backup.")
                    Text("\(d.notes.count) notes, \(d.measures.count) measurements, \(d.milestones.count) milestones seen. " + (d.lastExport.map { "Last export \(Fmt.short($0)); \(newNotes) new notes since." } ?? "Not exported yet."))
                        .font(.footnote).foregroundColor(.fyMute)
                    Button {
                        if let url = Exporter.writeFile(store.data) { item = ExportItem(url: url) } else { message = "Could not create the export file." }
                    } label: {
                        Label("Export this week's file", systemImage: "square.and.arrow.up")
                    }
                    if !message.isEmpty { Text(message).font(.footnote) }
                }
                Section("Restore") {
                    Button { importing = true } label: { Label("Restore from an export file", systemImage: "arrow.down.doc") }
                    Text("Adds anything from the file that is missing here. Nothing is deleted.").font(.footnote).foregroundColor(.fyMute)
                }
                Section("Settings I picked for you") {
                    Text("Home weights are plotted, but the trend and drift checks use clinic weights only.").font(.footnote)
                    Text("Only you add entries, on this phone. Nothing leaves the phone except the export file you choose to send.").font(.footnote)
                    Text("Notable events only: no feed timers or diaper counters. The Feeding and Diaper tags are there for anything unusual.").font(.footnote)
                    Button("Edit baby details (birth date, weight, gestation)") { editingSetup = true }
                }
                Section("About") {
                    Text("Built on CDC/AAP 2022 milestone checklists, the WHO growth standards (boys, daily tables), and AAP and NICE guidance on weight, fever and red flags. Weeks between checkpoints are interpolated and marked that way.").font(.footnote)
                    Text("Vaccines are not scheduled here on purpose: ask your pediatrician what is due at each visit.").font(.footnote)
                    Text("General information, not medical advice. When in doubt, call your pediatrician. In an emergency, call 911.").font(.footnote.bold())
                }
            }
            .navigationTitle("Export")
            .sheet(item: $item) { it in
                ActivityView(url: it.url) { ok in
                    if ok {
                        store.data.lastExport = Date()
                        message = "Exported. Send the file to the project chat."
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
                        message = "That file is not an export from this app."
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
