import SwiftUI
import UIKit

/// The bow-and-arrow emblem (same drawing as the app icon).
struct BowEmblem: View {
    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height) / 64
            func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x * s, y: y * s) }
            var bow = Path()
            bow.move(to: p(20, 5))
            bow.addQuadCurve(to: p(20, 59), control: p(54, 32))
            ctx.stroke(bow, with: .color(.fyBlue), style: StrokeStyle(lineWidth: 4.5 * s, lineCap: .round))
            var string = Path()
            string.move(to: p(20, 5)); string.addLine(to: p(20, 59))
            ctx.stroke(string, with: .color(.fyMute), lineWidth: 1.5 * s)
            var shaft = Path()
            shaft.move(to: p(11, 32)); shaft.addLine(to: p(56, 32))
            ctx.stroke(shaft, with: .color(.fyInk), lineWidth: 2.5 * s)
            var head = Path()
            head.move(to: p(62, 32)); head.addLine(to: p(52, 26.5)); head.addLine(to: p(54.5, 32)); head.addLine(to: p(52, 37.5)); head.closeSubpath()
            ctx.fill(head, with: .color(.fyCoral))
            var fl = Path()
            for x in [15.0, 20.0] {
                fl.move(to: p(x, 32)); fl.addLine(to: p(x - 5, 26))
                fl.move(to: p(x, 32)); fl.addLine(to: p(x - 5, 38))
            }
            ctx.stroke(fl, with: .color(.fyCoral), style: StrokeStyle(lineWidth: 2.5 * s, lineCap: .round))
        }
        .accessibilityHidden(true)
    }
}

/// The year as an arrow's flight: fletching at birth, small targets at 2/4/6/9 months, a bullseye at 1 year.
struct YearTrack: View {
    let today: Int
    let viewStart: Int
    let checkpoints: [Checkpoint]

    var body: some View {
        Canvas { ctx, size in
            let left: CGFloat = 22, right: CGFloat = 18
            let w = size.width - left - right
            let y: CGFloat = 18
            func x(_ day: Int) -> CGFloat { left + CGFloat(max(0, min(365, day))) / 365 * w }
            // fletching
            var fl = Path()
            for fx in [left - 2, left - 9, left - 16] {
                fl.move(to: CGPoint(x: fx, y: y)); fl.addLine(to: CGPoint(x: fx - 5, y: y - 6))
                fl.move(to: CGPoint(x: fx, y: y)); fl.addLine(to: CGPoint(x: fx - 5, y: y + 6))
            }
            ctx.stroke(fl, with: .color(.fyCoral), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            // rail and flight so far
            ctx.fill(Path(roundedRect: CGRect(x: left, y: y - 1.5, width: w, height: 3), cornerRadius: 1.5), with: .color(Color.fyBlue.opacity(0.2)))
            ctx.fill(Path(roundedRect: CGRect(x: left, y: y - 1.5, width: x(today) - left, height: 3), cornerRadius: 1.5), with: .color(.fyInk))
            // viewed week
            let vx = x(viewStart), vw = max(4, x(viewStart + 7) - vx)
            ctx.stroke(Path(roundedRect: CGRect(x: vx, y: y - 8, width: vw, height: 16), cornerRadius: 4), with: .color(Color.fyInk.opacity(0.5)), lineWidth: 1.5)
            // checkpoints
            for c in checkpoints {
                let cx = x(c.day)
                if c.months == 12 {
                    for (i, r) in [16.0, 12.0, 8.0, 4.0].enumerated() {
                        ctx.fill(Path(ellipseIn: CGRect(x: cx - r, y: y - r, width: r * 2, height: r * 2)), with: .color(i % 2 == 0 ? Color.fyCoral : Color.white))
                    }
                    ctx.draw(Text("1 yr").font(.caption.bold()).foregroundColor(.fyBlue), at: CGPoint(x: min(cx, size.width - 16), y: y + 28))
                } else {
                    let done = today >= c.day
                    ctx.fill(Path(ellipseIn: CGRect(x: cx - 9, y: y - 9, width: 18, height: 18)), with: .color(done ? Color.fyBlue : Color.fyCard))
                    ctx.stroke(Path(ellipseIn: CGRect(x: cx - 9, y: y - 9, width: 18, height: 18)), with: .color(.fyBlue), lineWidth: 3)
                    ctx.fill(Path(ellipseIn: CGRect(x: cx - 2.5, y: y - 2.5, width: 5, height: 5)), with: .color(done ? Color.fyCard : Color.fyBlue))
                    ctx.draw(Text("\(c.months)m").font(.caption.bold()).foregroundColor(.fyBlue), at: CGPoint(x: cx, y: y + 24))
                }
            }
            // arrowhead = today
            let ax = x(today)
            var head = Path()
            head.move(to: CGPoint(x: ax + 12, y: y)); head.addLine(to: CGPoint(x: ax - 3, y: y - 8)); head.addLine(to: CGPoint(x: ax - 3, y: y + 8)); head.closeSubpath()
            ctx.fill(head, with: .color(.fyCoral))
        }
        .frame(height: 52)
        .accessibilityLabel("Year track: day \(today) of 365")
    }
}

struct Banner: View {
    let level: Level
    let text: String
    var body: some View {
        Text(text)
            .font(.subheadline)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(bg)
            .overlay(alignment: .leading) { Rectangle().fill(edge).frame(width: 4) }
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }
    private var bg: Color {
        switch level {
        case .warn: return .fyCoralBG
        case .info: return .fyAmberBG
        case .plain: return .fyCard
        }
    }
    private var edge: Color {
        switch level {
        case .warn: return .fyCoral
        case .info: return .fyAmber
        case .plain: return .fyBlue
        }
    }
}

struct CheckToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: configuration.isOn ? "checkmark.square.fill" : "square")
                    .font(.title3)
                    .foregroundColor(.fyBlue)
                configuration.label
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
        }
        .buttonStyle(.plain)
    }
}

struct Ring: View {
    let seen: Int
    let total: Int
    var body: some View {
        let frac = total > 0 ? Double(seen) / Double(total) : 0
        ZStack {
            Circle().stroke(Color.fyLine, lineWidth: 11)
            Circle().trim(from: 0, to: frac)
                .stroke(Color.fyBlue, style: StrokeStyle(lineWidth: 11, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(seen)/\(total)").font(.title2.bold())
                Text("seen").font(.caption).foregroundColor(.fyMute)
            }
        }
        .frame(width: 96, height: 96)
    }
}

/// Simple wrapping row of tag chips.
struct TagPicker: View {
    let all: [String]
    @Binding var selected: [String]
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(all, id: \.self) { t in
                let on = selected.contains(t)
                Button {
                    if on { selected.removeAll { $0 == t } } else { selected.append(t) }
                } label: {
                    Text(t)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(on ? Color.fyBlue : Color.fyCard)
                        .foregroundColor(on ? Color(UIColor.systemBackground) : Color.primary)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.fyLine))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

func parseNumber(_ s: String) -> Double? {
    let t = s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
    guard let v = Double(t), v > 0 else { return nil }
    return v
}
