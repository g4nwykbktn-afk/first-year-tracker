import SwiftUI

let firstIdeas = ["First bath", "First smile", "First laugh", "Held head up", "Rolled over", "Slept through the night",
                  "First tooth", "Sat up alone", "First solid food", "Crawled", "Pulled up to stand", "First word",
                  "First steps", "First haircut", "First trip", "First holiday"]

struct FirstsView: View {
    @EnvironmentObject var store: Store
    let cfg: BabyConfig
    @State private var adding = false
    @State private var editing: FirstEntry? = nil

    var body: some View {
        let list = store.data.firsts.sorted { $0.date > $1.date }
        NavigationStack {
            List {
                if list.isEmpty {
                    Section {
                        Text("Nothing here yet. Tap + when he does something for the first time.")
                            .foregroundColor(.fyMute)
                    }
                }
                ForEach(list) { f in
                    Button { editing = f } label: {
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "star.fill").foregroundColor(.fyAmber).padding(.top, 2)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(f.title).font(.body.bold()).foregroundColor(.fyInk)
                                Text("\(Fmt.long(f.date)) · \(age(f.date))").font(.caption).foregroundColor(.fyMute)
                                if !f.note.isEmpty { Text(f.note).font(.subheadline).foregroundColor(.fyInk) }
                            }
                        }
                    }
                }
                .onDelete { idx in
                    let ids = idx.map { list[$0].id }
                    store.data.firsts.removeAll { ids.contains($0.id) }
                    for id in ids where id.hasPrefix("ms-") { store.data.milestones[String(id.dropFirst(3))] = nil }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Firsts")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { adding = true } label: { Label("Add", systemImage: "plus.circle.fill") }
                }
            }
            .sheet(isPresented: $adding) { FirstForm(cfg: cfg, existing: nil).environmentObject(store) }
            .sheet(item: $editing) { f in FirstForm(cfg: cfg, existing: f).environmentObject(store) }
        }
    }

    private func age(_ d: Date) -> String {
        let days = Cal.days(from: cfg.birth, to: d)
        if days < 14 { return days == 1 ? "1 day old" : "\(days) days old" }
        let m = Cal.monthsOld(birth: cfg.birth, at: d)
        if m < 2 { return "\(days / 7) weeks old" }
        return m == 1 ? "1 month old" : "\(m) months old"
    }
}

struct FirstForm: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let cfg: BabyConfig
    let existing: FirstEntry?
    @State private var title = ""
    @State private var date = Date()
    @State private var note = ""
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section("What did he do?") {
                    TextField("e.g. First smile", text: $title)
                    if existing == nil {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(firstIdeas, id: \.self) { idea in
                                    Button(idea) { title = idea }
                                        .font(.subheadline)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(title == idea ? Color.fyBlue : Color.fySky)
                                        .foregroundColor(title == idea ? Color.white : Color.fyBlue)
                                        .clipShape(Capsule())
                                        .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                Section {
                    DatePicker("Date", selection: $date, in: cfg.birth...Date(), displayedComponents: .date)
                }
                Section("Note (optional)") {
                    TextField("e.g. smiled at mom during a feed", text: $note, axis: .vertical)
                }
            }
            .navigationTitle(existing == nil ? "Add a first" : "Edit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                if let f = existing { title = f.title; date = f.date; note = f.note }
            }
        }
    }

    private func save() {
        var f = existing ?? FirstEntry(title: "", date: Date())
        f.title = title.trimmingCharacters(in: .whitespaces)
        f.date = Cal.day0(date)
        f.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if let i = store.data.firsts.firstIndex(where: { $0.id == f.id }) {
            store.data.firsts[i] = f
        } else {
            store.data.firsts.append(f)
        }
        dismiss()
    }
}
