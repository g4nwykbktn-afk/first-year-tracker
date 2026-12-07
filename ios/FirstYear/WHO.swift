import Foundation

/// WHO growth standards for boys (birth to 400 days), LMS method.
enum WHO {
    static let weight: [[Double]] = parse(WHO_WEI)
    static let length: [[Double]] = parse(WHO_LEN).map { [1, $0[0], $0[1]] }
    static let head: [[Double]] = parse(WHO_HC).map { [1, $0[0], $0[1]] }

    private static func parse(_ s: String) -> [[Double]] {
        s.split(separator: "|").map { row in row.split(separator: ",").map { Double($0) ?? 0 } }
    }

    static func table(_ k: MeasureKind) -> [[Double]] {
        switch k {
        case .weight: return weight
        case .length: return length
        case .head: return head
        }
    }

    static func lms(_ k: MeasureKind, day: Double) -> (l: Double, m: Double, s: Double) {
        let t = table(k)
        let d = max(0, min(Double(t.count - 1), day))
        let i = Int(d.rounded(.down))
        let f = d - Double(i)
        let a = t[i]
        let b = t[min(i + 1, t.count - 1)]
        return (a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f)
    }

    /// value: kg for weight, cm for length and head.
    static func z(_ k: MeasureKind, day: Int, value y: Double) -> Double {
        let p = lms(k, day: Double(day))
        func raw(_ v: Double) -> Double {
            abs(p.l) < 1e-9 ? log(v / p.m) / p.s : (pow(v / p.m, p.l) - 1) / (p.l * p.s)
        }
        var zz = raw(y)
        if k == .weight && abs(zz) > 3 {
            // WHO restricted application of the LMS method beyond +/-3 SD.
            func at(_ zz: Double) -> Double { p.m * pow(1 + p.l * p.s * zz, 1 / p.l) }
            if zz > 3 {
                let s3 = at(3), d = s3 - at(2)
                zz = 3 + (y - s3) / d
            } else {
                let s3 = at(-3), d = at(-2) - s3
                zz = -3 + (y - s3) / d
            }
        }
        return zz
    }

    static func value(_ k: MeasureKind, day: Double, z: Double) -> Double {
        let p = lms(k, day: day)
        if abs(p.l) < 1e-9 { return p.m * exp(p.s * z) }
        return p.m * pow(1 + p.l * p.s * z, 1 / p.l)
    }

    static func phi(_ z: Double) -> Double { 0.5 * (1 + erf(z / 2.0.squareRoot())) }

    /// Value of a stored measurement in WHO units (kg or cm).
    static func whoUnits(_ m: BodyMeasure) -> Double { m.kind == .weight ? m.value / 1000 : m.value }
}
