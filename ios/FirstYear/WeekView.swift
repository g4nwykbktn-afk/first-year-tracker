import SwiftUI

struct WeekView: View {
    @EnvironmentObject var store: Store
    let cfg: BabyConfig
    @State private var viewWeek: Int = -1
    @State private var cpSel: Int? = nil
    @State private var editingDetails = false
    @State private var addingMeasure = false

    private var content: BabyContent { BabyContent(config: cfg) }
    private var today: Int { content.dayOf(Date()) }

    var body: some View {
        let c = content
        let week = viewWeek < 0 ? max(0, today / 7) : viewWeek
        let ws = week * 7, we = ws + 6
        let cp = c.checkpoints.first(where: { $0.months == cpSel }) ?? c.nextCheckpoint(fromDay: ws)
        let items = BabyContent.milestones.filter { $0.months == cp.months }
        let seen = items.filter { store.data.milestones[$0.id] != nil }.count
        let wt = c.weekText(week)

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header(c)
                    Button { addingMeasure = true } label: {
                        Label("Add today's weight, length or head", systemImage: "ruler")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.fyBlue)
                    HStack {
                        Button("‹ Week") { viewWeek = max(0, week - 1); cpSel = nil }.disabled(week <= 0)
                        Button("This week") { viewWeek = -1; cpSel = nil }
                        Button("Week ›") { viewWeek = min(52, week + 1); cpSel = nil }.disabled(week >= 52)
                    }
                    .buttonStyle(.bordered)
                    Text("Week \(week): \(Fmt.short(c.date(day: ws))) to \(Fmt.short(c.date(day: we)))")
                        .font(.subheadline).foregroundColor(.fyMute)

                    HStack(spacing: 16) {
                        Ring(seen: seen, total: items.count)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Working toward \(cp.label)").font(.title3.bold())
                            Text(cpSubtitle(cp)).font(.subheadline).foregroundColor(.fyMute)
                        }
                    }
                    Picker("Checkpoint", selection: Binding(get: { cp.months }, set: { cpSel = $0 })) {
                        ForEach(c.checkpoints) { k in Text("\(k.months)m").tag(k.months) }
                    }
                    .pickerStyle(.segmented)
                    Text("Each item is something 75% or more of babies do by this date (CDC/AAP 2022). Many do it weeks earlier. Tick it the day you first see it.")
                        .font(.footnote).foregroundColor(.fyMute)

                    if today >= cp.day && seen < items.count {
                        Banner(level: .info, text: "\(items.count - seen) not ticked yet. Worth mentioning at the \(cp.label) visit: missing an item is a reason to ask about developmental screening, not a diagnosis. About 1 in 4 typical babies is still working on any given item.")
                    }

                    milestoneList(items)

                    HStack {
                        Text("Week \(week)").font(.title2.bold())
                        Text(wt.anchor ? "Evidence anchor" : "Between checkpoints")
                            .font(.caption.bold())
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .overlay(Capsule().stroke(wt.anchor ? Color.fyBlue : Color.fyLine))
                            .foregroundColor(wt.anchor ? Color.fyBlue : Color.fyMute)
                    }
                    .padding(.top, 8)
                    weekCard(c, wt, ws: ws, we: we)
                    ForEach(c.reminders.filter { $0.from <= we && $0.to >= ws }) { r in
                        Banner(level: r.level, text: r.text)
                    }
                }
                .padding()
                .padding(.bottom, 70)
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $editingDetails) { NavigationStack { SetupView(existing: cfg) }.environmentObject(store) }
            .sheet(isPresented: $addingMeasure) { MeasureForm(cfg: cfg).environmentObject(store) }
        }
    }

    private func cpSubtitle(_ cp: Checkpoint) -> String {
        let left = cp.day - today
        let when = left > 0 ? "\(left) days to go" : (left == 0 ? "today" : "passed \(-left) days ago")
        return "Checkpoint \(Fmt.long(cp.date)) · \(when). Progress, not a test."
    }

    @ViewBuilder private func header(_ c: BabyContent) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(Fmt.weekday(Date())).font(.subheadline).foregroundColor(.fyMute)
                    Text(today < 0 ? "Before birth" : "Week \(today / 7), day \(today % 7)").font(.largeTitle.bold())
                    Text(ageLine(c)).font(.subheadline).foregroundColor(.fyMute)
                    Button { editingDetails = true } label: {
                        Label("Baby details", systemImage: "pencil").font(.subheadline.bold())
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(.fyBlue)
                }
                Spacer()
                BowEmblem().frame(width: 72, height: 72)
            }
            YearTrack(today: today, viewStart: (viewWeek < 0 ? max(0, today / 7) : viewWeek) * 7, checkpoints: c.checkpoints)
        }
        .padding(14)
        .background(Color.fySky)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func ageLine(_ c: BabyContent) -> String {
        let mo = Cal.monthsOld(birth: cfg.birth, at: Date())
        var s = "\(today) days old"
        if mo >= 1 { s += " · \(mo) month\(mo == 1 ? "" : "s")" }
        s += " · born \(Fmt.long(cfg.birth))"
        if !cfg.gestation.isEmpty { s += " at \(cfg.gestation)" }
        return s
    }

    @ViewBuilder private func milestoneList(_ items: [MilestoneItem]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { idx, it in
                if idx == 0 || items[idx - 1].domain != it.domain {
                    Text(it.domain).font(.caption.bold()).foregroundColor(.fyMute).padding(.top, 12).padding(.bottom, 4)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Toggle(isOn: Binding(
                        get: { store.data.milestones[it.id] != nil },
                        set: { on in store.data.milestones[it.id] = on ? Cal.day0(Date()) : nil }
                    )) { Text(it.text) }
                    .toggleStyle(CheckToggleStyle())
                    if let d = store.data.milestones[it.id] {
                        DatePicker("First seen", selection: Binding(
                            get: { d },
                            set: { store.data.milestones[it.id] = Cal.day0($0) }
                        ), in: cfg.birth...Date(), displayedComponents: .date)
                        .font(.footnote)
                        .foregroundColor(.fyGreen)
                        .padding(.leading, 34)
                    }
                }
                .padding(.vertical, 8)
                Divider()
            }
        }
    }

    @ViewBuilder private func weekCard(_ c: BabyContent, _ wt: WeekText, ws: Int, we: Int) -> some View {
        let mid = Double(ws + 3)
        let med = WHO.value(.weight, day: mid, z: 0) * 1000
        let lo = WHO.value(.weight, day: mid, z: -1.881) * 1000
        let hi = WHO.value(.weight, day: mid, z: 1.881) * 1000
        let vis = c.visits.filter { $0.0 >= ws - 2 && $0.0 <= we + 2 }
        VStack(alignment: .leading, spacing: 10) {
            section("Development", wt.development)
            if !wt.feeding.isEmpty { section("Feeding and sleep", wt.feeding) }
            if !wt.care.isEmpty { section("Care and visits", wt.care) }
            if !vis.isEmpty {
                section("Visit", vis.map { "\($0.1) around \(Fmt.short(c.date(day: $0.0)))" }.joined(separator: "; ") + ". Ask your pediatrician which vaccines are due.")
            }
            section("WHO weight for boys this week", "Median \(Fmt.lbOz(med)) (\(String(format: "%.2f", med / 1000)) kg); normal range \(Fmt.lbOz(lo)) to \(Fmt.lbOz(hi)) (3rd to 97th percentile).")
            Text(wt.anchor ? "Based on an official checklist, guideline or dataset at this age." : "Placed between monthly anchors; no source sets milestones week by week.")
                .font(.footnote).foregroundColor(.fyMute)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.fyCard)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func section(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.subheadline.bold())
            Text(body).font(.body)
        }
    }
}
