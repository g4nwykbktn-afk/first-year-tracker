import Foundation

struct MeasureRow: Identifiable {
    let m: BodyMeasure
    let day: Int
    let z: Double
    let isBirth: Bool
    var id: String { m.id }
}

struct GrowthAlert: Identifiable {
    let id = UUID()
    let level: Level
    let text: String
}

enum Growth {
    static func birthRows(_ cfg: BabyConfig) -> [BodyMeasure] {
        var r = [BodyMeasure(id: "birth-w", date: cfg.birth, kind: .weight, value: cfg.birthWeightG, source: "clinic", note: "Birth")]
        if let l = cfg.birthLengthCm {
            r.append(BodyMeasure(id: "birth-l", date: cfg.birth, kind: .length, value: l, source: "clinic", note: "Birth"))
        }
        return r
    }

    static func rows(_ cfg: BabyConfig, _ measures: [BodyMeasure]) -> [MeasureRow] {
        let all = birthRows(cfg) + measures
        return all.map { m in
            let day = Cal.days(from: cfg.birth, to: m.date)
            return MeasureRow(m: m, day: day, z: WHO.z(m.kind, day: day, value: WHO.whoUnits(m)), isBirth: m.id.hasPrefix("birth"))
        }.sorted { a, b in a.day != b.day ? a.day < b.day : a.m.id < b.m.id }
    }

    /// Rules from the research: >10% early loss, regain by day 14/21, z < -2,
    /// NICE NG75 drift confirmed on two consecutive clinic weights, implausible values.
    static func alerts(_ cfg: BabyConfig, _ measures: [BodyMeasure]) -> [GrowthAlert] {
        var out: [GrowthAlert] = []
        let all = rows(cfg, measures)
        let w = all.filter { $0.m.kind == .weight }
        let bw = cfg.birthWeightG
        for r in all where abs(r.z) > 5 {
            out.append(GrowthAlert(level: .info, text: "The \(r.m.kind.rawValue) on \(Fmt.short(r.m.date)) is far outside the WHO range. Likely a typing or unit error; check it."))
        }
        for r in w where r.day > 0 && r.day <= 21 {
            let loss = (bw - r.m.value) / bw
            if loss > 0.10 {
                out.append(GrowthAlert(level: .warn, text: "Weight on \(Fmt.short(r.m.date)) is \(String(format: "%.1f", loss * 100))% below birth weight. Over 10% needs evaluation: contact your pediatrician today."))
            }
        }
        if let last = w.filter({ $0.day > 0 }).last {
            if last.day >= 14 && last.day <= 35 && last.m.value < bw {
                if last.day >= 21 {
                    out.append(GrowthAlert(level: .warn, text: "Latest weight (\(Fmt.short(last.m.date))) is still below birth weight at day \(last.day). Contact your pediatrician (NICE: assess if not regained by 3 weeks)."))
                } else {
                    out.append(GrowthAlert(level: .info, text: "Latest weight (\(Fmt.short(last.m.date))) is still below birth weight at day \(last.day). Mention it promptly; most babies regain by day 14 and nearly all by day 21."))
                }
            }
            if last.z < -2 {
                out.append(GrowthAlert(level: .warn, text: "Latest weight is below the 2nd percentile. Contact your pediatrician."))
            }
        }
        let clinic = w.filter { $0.m.source == "clinic" && $0.day >= 10 }
        if clinic.count >= 2 {
            let base = clinic[0].z
            let thr = base < -1.34 ? 0.67 : (base > 1.34 ? 2.0 : 1.34)
            let a = clinic[clinic.count - 2], b = clinic[clinic.count - 1]
            let dropA = base - a.z >= thr, dropB = base - b.z >= thr
            if dropA && dropB {
                out.append(GrowthAlert(level: .warn, text: "Weight has fallen \(String(format: "%.2f", base - b.z)) z from his 2-week baseline on two clinic visits in a row (threshold \(thr) z, NICE NG75). Bring this up with your pediatrician now."))
            } else if dropB {
                out.append(GrowthAlert(level: .info, text: "The latest clinic weight is well below his 2-week baseline percentile. One reading is not a trend: recheck at the next visit."))
            }
            if b.z - base > 0.67 {
                out.append(GrowthAlert(level: .plain, text: "Weight has moved up more than one percentile band since his 2-week baseline. Informational only: mention at the next visit."))
            }
        }
        return out
    }
}
