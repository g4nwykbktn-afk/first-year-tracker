import Foundation
import SwiftUI
import UIKit

// MARK: - Data

struct BabyConfig: Codable, Equatable {
    var birth: Date
    var birthWeightG: Double
    var birthLengthCm: Double?
    var gestation: String
    var feeding: String
}

struct Note: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var at: Date
    var text: String
    var tags: [String] = []
    var tempF: Double? = nil
    var tempMethod: String? = nil
    var created: Date = Date()
}

enum MeasureKind: String, Codable, CaseIterable, Identifiable {
    case weight, length, head
    var id: String { rawValue }
    var title: String {
        switch self {
        case .weight: return "Weight"
        case .length: return "Length"
        case .head: return "Head"
        }
    }
}

struct BodyMeasure: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var date: Date
    var kind: MeasureKind
    /// grams for weight, centimetres for length and head
    var value: Double
    /// "clinic" or "home"
    var source: String
    var note: String = ""
}

struct Medication: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var name: String
    var dose: String = ""
    var howOften: String = ""
    var start: Date
    /// nil while he is still taking it
    var end: Date? = nil
    var note: String = ""
}

struct FirstEntry: Codable, Identifiable, Equatable {
    var id: String = UUID().uuidString
    var title: String
    var date: Date
    var note: String = ""
}

struct AppData: Codable {
    var config: BabyConfig? = nil
    var notes: [Note] = []
    var measures: [BodyMeasure] = []
    /// milestone id -> date first seen (from the first version of the app; kept for the export file)
    var milestones: [String: Date] = [:]
    var lastExport: Date? = nil
    var medications: [Medication] = []
    var firsts: [FirstEntry] = []
    var migratedMilestones: Bool = false
    var fixedBirthDetails: Bool = false

    enum CodingKeys: String, CodingKey {
        case config, notes, measures, milestones, lastExport, medications, firsts, migratedMilestones, fixedBirthDetails
    }

    init() {}

    /// Every field is optional when reading, so data saved by an older version of the app always loads.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        config = try? c.decodeIfPresent(BabyConfig.self, forKey: .config)
        notes = (try? c.decodeIfPresent([Note].self, forKey: .notes)) ?? []
        measures = (try? c.decodeIfPresent([BodyMeasure].self, forKey: .measures)) ?? []
        milestones = (try? c.decodeIfPresent([String: Date].self, forKey: .milestones)) ?? [:]
        lastExport = try? c.decodeIfPresent(Date.self, forKey: .lastExport)
        medications = (try? c.decodeIfPresent([Medication].self, forKey: .medications)) ?? []
        firsts = (try? c.decodeIfPresent([FirstEntry].self, forKey: .firsts)) ?? []
        migratedMilestones = (try? c.decodeIfPresent(Bool.self, forKey: .migratedMilestones)) ?? false
        fixedBirthDetails = (try? c.decodeIfPresent(Bool.self, forKey: .fixedBirthDetails)) ?? false
    }

    /// One-time updates when the simpler version first opens.
    mutating func upgrade() {
        if !migratedMilestones {
            for (mid, d) in milestones where !firsts.contains(where: { $0.id == "ms-" + mid }) {
                if let item = BabyContent.milestones.first(where: { $0.id == mid }) {
                    firsts.append(FirstEntry(id: "ms-" + mid, title: item.text, date: d))
                }
            }
            migratedMilestones = true
        }
        if !fixedBirthDetails {
            // The first version saved the wrong birthday (Dec 7) and birth weight. Fix only that exact mistake.
            if var c = config, Fmt.ymd(c.birth) == "2026-12-07", abs(c.birthWeightG - 3799) < 30 {
                c.birth = Fmt.parseYMD("2026-12-03") ?? c.birth
                c.birthWeightG = 3856
                c.gestation = "38w3d"
                if c.birthLengthCm == nil { c.birthLengthCm = 52.1 }
                config = c
            }
            fixedBirthDetails = true
        }
    }
}

extension JSONEncoder {
    static var app: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }
}

extension JSONDecoder {
    static var app: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }
}

/// Everything is saved as one JSON file in the app's Documents folder on the phone.
final class Store: ObservableObject {
    @Published var data: AppData {
        didSet { save() }
    }
    private let url: URL

    init() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        url = dir.appendingPathComponent("first-year-data.json")
        if let raw = try? Data(contentsOf: url), let decoded = try? JSONDecoder.app.decode(AppData.self, from: raw) {
            // Keep a copy of the data exactly as the older version left it, before any one-time update.
            let backup = dir.appendingPathComponent("first-year-data-before-simple.json")
            if !FileManager.default.fileExists(atPath: backup.path) { try? raw.write(to: backup, options: .atomic) }
            var d = decoded
            d.upgrade()
            data = d
            save()
        } else {
            data = AppData()
        }
    }

    func save() {
        if let raw = try? JSONEncoder.app.encode(data) {
            try? raw.write(to: url, options: [.atomic, .completeFileProtection])
        }
    }
}

// MARK: - Dates

enum Cal {
    static var cal: Calendar { Calendar.current }
    static func day0(_ d: Date) -> Date { cal.startOfDay(for: d) }
    static func days(from a: Date, to b: Date) -> Int {
        cal.dateComponents([.day], from: day0(a), to: day0(b)).day ?? 0
    }
    static func add(days n: Int, to d: Date) -> Date {
        cal.date(byAdding: .day, value: n, to: day0(d)) ?? d
    }
    static func add(months n: Int, to d: Date) -> Date {
        cal.date(byAdding: .month, value: n, to: day0(d)) ?? d
    }
    /// Whole months completed between birth and the given date.
    static func monthsOld(birth: Date, at d: Date) -> Int {
        var m = 0
        while m < 36 && add(months: m + 1, to: birth) <= day0(d) { m += 1 }
        return m
    }
}

enum Fmt {
    private static func f(_ pattern: String, posix: Bool = false) -> DateFormatter {
        let df = DateFormatter()
        if posix { df.locale = Locale(identifier: "en_US_POSIX") }
        df.dateFormat = pattern
        return df
    }
    static func short(_ d: Date) -> String {
        let sameYear = Calendar.current.isDate(d, equalTo: Date(), toGranularity: .year)
        return f(sameYear ? "MMM d" : "MMM d, yyyy").string(from: d)
    }
    static func long(_ d: Date) -> String { f("MMM d, yyyy").string(from: d) }
    static func monthYear(_ d: Date) -> String { f("MMM yyyy").string(from: d) }
    static func weekday(_ d: Date) -> String { f("EEEE, MMMM d").string(from: d) }
    static func time(_ d: Date) -> String { f("h:mm a").string(from: d) }
    static func ymd(_ d: Date) -> String { f("yyyy-MM-dd", posix: true).string(from: d) }
    static func stamp(_ d: Date) -> String { f("yyyy-MM-dd'T'HH:mm", posix: true).string(from: d) }
    static func parseYMD(_ s: String) -> Date? { f("yyyy-MM-dd", posix: true).date(from: s) }
    static func parseStamp(_ s: String) -> Date? { f("yyyy-MM-dd'T'HH:mm", posix: true).date(from: s) }

    static func lbOz(_ grams: Double) -> String {
        let totalOz = grams / 28.3495
        var lb = Int(totalOz / 16)
        var oz = Int((totalOz - Double(lb) * 16).rounded())
        if oz == 16 { lb += 1; oz = 0 }
        return "\(lb) lb \(oz) oz"
    }
    static func inches(_ cm: Double) -> String { String(format: "%.1f in", cm / 2.54) }
    static func ordinal(_ n: Int) -> String {
        let v = n % 100
        if v >= 11 && v <= 13 { return "\(n)th" }
        switch n % 10 {
        case 1: return "\(n)st"
        case 2: return "\(n)nd"
        case 3: return "\(n)rd"
        default: return "\(n)th"
        }
    }
    static func percentile(_ z: Double) -> String {
        let p = WHO.phi(z) * 100
        if p < 1 { return "<1st" }
        if p > 99 { return ">99th" }
        return ordinal(Int(p.rounded()))
    }
}

// MARK: - Colours

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255, alpha: 1)
    }
}

extension Color {
    static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor(dynamicProvider: { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        }))
    }
    static let fySky = dyn(0xd9ecf8, 0x16293a)
    static let fyBlue = dyn(0x1f4f78, 0x8cc3ec)
    static let fyInk = dyn(0x18222d, 0xe8eef4)
    static let fyMute = dyn(0x5b6977, 0x9fb0bf)
    static let fyCard = dyn(0xf5f9fc, 0x132130)
    static let fyLine = dyn(0xe3e9ef, 0x233445)
    static let fyCoral = dyn(0xc8432b, 0xff8a73)
    static let fyCoralBG = dyn(0xfdece8, 0x3a1d18)
    static let fyAmber = dyn(0x8a5a00, 0xf2c46b)
    static let fyAmberBG = dyn(0xfff4dc, 0x33290f)
    static let fyGreen = dyn(0x2f6b4f, 0x8fd3b0)
}
