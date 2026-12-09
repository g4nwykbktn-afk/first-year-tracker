import Foundation

/// Same file format as the web version ("baby-tracker/1"), keys in snake_case.
struct ExportFile: Codable {
    struct Baby: Codable {
        var birthDate: String
        var gestation: String?
        var sex: String?
        var birthWeightG: Double?
        var birthLengthCm: Double?
        var feeding: String?
    }
    struct NoteOut: Codable {
        var id: String
        var at: String
        var ageDays: Int?
        var text: String
        var tags: [String]?
        var tempF: Double?
        var tempMethod: String?
    }
    struct MeasureOut: Codable {
        var id: String
        var date: String
        var ageDays: Int?
        var kind: String
        var value: Double
        var unit: String?
        var source: String
        var note: String?
        var whoZ: Double?
        var whoPercentile: Double?
    }
    struct MilestoneOut: Codable {
        var id: String
        var checkpointMonths: Int?
        var domain: String?
        var item: String?
        var firstSeen: String?
    }
    struct MedOut: Codable {
        var id: String
        var name: String
        var dose: String?
        var howOften: String?
        var start: String
        var end: String?
        var note: String?
    }
    struct FirstOut: Codable {
        var id: String
        var title: String
        var date: String
        var ageDays: Int?
        var note: String?
    }
    var schema: String
    var exportedAt: String?
    var exportedLocal: String?
    var ageDays: Int?
    var app: String?
    var baby: Baby?
    var notes: [NoteOut]?
    var measurements: [MeasureOut]?
    var milestones: [MilestoneOut]?
    var growthFlags: [String]?
    var medications: [MedOut]? = nil
    var firsts: [FirstOut]? = nil
}

enum Exporter {
    static func build(_ data: AppData) -> ExportFile? {
        guard let cfg = data.config else { return nil }
        let now = Date()
        let notes = data.notes.sorted { $0.at < $1.at }.map { n in
            ExportFile.NoteOut(id: n.id, at: Fmt.stamp(n.at), ageDays: Cal.days(from: cfg.birth, to: n.at), text: n.text, tags: n.tags, tempF: n.tempF, tempMethod: n.tempMethod)
        }
        let ms = Growth.rows(cfg, data.measures).map { r in
            ExportFile.MeasureOut(id: r.m.id, date: Fmt.ymd(r.m.date), ageDays: r.day, kind: r.m.kind.rawValue, value: r.m.value, unit: r.m.kind == .weight ? "g" : "cm", source: r.m.source, note: r.m.note, whoZ: (r.z * 1000).rounded() / 1000, whoPercentile: (WHO.phi(r.z) * 1000).rounded() / 10)
        }
        let miles = BabyContent.milestones.map { it in
            ExportFile.MilestoneOut(id: it.id, checkpointMonths: it.months, domain: it.domain, item: it.text, firstSeen: data.milestones[it.id].map { Fmt.ymd($0) })
        }
        let iso = ISO8601DateFormatter()
        var out = ExportFile(schema: "baby-tracker/1", exportedAt: iso.string(from: now), exportedLocal: Fmt.stamp(now), ageDays: Cal.days(from: cfg.birth, to: now), app: "ios",
                          baby: .init(birthDate: Fmt.ymd(cfg.birth), gestation: cfg.gestation, sex: "male", birthWeightG: cfg.birthWeightG, birthLengthCm: cfg.birthLengthCm, feeding: cfg.feeding),
                          notes: notes, measurements: ms, milestones: miles, growthFlags: Growth.alerts(cfg, data.measures).map { $0.text })
        out.medications = data.medications.sorted { $0.start < $1.start }.map { m in
            ExportFile.MedOut(id: m.id, name: m.name, dose: m.dose, howOften: m.howOften, start: Fmt.ymd(m.start), end: m.end.map { Fmt.ymd($0) }, note: m.note)
        }
        out.firsts = data.firsts.sorted { $0.date < $1.date }.map { f in
            ExportFile.FirstOut(id: f.id, title: f.title, date: Fmt.ymd(f.date), ageDays: Cal.days(from: cfg.birth, to: f.date), note: f.note)
        }
        return out
    }

    /// Writes the export to a temporary file and returns its URL.
    static func writeFile(_ data: AppData) -> URL? {
        guard let file = build(data) else { return nil }
        let enc = JSONEncoder()
        enc.keyEncodingStrategy = .convertToSnakeCase
        enc.outputFormatting = [.prettyPrinted]
        guard let raw = try? enc.encode(file) else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("baby-log-\(Fmt.ymd(Date())).json")
        do { try raw.write(to: url, options: .atomic) } catch { return nil }
        return url
    }

    /// Merges an export file into the data. Returns the number of entries added.
    static func restore(from raw: Data, into data: inout AppData) throws -> Int {
        let dec = JSONDecoder()
        dec.keyDecodingStrategy = .convertFromSnakeCase
        let f = try dec.decode(ExportFile.self, from: raw)
        guard f.schema == "baby-tracker/1" else { throw CocoaError(.fileReadCorruptFile) }
        var added = 0
        for n in f.notes ?? [] where !data.notes.contains(where: { $0.id == n.id }) {
            guard let at = Fmt.parseStamp(n.at) else { continue }
            data.notes.append(Note(id: n.id, at: at, text: n.text, tags: n.tags ?? [], tempF: n.tempF, tempMethod: n.tempMethod, created: at))
            added += 1
        }
        for m in f.measurements ?? [] where !m.id.hasPrefix("birth") && !data.measures.contains(where: { $0.id == m.id }) {
            guard let d = Fmt.parseYMD(m.date), let k = MeasureKind(rawValue: m.kind) else { continue }
            data.measures.append(BodyMeasure(id: m.id, date: d, kind: k, value: m.value, source: m.source, note: m.note ?? ""))
            added += 1
        }
        let known = Set(BabyContent.milestones.map { $0.id })
        for x in f.milestones ?? [] where data.milestones[x.id] == nil && known.contains(x.id) {
            if let s = x.firstSeen, let d = Fmt.parseYMD(s) {
                data.milestones[x.id] = d
                if let item = BabyContent.milestones.first(where: { $0.id == x.id }), !data.firsts.contains(where: { $0.id == "ms-" + x.id }) {
                    data.firsts.append(FirstEntry(id: "ms-" + x.id, title: item.text, date: d))
                }
                added += 1
            }
        }
        for m in f.medications ?? [] where !data.medications.contains(where: { $0.id == m.id }) {
            guard let st = Fmt.parseYMD(m.start) else { continue }
            data.medications.append(Medication(id: m.id, name: m.name, dose: m.dose ?? "", howOften: m.howOften ?? "", start: st, end: m.end.flatMap { Fmt.parseYMD($0) }, note: m.note ?? ""))
            added += 1
        }
        for x in f.firsts ?? [] where !data.firsts.contains(where: { $0.id == x.id }) {
            guard let d = Fmt.parseYMD(x.date) else { continue }
            data.firsts.append(FirstEntry(id: x.id, title: x.title, date: d, note: x.note ?? ""))
            added += 1
        }
        if data.config == nil, let b = f.baby, let bd = Fmt.parseYMD(b.birthDate), let bw = b.birthWeightG {
            data.config = BabyConfig(birth: bd, birthWeightG: bw, birthLengthCm: b.birthLengthCm, gestation: b.gestation ?? "", feeding: b.feeding ?? "exclusively breastfed")
        }
        return added
    }
}
