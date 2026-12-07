import SwiftUI
import Charts

struct BandPoint: Identifiable {
    let day: Int
    let p3: Double, p15: Double, p50: Double, p85: Double, p97: Double, zm2: Double, zp2: Double
    var id: Int { day }
}

struct GrowthView: View {
    @EnvironmentObject var store: Store
    let cfg: BabyConfig
    @State private var metric: MeasureKind = .weight
    @State private var range: Int = 91
    @State private var adding = false

    /// Display units: weight in lb, length and head in inches.
    private func disp(_ k: MeasureKind, who v: Double) -> Double { k == .weight ? v * 2.20462 : v / 2.54 }

    var body: some View {
        let rows = Growth.rows(cfg, store.data.measures)
        let alerts = Growth.alerts(cfg, store.data.measures)
        NavigationStack {
            List {
                Section {
                    stats(rows)
                    if alerts.isEmpty {
                        Banner(level: .plain, text: "No growth flags. Percentiles use the WHO boys' standards; your pediatrician's chart is the reference if they differ.")
                    } else {
                        ForEach(alerts) { a in Banner(level: a.level, text: a.text) }
                    }
                }
                .listRowSeparator(.hidden)

                Section {
                    Picker("Measure", selection: $metric) {
                        ForEach(MeasureKind.allCases) { k in Text(k.title).tag(k) }
                    }
                    .pickerStyle(.segmented)
                    Picker("Range", selection: $range) {
                        Text("3 months").tag(91)
                        Text("Year").tag(365)
                    }
                    .pickerStyle(.segmented)
                    chart(rows)
                        .frame(height: 300)
                    Text("Band: WHO boys' 3rd to 97th percentile, median dashed. Red dotted lines are the 2nd and 98th (the US \"talk to your pediatrician\" line). Dark dots are clinic, orange dots are home. Drift checks use clinic weights only.")
                        .font(.footnote).foregroundColor(.fyMute)
                }

                Section("All measurements") {
                    ForEach(Array(rows.reversed())) { r in
                        HStack(alignment: .top) {
                            VStack(alignment: .leading) {
                                Text(Fmt.short(r.m.date)).font(.subheadline.bold())
                                Text("day \(r.day) · \(r.m.source)\(r.m.note.isEmpty ? "" : " · " + r.m.note)").font(.caption).foregroundColor(.fyMute)
                            }
                            Spacer()
                            VStack(alignment: .trailing) {
                                Text("\(r.m.kind.title): \(r.m.kind == .weight ? Fmt.lbOz(r.m.value) : Fmt.inches(r.m.value))").font(.subheadline)
                                Text("\(Fmt.percentile(r.z)) percentile").font(.caption).foregroundColor(.fyMute)
                            }
                        }
                        .deleteDisabled(r.isBirth)
                    }
                    .onDelete { idx in
                        let list = Array(rows.reversed())
                        let ids = idx.map { list[$0].m.id }
                        store.data.measures.removeAll { ids.contains($0.id) }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Growth")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { adding = true } label: { Label("Add", systemImage: "plus") }
                }
            }
            .sheet(isPresented: $adding) { MeasureForm(cfg: cfg).environmentObject(store) }
        }
    }

    @ViewBuilder private func stats(_ rows: [MeasureRow]) -> some View {
        let w = rows.filter { $0.m.kind == .weight }
        let len = rows.last(where: { $0.m.kind == .length })
        let hc = rows.last(where: { $0.m.kind == .head })
        let clinic = w.filter { $0.m.source == "clinic" }
        VStack(alignment: .leading, spacing: 10) {
            if let lw = w.last {
                stat("Weight, \(Fmt.short(lw.m.date)) (\(lw.m.source))", Fmt.lbOz(lw.m.value), "\(Fmt.percentile(lw.z)) percentile · z \(String(format: "%.2f", lw.z))")
            }
            if let l = len { stat("Length, \(Fmt.short(l.m.date))", Fmt.inches(l.m.value), "\(Fmt.percentile(l.z)) percentile") }
            if let h = hc { stat("Head, \(Fmt.short(h.m.date))", Fmt.inches(h.m.value), "\(Fmt.percentile(h.z)) percentile") }
            if clinic.count >= 2 {
                let a = clinic[clinic.count - 2], b = clinic[clinic.count - 1]
                if a.day >= 10 && b.day > a.day {
                    let g = (b.m.value - a.m.value) / Double(b.day - a.day)
                    let med = (WHO.value(.weight, day: Double(b.day), z: 0) - WHO.value(.weight, day: Double(a.day), z: 0)) * 1000 / Double(b.day - a.day)
                    stat("Gain between last 2 clinic weights", "\(Int(g.rounded())) g/day", "\(String(format: "%.1f", g / 28.35 * 7)) oz/week · WHO median \(Int(med.rounded())) g/day")
                }
            }
        }
    }

    private func stat(_ label: String, _ big: String, _ small: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundColor(.fyMute)
            Text(big).font(.title2.bold()).foregroundColor(.fyBlue)
            Text(small).font(.caption).foregroundColor(.fyMute)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color.fyCard)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder private func chart(_ rows: [MeasureRow]) -> some View {
        let k = metric
        let xMax = range
        let step = max(1, xMax / 60)
        let bands: [BandPoint] = stride(from: 0, through: xMax, by: step).map { d in
            let dd = Double(d)
            return BandPoint(day: d,
                             p3: disp(k, who: WHO.value(k, day: dd, z: -1.881)),
                             p15: disp(k, who: WHO.value(k, day: dd, z: -1.036)),
                             p50: disp(k, who: WHO.value(k, day: dd, z: 0)),
                             p85: disp(k, who: WHO.value(k, day: dd, z: 1.036)),
                             p97: disp(k, who: WHO.value(k, day: dd, z: 1.881)),
                             zm2: disp(k, who: WHO.value(k, day: dd, z: -2)),
                             zp2: disp(k, who: WHO.value(k, day: dd, z: 2)))
        }
        let pts = rows.filter { $0.m.kind == k && $0.day <= xMax && $0.day >= 0 }
        let clinicPts = pts.filter { $0.m.source == "clinic" }
        let values = pts.map { disp(k, who: WHO.whoUnits($0.m)) }
        let lo = min(bands.map { $0.zm2 }.min() ?? 0, values.min() ?? .infinity) * 0.97
        let hi = max(bands.map { $0.zp2 }.max() ?? 1, values.max() ?? 0) * 1.03
        let ticks: [Int] = xMax <= 91 ? [0, 14, 28, 42, 56, 70, 84] : [0, 61, 122, 183, 274, 365]

        Chart {
            ForEach(bands) { b in
                AreaMark(x: .value("Day", b.day), yStart: .value("P3", b.p3), yEnd: .value("P97", b.p97))
                    .foregroundStyle(Color.fySky)
            }
            ForEach(bands) { b in
                LineMark(x: .value("Day", b.day), y: .value("Value", b.p50), series: .value("Line", "P50"))
                    .foregroundStyle(Color.fyBlue)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            }
            ForEach(bands) { b in
                LineMark(x: .value("Day", b.day), y: .value("Value", b.p15), series: .value("Line", "P15"))
                    .foregroundStyle(Color.fyBlue.opacity(0.35))
                    .lineStyle(StrokeStyle(lineWidth: 1))
            }
            ForEach(bands) { b in
                LineMark(x: .value("Day", b.day), y: .value("Value", b.p85), series: .value("Line", "P85"))
                    .foregroundStyle(Color.fyBlue.opacity(0.35))
                    .lineStyle(StrokeStyle(lineWidth: 1))
            }
            ForEach(bands) { b in
                LineMark(x: .value("Day", b.day), y: .value("Value", b.zm2), series: .value("Line", "Zm2"))
                    .foregroundStyle(Color.fyCoral)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [1, 4]))
            }
            ForEach(bands) { b in
                LineMark(x: .value("Day", b.day), y: .value("Value", b.zp2), series: .value("Line", "Zp2"))
                    .foregroundStyle(Color.fyCoral)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [1, 4]))
            }
            ForEach(clinicPts) { r in
                LineMark(x: .value("Day", r.day), y: .value("Value", disp(k, who: WHO.whoUnits(r.m))), series: .value("Line", "Clinic"))
                    .foregroundStyle(Color.fyInk)
                    .lineStyle(StrokeStyle(lineWidth: 2))
            }
            ForEach(pts) { r in
                PointMark(x: .value("Day", r.day), y: .value("Value", disp(k, who: WHO.whoUnits(r.m))))
                    .foregroundStyle(r.m.source == "clinic" ? Color.fyInk : Color.fyCoral)
                    .symbolSize(60)
            }
        }
        .chartXScale(domain: 0...xMax)
        .chartYScale(domain: lo...hi)
        .chartXAxis {
            AxisMarks(values: ticks) { v in
                AxisGridLine()
                AxisValueLabel {
                    if let d = v.as(Int.self) {
                        Text(xMax <= 91 ? "w\(d / 7)" : "\(Int((Double(d) / 30.44).rounded()))m")
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { v in
                AxisGridLine()
                AxisValueLabel {
                    if let y = v.as(Double.self) {
                        Text(k == .weight ? "\(Int(y.rounded())) lb" : "\(Int(y.rounded()))″")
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
                    Text("Use this for numbers from a doctor's visit (or a home scale) so they go on the growth chart. Fill in only what you have.")
                        .font(.footnote).foregroundColor(.fyMute)
                    DatePicker("Date", selection: $date, in: cfg.birth...Date(), displayedComponents: .date)
                    Picker("Where", selection: $source) {
                        Text("Doctor's visit").tag("clinic")
                        Text("Home scale").tag("home")
                    }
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
                Section("Length") {
                    HStack { TextField(metric ? "e.g. 50.2" : "e.g. 19.75", text: $len).keyboardType(.decimalPad); Text(metric ? "cm" : "in").foregroundColor(.fyMute) }
                }
                Section("Head around") {
                    HStack { TextField(metric ? "e.g. 33.5" : "e.g. 13.2", text: $head).keyboardType(.decimalPad); Text(metric ? "cm" : "in").foregroundColor(.fyMute) }
                }
                Section {
                    TextField("Note (optional), e.g. naked, before feed", text: $note)
                }
                if !error.isEmpty { Text(error).foregroundColor(.fyCoral) }
            }
            .navigationTitle("Add measurement")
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
