import SwiftUI
import Charts

struct ChartPt: Identifiable {
    let id: String
    let date: Date
    let y: Double
}

/// One visit: everything measured on the same day.
struct VisitRow: Identifiable {
    let date: Date
    let weight: BodyMeasure?
    let length: BodyMeasure?
    let head: BodyMeasure?
    let isBirth: Bool
    var id: Date { date }
}

struct GrowthView: View {
    @EnvironmentObject var store: Store
    let cfg: BabyConfig
    @State private var metric: MeasureKind = .weight
    @State private var adding = false

    private var all: [BodyMeasure] { Growth.birthRows(cfg) + store.data.measures }

    private var visits: [VisitRow] {
        let groups = Dictionary(grouping: all, by: { Cal.day0($0.date) })
        return groups.keys.sorted(by: >).map { d in
            let g = groups[d] ?? []
            return VisitRow(date: d,
                            weight: g.last(where: { $0.kind == .weight }),
                            length: g.last(where: { $0.kind == .length }),
                            head: g.last(where: { $0.kind == .head }),
                            isBirth: g.contains(where: { $0.id.hasPrefix("birth") }))
        }
    }

    private func inchText(_ cm: Double) -> String {
        let i = (cm / 2.54 * 4).rounded() / 4
        return String(format: "%g", i) + " in"
    }

    var body: some View {
        let v = visits
        NavigationStack {
            List {
                if let w = all.filter({ $0.kind == .weight }).max(by: { $0.date < $1.date }) {
                    Section {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Last weighed \(Fmt.long(w.date))").font(.subheadline).foregroundColor(.fyMute)
                            Text(Fmt.lbOz(w.value)).font(.largeTitle.bold()).foregroundColor(.fyBlue)
                            if let l = all.filter({ $0.kind == .length }).max(by: { $0.date < $1.date }) {
                                Text("Height \(inchText(l.value)) on \(Fmt.short(l.date))").font(.subheadline)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section {
                    Picker("Show", selection: $metric) {
                        Text("Weight").tag(MeasureKind.weight)
                        Text("Height").tag(MeasureKind.length)
                    }
                    .pickerStyle(.segmented)
                    chart
                        .frame(height: 220)
                }

                Section("Every visit") {
                    ForEach(v) { r in
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(Fmt.long(r.date)).font(.body.bold())
                                if r.isBirth { Text("Birth").font(.caption).foregroundColor(.fyMute) }
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                if let w = r.weight { Text(Fmt.lbOz(w.value)) }
                                if let l = r.length { Text(inchText(l.value) + " tall").font(.subheadline).foregroundColor(.fyMute) }
                                if let h = r.head { Text("head " + inchText(h.value)).font(.caption).foregroundColor(.fyMute) }
                            }
                        }
                        .deleteDisabled(r.isBirth)
                    }
                    .onDelete { idx in
                        let days = idx.map { Cal.day0(v[$0].date) }
                        store.data.measures.removeAll { days.contains(Cal.day0($0.date)) }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Growth")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { adding = true } label: { Label("Add", systemImage: "plus.circle.fill") }
                }
            }
            .sheet(isPresented: $adding) { MeasureForm(cfg: cfg).environmentObject(store) }
        }
    }

    @ViewBuilder private var chart: some View {
        let k = metric
        let pts = all.filter { $0.kind == k }.sorted { $0.date < $1.date }
        let ys = pts.map { k == .weight ? $0.value / 453.592 : $0.value / 2.54 }
        let chartPoints = pts.map { ChartPt(id: $0.id, date: $0.date, y: k == .weight ? $0.value / 453.592 : $0.value / 2.54) }
        if pts.count < 2 {
            Text("The graph appears once there are two \(k == .weight ? "weights" : "heights").")
                .font(.footnote).foregroundColor(.fyMute)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            let lo = (ys.min() ?? 0) * 0.95
            let hi = (ys.max() ?? 1) * 1.05
            Chart {
                ForEach(chartPoints) { p in
                    LineMark(x: .value("Date", p.date), y: .value("Value", p.y))
                        .foregroundStyle(Color.fyBlue)
                    PointMark(x: .value("Date", p.date), y: .value("Value", p.y))
                        .foregroundStyle(Color.fyCoral)
                }
            }
            .chartYScale(domain: lo...hi)
            .chartYAxis {
                AxisMarks(position: .leading) { val in
                    AxisGridLine()
                    AxisValueLabel {
                        if let y = val.as(Double.self) { Text(k == .weight ? String(format: "%.1f lb", y) : String(format: "%.1f in", y)) }
                    }
                }
            }
        }
    }
}

struct MeasureForm: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let cfg: BabyConfig
    @State private var date = Date()
    @State private var source = "clinic"
    @State private var metric = false
    @State private var lb = ""
    @State private var oz = ""
    @State private var kg = ""
    @State private var len = ""
    @State private var head = ""
    @State private var note = ""
    @State private var error = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Type what the doctor told you. Fill in only what you have.")
                        .font(.footnote).foregroundColor(.fyMute)
                    DatePicker("Date", selection: $date, in: cfg.birth...Date(), displayedComponents: .date)
                    Picker("Units", selection: $metric) {
                        Text("lb, oz, inches").tag(false)
                        Text("kg, cm").tag(true)
                    }
                    .pickerStyle(.segmented)
                }
                Section("Weight") {
                    if metric {
                        HStack { TextField("e.g. 3.46", text: $kg).keyboardType(.decimalPad); Text("kg").foregroundColor(.fyMute) }
                    } else {
                        HStack {
                            TextField("e.g. 7", text: $lb).keyboardType(.numberPad)
                            Text("lb").foregroundColor(.fyMute)
                            TextField("e.g. 10", text: $oz).keyboardType(.decimalPad)
                            Text("oz").foregroundColor(.fyMute)
                        }
                    }
                }
                Section("Height (length)") {
                    HStack { TextField(metric ? "e.g. 50.2" : "e.g. 19.75", text: $len).keyboardType(.decimalPad); Text(metric ? "cm" : "in").foregroundColor(.fyMute) }
                }
                Section("Head (optional)") {
                    HStack { TextField(metric ? "e.g. 33.5" : "e.g. 13.2", text: $head).keyboardType(.decimalPad); Text(metric ? "cm" : "in").foregroundColor(.fyMute) }
                }
                Section {
                    TextField("Note (optional), e.g. naked, before feed", text: $note)
                }
                if !error.isEmpty { Text(error).foregroundColor(.fyCoral) }
            }
            .navigationTitle("Add weight / height")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() } }
            }
        }
    }

    private func save() {
        var new: [BodyMeasure] = []
        let day = Cal.day0(date)
        var grams: Double? = nil
        if metric {
            if let k = parseNumber(kg) { grams = (k * 1000).rounded() }
        } else {
            let l = parseNumber(lb) ?? 0, o = parseNumber(oz) ?? 0
            if o >= 16 { error = "Ounces must be under 16."; return }
            if l > 0 || o > 0 { grams = ((l * 16 + o) * 28.3495).rounded() }
        }
        if let g = grams {
            new.append(BodyMeasure(date: day, kind: .weight, value: g, source: source, note: note))
        }
        let toCm: (Double) -> Double = { v in ((self.metric ? v : v * 2.54) * 10).rounded() / 10 }
        if let v = parseNumber(len) {
            new.append(BodyMeasure(date: day, kind: .length, value: toCm(v), source: source, note: note))
        }
        if let v = parseNumber(head) {
            new.append(BodyMeasure(date: day, kind: .head, value: toCm(v), source: source, note: note))
        }
        if new.isEmpty { error = "Enter at least one number."; return }
        for m in new {
            let z = WHO.z(m.kind, day: Cal.days(from: cfg.birth, to: m.date), value: WHO.whoUnits(m))
            if abs(z) > 5 { error = "The \(m.kind.rawValue) looks far outside the normal range. Check the number and the units."; return }
        }
        store.data.measures.append(contentsOf: new)
        dismiss()
    }
}
