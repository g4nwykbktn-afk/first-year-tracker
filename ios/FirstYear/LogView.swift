import SwiftUI
import UIKit

let noteTags = ["Skin/rash", "Feeding", "Diaper", "Sleep", "Temperature", "Behavior", "Milestone", "Health", "Other"]

struct LogView: View {
    @EnvironmentObject var store: Store
    let cfg: BabyConfig
    @State private var query = ""
    @State private var tag: String? = nil
    @State private var editing: Note? = nil

    var body: some View {
        let q = query.lowercased()
        let filtered = store.data.notes.filter { n in
            (tag == nil || n.tags.contains(tag!)) &&
            (q.isEmpty || (n.text + " " + n.tags.joined(separator: " ")).lowercased().contains(q))
        }.sorted { $0.at > $1.at }
        let days = Dictionary(grouping: filtered, by: { Cal.day0($0.at) })
        let keys = days.keys.sorted(by: >)

        NavigationStack {
            List {
                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            chip("All", on: tag == nil) { tag = nil }
                            ForEach(noteTags, id: \.self) { t in chip(t, on: tag == t) { tag = t } }
                        }
                    }
                }
                .listRowSeparator(.hidden)
                if filtered.isEmpty {
                    Text(store.data.notes.isEmpty ? "No notes yet. Tap + Note to log anything: \"rash on left leg\", \"first big smile\", \"fussy after 6 pm\"." : "No notes match.")
                        .foregroundColor(.fyMute)
                }
                ForEach(keys, id: \.self) { day in
                    let dd = Cal.days(from: cfg.birth, to: day)
                    Section("\(Fmt.short(day)) · week \(dd / 7), day \(dd)") {
                        ForEach(days[day] ?? []) { n in
                            Button { editing = n } label: { row(n) }
                                .buttonStyle(.plain)
                                .swipeActions {
                                    Button(role: .destructive) {
                                        store.data.notes.removeAll { $0.id == n.id }
                                    } label: { Label("Delete", systemImage: "trash") }
                                }
                        }
                    }
                }
            }
            .searchable(text: $query, prompt: "Search notes")
            .navigationTitle("Log")
            .sheet(item: $editing) { n in NoteEditor(cfg: cfg, existing: n).environmentObject(store) }
        }
    }

    private func row(_ n: Note) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(Fmt.time(n.at)).font(.subheadline.bold()).foregroundColor(.fyMute).frame(width: 74, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                Text(n.text)
                if !n.tags.isEmpty || n.tempF != nil {
                    Text(tagLine(n)).font(.caption.bold()).foregroundColor(.fyMute)
                }
            }
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
    }

    private func tagLine(_ n: Note) -> String {
        var s = n.tags.joined(separator: " · ")
        if let t = n.tempF { s += (s.isEmpty ? "" : " · ") + String(format: "%.1f°F", t) + " " + (n.tempMethod ?? "") }
        return s
    }

    private func chip(_ t: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(t).font(.subheadline.weight(.semibold))
                .padding(.horizontal, 12).frame(minHeight: 34)
                .background(on ? Color.fyBlue : Color.fyCard)
                .foregroundColor(on ? Color(UIColor.systemBackground) : Color.primary)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct NoteEditor: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let cfg: BabyConfig
    let existing: Note?
    @State private var text = ""
    @State private var tags: [String] = []
    @State private var tempText = ""
    @State private var tempMethod = "rectal"
    @State private var when = Date()
    @State private var loaded = false
    @State private var addingMeasure = false
    @FocusState private var focused: Bool

    var body: some View {
        let content = BabyContent(config: cfg)
        let day = content.dayOf(when)
        let fever = content.feverLine(day: day)
        let tempVal = parseNumber(tempText)
        NavigationStack {
            Form {
                Section("What happened") {
                    TextField("e.g. rash on left leg", text: $text, axis: .vertical)
                        .lineLimit(3...8)
                        .focused($focused)
                }
                Section {
                    Button { addingMeasure = true } label: {
                        Label("Writing down a weight, length or head size? Add it as a measurement so it goes on the growth chart.", systemImage: "ruler")
                            .font(.footnote)
                    }
                }
                Section("Tags (optional)") {
                    TagPicker(all: noteTags, selected: $tags)
                }
                if tags.contains("Temperature") {
                    Section("Temperature") {
                        HStack { TextField("°F", text: $tempText).keyboardType(.decimalPad); Text("°F").foregroundColor(.fyMute) }
                        Picker("How taken", selection: $tempMethod) {
                            ForEach(["rectal", "armpit", "forehead", "ear", "other"], id: \.self) { Text($0).tag($0) }
                        }
                        if let v = tempVal, v >= fever.limitF {
                            Banner(level: .warn, text: "At \(String(format: "%.1f", v))°F he is at or above the call line for his age (\(fever.line)). Call the pediatrician now. Save the note after.")
                        }
                    }
                }
                if tags.contains("Skin/rash") {
                    Banner(level: .info, text: "Press a clear glass on the rash: if it does not fade, that is an emergency. Rash with fever under 3 months: call now.")
                }
                if tags.contains("Diaper") {
                    Banner(level: .info, text: "White, pale gray, clay-colored or red stool: call the pediatrician the same day.")
                }
                Section {
                    DatePicker("When", selection: $when, in: cfg.birth...Date().addingTimeInterval(3600))
                }
                if existing != nil {
                    Section {
                        Button("Delete note", role: .destructive) {
                            if let e = existing { store.data.notes.removeAll { $0.id == e.id } }
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(existing == nil ? "Quick note" : "Edit note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save(tempVal) }.disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .sheet(isPresented: $addingMeasure) { MeasureForm(cfg: cfg).environmentObject(store) }
            .onAppear {
                guard !loaded else { return }
                loaded = true
                if let e = existing {
                    text = e.text; tags = e.tags; when = e.at
                    tempText = e.tempF.map { String(format: "%.1f", $0) } ?? ""
                    tempMethod = e.tempMethod ?? "rectal"
                } else {
                    focused = true
                }
            }
        }
    }

    private func save(_ tempVal: Double?) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        var n = existing ?? Note(at: when, text: t)
        n.text = t
        n.at = when
        n.tags = tags
        if tags.contains("Temperature"), let v = tempVal {
            n.tempF = v; n.tempMethod = tempMethod
        } else {
            n.tempF = nil; n.tempMethod = nil
        }
        if let i = store.data.notes.firstIndex(where: { $0.id == n.id }) {
            store.data.notes[i] = n
        } else {
            store.data.notes.append(n)
        }
        dismiss()
    }
}
