import SwiftUI

struct MedicineView: View {
    @EnvironmentObject var store: Store
    let cfg: BabyConfig
    @State private var editing: Medication? = nil
    @State private var adding = false

    var body: some View {
        let meds = store.data.medications
        let current = meds.filter { $0.end == nil }.sorted { $0.start > $1.start }
        let past = meds.filter { $0.end != nil }.sorted { ($0.end ?? $0.start) > ($1.end ?? $1.start) }
        NavigationStack {
            List {
                if meds.isEmpty {
                    Section {
                        Text("No medicines yet. Tap + to add one, like a vitamin D drop or an antibiotic.")
                            .foregroundColor(.fyMute)
                    }
                }
                if !current.isEmpty {
                    Section("Taking now") {
                        ForEach(current) { m in row(m) }
                            .onDelete { idx in remove(idx.map { current[$0].id }) }
                    }
                }
                if !past.isEmpty {
                    Section("Finished") {
                        ForEach(past) { m in row(m) }
                            .onDelete { idx in remove(idx.map { past[$0].id }) }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Medicine")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { adding = true } label: { Label("Add", systemImage: "plus.circle.fill") }
                }
            }
            .sheet(isPresented: $adding) { MedicineForm(cfg: cfg, existing: nil).environmentObject(store) }
            .sheet(item: $editing) { m in MedicineForm(cfg: cfg, existing: m).environmentObject(store) }
        }
    }

    private func row(_ m: Medication) -> some View {
        Button { editing = m } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(m.name).font(.body.bold()).foregroundColor(.fyInk)
                let detail = [m.dose, m.howOften].filter { !$0.isEmpty }.joined(separator: ", ")
                if !detail.isEmpty { Text(detail).font(.subheadline).foregroundColor(.fyInk) }
                Text(m.end == nil ? "Since \(Fmt.long(m.start))" : "\(Fmt.short(m.start)) to \(Fmt.long(m.end ?? m.start))")
                    .font(.caption).foregroundColor(.fyMute)
                if !m.note.isEmpty { Text(m.note).font(.caption).foregroundColor(.fyMute) }
            }
        }
    }

    private func remove(_ ids: [String]) {
        store.data.medications.removeAll { ids.contains($0.id) }
    }
}

struct MedicineForm: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let cfg: BabyConfig
    let existing: Medication?
    @State private var name = ""
    @State private var dose = ""
    @State private var howOften = ""
    @State private var start = Date()
    @State private var stillTaking = true
    @State private var end = Date()
    @State private var note = ""
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Medicine") {
                    TextField("Name, e.g. Vitamin D drops", text: $name)
                    TextField("How much, e.g. 1 drop or 2.5 ml", text: $dose)
                    TextField("How often, e.g. once a day", text: $howOften)
                }
                Section("When") {
                    DatePicker("Started", selection: $start, in: cfg.birth...Date(), displayedComponents: .date)
                    Toggle("Still taking it", isOn: $stillTaking)
                    if !stillTaking {
                        DatePicker("Stopped", selection: $end, in: start...Date(), displayedComponents: .date)
                    }
                }
                Section("Note (optional)") {
                    TextField("e.g. for ear infection, Dr. Lee", text: $note, axis: .vertical)
                }
            }
            .navigationTitle(existing == nil ? "Add medicine" : "Edit medicine")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                if let m = existing {
                    name = m.name; dose = m.dose; howOften = m.howOften; start = m.start; note = m.note
                    stillTaking = m.end == nil
                    end = m.end ?? Date()
                }
            }
        }
    }

    private func save() {
        var m = existing ?? Medication(name: "", start: Date())
        m.name = name.trimmingCharacters(in: .whitespaces)
        m.dose = dose.trimmingCharacters(in: .whitespaces)
        m.howOften = howOften.trimmingCharacters(in: .whitespaces)
        m.start = Cal.day0(start)
        m.end = stillTaking ? nil : Cal.day0(max(end, start))
        m.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if let i = store.data.medications.firstIndex(where: { $0.id == m.id }) {
            store.data.medications[i] = m
        } else {
            store.data.medications.append(m)
        }
        dismiss()
    }
}
