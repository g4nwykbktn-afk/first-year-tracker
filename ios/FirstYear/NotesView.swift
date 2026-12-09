import SwiftUI

struct NotesView: View {
    @EnvironmentObject var store: Store
    let cfg: BabyConfig
    @State private var adding = false
    @State private var editing: Note? = nil

    var body: some View {
        let list = store.data.notes.sorted { $0.at > $1.at }
        NavigationStack {
            List {
                if list.isEmpty {
                    Section {
                        Text("Nothing yet. Tap + to jot something down, like \"rash on left leg\".")
                            .foregroundColor(.fyMute)
                    }
                }
                ForEach(list) { n in
                    Button { editing = n } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(n.text).foregroundColor(.fyInk)
                            Text("\(Fmt.long(n.at)), \(Fmt.time(n.at))").font(.caption).foregroundColor(.fyMute)
                        }
                    }
                }
                .onDelete { idx in
                    let ids = idx.map { list[$0].id }
                    store.data.notes.removeAll { ids.contains($0.id) }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Notes")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { adding = true } label: { Label("Add", systemImage: "plus.circle.fill") }
                }
            }
            .sheet(isPresented: $adding) { SimpleNoteForm(cfg: cfg, existing: nil).environmentObject(store) }
            .sheet(item: $editing) { n in SimpleNoteForm(cfg: cfg, existing: n).environmentObject(store) }
        }
    }
}

struct SimpleNoteForm: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let cfg: BabyConfig
    let existing: Note?
    @State private var text = ""
    @State private var at = Date()
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What happened?", text: $text, axis: .vertical)
                        .lineLimit(3...8)
                }
                Section {
                    DatePicker("When", selection: $at, in: cfg.birth...Date())
                }
            }
            .navigationTitle(existing == nil ? "Add note" : "Edit note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                if let n = existing { text = n.text; at = n.at }
            }
        }
    }

    private func save() {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if var n = existing, let i = store.data.notes.firstIndex(where: { $0.id == n.id }) {
            n.text = t
            n.at = at
            store.data.notes[i] = n
        } else {
            store.data.notes.append(Note(at: at, text: t))
        }
        dismiss()
    }
}
