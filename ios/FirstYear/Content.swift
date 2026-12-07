import Foundation

struct Checkpoint: Identifiable, Hashable {
    let months: Int
    let date: Date
    let day: Int
    var id: Int { months }
    var label: String { "\(months) months" }
}

struct MilestoneItem: Identifiable, Hashable {
    let id: String       // e.g. "m2-1" (same ids as the web version's export)
    let months: Int
    let domain: String
    let text: String
}

enum Level { case plain, info, warn }

struct Reminder: Identifiable {
    let id = UUID()
    let from: Int
    let to: Int
    let level: Level
    let text: String
}

struct WeekText {
    let anchor: Bool
    let development: String
    let feeding: String
    let care: String
}

/// All dated, evidence-based content, computed from the birth date.
struct BabyContent {
    let birth: Date
    let birthWeightG: Double

    init(config: BabyConfig) {
        birth = Cal.day0(config.birth)
        birthWeightG = config.birthWeightG
    }

    func dayOf(_ d: Date) -> Int { Cal.days(from: birth, to: d) }
    func date(day n: Int) -> Date { Cal.add(days: n, to: birth) }
    func D(_ n: Int) -> String { Fmt.short(date(day: n)) }
    func DM(_ m: Int) -> String { Fmt.short(Cal.add(months: m, to: birth)) }
    func Dm(_ months: Double) -> String { D(Int((months * 30.4375).rounded())) }
    func MY(_ months: Double) -> String { Fmt.monthYear(date(day: Int((months * 30.4375).rounded()))) }

    var checkpoints: [Checkpoint] {
        [2, 4, 6, 9, 12].map { m in
            let d = Cal.add(months: m, to: birth)
            return Checkpoint(months: m, date: d, day: dayOf(d))
        }
    }

    func nextCheckpoint(fromDay day: Int) -> Checkpoint {
        checkpoints.first(where: { $0.day >= day }) ?? checkpoints[checkpoints.count - 1]
    }

    // MARK: Milestones (CDC/AAP 2022 checklists; each is something 75%+ of babies do by that age)

    static let milestoneSource: [(Int, [(String, [String])])] = [
        (2, [("Social", ["Calms down when spoken to or picked up", "Looks at your face", "Seems happy to see you when you walk up", "Smiles when you talk to or smile at him"]),
             ("Language", ["Makes sounds other than crying", "Reacts to loud sounds"]),
             ("Cognitive", ["Watches you as you move", "Looks at a toy for several seconds"]),
             ("Movement", ["Holds head up when on tummy", "Moves both arms and both legs", "Opens hands briefly"])]),
        (4, [("Social", ["Smiles on his own to get your attention", "Chuckles when you try to make him laugh", "Looks at you, moves, or makes sounds to get or keep your attention"]),
             ("Language", ["Makes sounds like \"oooo\", \"aahh\" (cooing)", "Makes sounds back when you talk to him", "Turns head toward the sound of your voice"]),
             ("Cognitive", ["If hungry, opens mouth when he sees breast or bottle", "Looks at his hands with interest"]),
             ("Movement", ["Holds head steady without support when you are holding him", "Holds a toy when you put it in his hand", "Uses his arm to swing at toys", "Brings hands to mouth", "Pushes up onto elbows/forearms when on tummy"])]),
        (6, [("Social", ["Knows familiar people", "Likes to look at himself in a mirror", "Laughs"]),
             ("Language", ["Takes turns making sounds with you", "Blows \"raspberries\"", "Makes squealing noises"]),
             ("Cognitive", ["Puts things in his mouth to explore them", "Reaches to grab a toy he wants", "Closes lips to show he doesn't want more food"]),
             ("Movement", ["Rolls from tummy to back", "Pushes up with straight arms when on tummy", "Leans on his hands to support himself when sitting"])]),
        (9, [("Social", ["Is shy, clingy, or fearful around strangers", "Shows several facial expressions (happy, sad, angry, surprised)", "Looks when you call his name", "Reacts when you leave", "Smiles or laughs when you play peek-a-boo"]),
             ("Language", ["Makes a lot of different sounds like \"mamamama\" and \"babababa\"", "Lifts arms up to be picked up"]),
             ("Cognitive", ["Looks for objects when dropped out of sight", "Bangs two things together"]),
             ("Movement", ["Gets to a sitting position by himself", "Moves things from one hand to the other", "Uses fingers to \"rake\" food towards himself", "Sits without support"])]),
        (12, [("Social", ["Plays games with you, like pat-a-cake"]),
              ("Language", ["Waves \"bye-bye\"", "Calls a parent \"mama\" or \"dada\" or another special name", "Understands \"no\" (pauses or stops when you say it)"]),
              ("Cognitive", ["Puts something in a container, like a block in a cup", "Looks for things he sees you hide"]),
              ("Movement", ["Pulls up to stand", "Walks, holding on to furniture", "Drinks from a cup without a lid, as you hold it", "Picks things up between thumb and pointer finger"])])
    ]

    static let milestones: [MilestoneItem] = {
        var out: [MilestoneItem] = []
        for (m, groups) in milestoneSource {
            var i = 0
            for (dom, items) in groups {
                for t in items {
                    i += 1
                    out.append(MilestoneItem(id: "m\(m)-\(i)", months: m, domain: dom, text: t))
                }
            }
        }
        return out
    }()

    // MARK: Weeks 0-13

    var weeks: [WeekText] {
        [
            WeekText(anchor: true, development: "Newborn reflexes: rooting, sucking, grasp, startle (Moro), stepping. Focuses best 8 to 12 inches away and prefers faces and high contrast. Head needs full support.", feeding: "8 to 12 or more feeds in 24 hours, every 1 to 3 hours. Diapers: about as many wet and dirty as his day of life through day 3, then 6 or more wet. Stools turn mustard-yellow by about day 4 to 5. Vitamin D 400 IU a day for breastfed babies.", care: "Weight loss usually bottoms out on day 3 to 4. A loss over 10% needs evaluation. First visit at 3 to 5 days (\(D(3)) to \(D(5)))."),
            WeekText(anchor: true, development: "Jerky movements and fisted hands. Turns head side to side on his tummy.", feeding: "About 6 or more wet diapers and several yellow stools a day. Cluster feeding is normal.", care: "Keep the cord stump dry. Newborn rashes such as erythema toxicum and milia come and go."),
            WeekText(anchor: true, development: "Sees light and dark patterns as his pupils widen (about 2 weeks).", feeding: "Cluster feeding is common.", care: "Should be back to birth weight by about day 14 (\(D(14))). Baby acne at 2 to 3 weeks is harmless."),
            WeekText(anchor: true, development: "Social expressiveness rises after about 3 weeks.", feeding: "Fussy crying can start building at 2 to 3 weeks.", care: "Not back to birth weight by day 21 (\(D(21))) means the pediatrician should assess him."),
            WeekText(anchor: true, development: "Briefly focuses on faces. May turn toward familiar voices.", feeding: "Feeds still about 8 to 12 times a day.", care: "1-month visit around \(DM(1)): weight check, hearing screen result, and a check-in on how you are doing."),
            WeekText(anchor: true, development: "Fussier. Crying is heading toward its peak.", feeding: "Crying peaks around weeks 5 to 6, about 2 hours a day on average across studies.", care: "Never shake a baby. It is OK to put him down somewhere safe and step away for a few minutes."),
            WeekText(anchor: false, development: "First social smiles commonly appear at weeks 6 to 8.", feeding: "Crying still near its peak.", care: "No social smile yet is common at this age. The CDC item is due by 2 months."),
            WeekText(anchor: false, development: "Smiles more often. Coos may start.", feeding: "", care: ""),
            WeekText(anchor: true, development: "Smiles at you, looks at faces, holds head up on tummy, makes sounds other than crying, watches you move.", feeding: "Crying usually drops after 8 to 9 weeks.", care: "2-month checkpoint \(DM(2)). Pale stool alert is time-critical through about \(D(60))."),
            WeekText(anchor: true, development: "Follows a moving object with his eyes (about 2 months).", feeding: "", care: "2-month visit around \(DM(2)). Ask your pediatrician what is due."),
            WeekText(anchor: false, development: "Tracking improves. Cooing grows toward the 4-month list.", feeding: "", care: ""),
            WeekText(anchor: false, development: "Looks at his hands. Back-and-forth sounds with you.", feeding: "", care: ""),
            WeekText(anchor: true, development: "Eyes should work together by about 3 months. Bats at objects.", feeding: "", care: "The under-3-months fever rule applies through about \(D(90)) (day 90)."),
            WeekText(anchor: true, development: "Heading toward 4-month items: chuckles, pushes up on forearms.", feeding: "Weight gain slows to about 24 to 27 g (about 1 oz) a day at the WHO median.", care: "Crying usually eases by 3 to 4 months. Stop swaddling once he tries to roll.")
        ]
    }

    // MARK: Months 3-12 (month in progress)

    func month(_ m: Int) -> (String, String, String) {
        switch m {
        case 3: return ("Eyes work together. Bats and swipes at toys. Heading toward the 4-month list: chuckles, coos back, holds head steady, pushes up on forearms.", "Gain slows to about 1 oz a day at the WHO median. Breastfed babies gain more slowly than formula-fed ones after 3 months; that is expected.", "Stop swaddling at the first sign of rolling. Colic usually eases by 3 to 4 months.")
        case 4: return ("4-month items: smiles to get attention, chuckles, coos back, turns to your voice, holds head steady, hands to mouth. The WHO window for sitting alone opens \(Dm(3.8)) and runs to \(Dm(9.2)).", "Total sleep of 12 to 16 hours in 24, including naps, is the guideline from 4 months. AAP recommends iron for breastfed babies from 4 months: ask your pediatrician.", "4-month visit around \(DM(4)). Spit-up often peaks around now. No solids before 4 months.")
        case 5: return ("Laughs, rolls tummy to back, reaches and mouths. Depth perception improves. WHO window for crawling opens \(Dm(5.2)) (some babies never crawl, and that is normal).", "Not solids yet: watch for readiness signs (good head control, sits with support, opens mouth for food, swallows rather than pushes out).", "No ibuprofen under 6 months unless a doctor says so.")
        case 6: return ("6-month items: knows familiar people, laughs, blows raspberries, squeals, reaches for toys, rolls tummy to back, sits leaning on hands.", "Solids at about 6 months when ready, with common allergens (peanut, egg, dairy, wheat, soy, sesame, fish) introduced early, not delayed. Up to 8 oz of water a day once solids start. Sleep training studies only cover 6 months and older.", "6-month visit around \(DM(6)). Room-sharing minimum (6 months) ends. First tooth window opens (6 to 10 months).")
        case 7: return ("Babbling builds. WHO window for standing alone opens \(Dm(6.9)).", "Nap changes vary widely; no reliable schedule exists.", "Keep offering allergens regularly once introduced.")
        case 8: return ("Stranger wariness often starts (8 to 10 months). Raking grasp, passes toys hand to hand. WHO window for walking alone opens \(Dm(8.2)) and runs to \(MY(17.6)).", "", "Baby-proof for crawling, scooting or rolling, whichever he chooses.")
        case 9: return ("9-month items: shy with strangers, responds to his name, says \"mamama/bababa\", lifts arms to be picked up, looks for dropped things, sits without support.", "", "9-month visit around \(DM(9)) usually includes a formal developmental screening (such as ASQ-3).")
        case 10: return ("Pincer grasp of small things (about 10 months). Pulls to stand. Cruises along furniture.", "", "Small objects are now a choking risk.")
        case 11: return ("Waves, understands \"no\", looks for a toy you hide.", "", "")
        default: return ("12-month items: waves bye-bye, says \"mama/dada\" for a parent, pat-a-cake, pulls to stand, cruises, pincer grasp, drinks from an open cup you hold. Walking alone is not required yet (normal range runs to 17.6 months).", "Whole cow's milk and honey become OK after 12 months. Juice is optional, 4 oz or less.", "12-month visit around \(Fmt.long(Cal.add(months: 12, to: birth))). Set up a dentist by the first birthday.")
        }
    }

    func weekText(_ w: Int) -> WeekText {
        if w <= 13 { return weeks[max(0, w)] }
        let ws = w * 7, we = ws + 6
        let inWeek = checkpoints.first(where: { $0.day >= ws && $0.day <= we })
        let m = inWeek?.months ?? min(12, Cal.monthsOld(birth: birth, at: date(day: ws)))
        let t = month(max(3, m))
        return WeekText(anchor: inWeek != nil, development: t.0, feeding: t.1, care: t.2)
    }

    var visits: [(Int, String)] {
        [(3, "3-5 day visit"), (dayOf(Cal.add(months: 1, to: birth)), "1-month visit"), (dayOf(Cal.add(months: 2, to: birth)), "2-month visit"),
         (dayOf(Cal.add(months: 4, to: birth)), "4-month visit"), (dayOf(Cal.add(months: 6, to: birth)), "6-month visit"),
         (dayOf(Cal.add(months: 9, to: birth)), "9-month visit"), (dayOf(Cal.add(months: 12, to: birth)), "12-month visit")]
    }

    // MARK: Time-window reminders

    var reminders: [Reminder] {
        let bm = Calendar.current.component(.month, from: birth)
        let winterBaby = [10, 11, 12, 1, 2, 3].contains(bm)
        var r: [Reminder] = [
            Reminder(from: 0, to: 21, level: .warn, text: "Weight: a loss over 10% of birth weight (below \(Fmt.lbOz(birthWeightG * 0.9)), \(Int((birthWeightG * 0.9).rounded())) g) needs evaluation. Back to birth weight by about \(D(14)); not back by \(D(21)) means a check."),
            Reminder(from: 0, to: 89, level: .warn, text: "Fever: a rectal temperature of 100.4°F (38°C) or higher before 3 months means calling the pediatrician now, even if he seems fine. Applies through \(D(89))."),
            Reminder(from: 0, to: 60, level: .warn, text: "Stool color: white, pale gray or clay-colored stool means calling the same day. Red stool too. This check matters most before about \(D(60))."),
            Reminder(from: 0, to: 365, level: .plain, text: "Vitamin D 400 IU a day for breastfed babies."),
            Reminder(from: 28, to: 63, level: .info, text: "Crying peak window (weeks 4 to 9). Average fussing peaks near 2 hours a day around weeks 5 to 6 and drops after 8 to 9 weeks."),
            Reminder(from: 0, to: 182, level: .plain, text: "Safe sleep: on his back, flat firm surface, only a fitted sheet, room-share without bed-sharing for at least 6 months (to \(DM(6))). No weighted or inclined products. Don't overbundle or use a hat indoors."),
            Reminder(from: 56, to: 150, level: .info, text: "Stop swaddling at the first sign he is trying to roll (usually 3 to 4 months)."),
            Reminder(from: 150, to: 200, level: .info, text: "Solids: about 6 months when ready, never before 4 months. Introduce common allergens early.")
        ]
        if winterBaby {
            r.append(Reminder(from: 0, to: 240, level: .plain, text: "Born in RSV and flu season: ask your pediatrician what protection he has, and keep sick visitors away."))
        }
        return r
    }

    // MARK: Red flags

    func feverLine(day: Int) -> (line: String, limitF: Double, note: String) {
        if day < 90 {
            return ("100.4°F (38.0°C) rectal", 100.4, "Under 3 months: call the pediatrician right away at this temperature, day or night, even if he seems well. Use a rectal thermometer; skip ear thermometers before 6 months. Don't give fever medicine first unless a doctor says so.")
        } else if day < 183 {
            return ("101°F (38.3°C)", 101, "3 to 6 months: call the pediatrician at this temperature. No ibuprofen under 6 months unless a doctor says so.")
        }
        return ("103°F (39.4°C)", 103, "Over 6 months: call at this temperature, for any fever lasting more than 24 hours, or repeatedly above 104°F.")
    }

    static let flagTiers: [(Level, String, [String])] = [
        (.warn, "Emergency: call 911 or go to the ER now", [
            "Blue or gray skin or lips that does not go away",
            "Struggling to breathe: ribs pulling in, grunting, nose flaring, pauses in breathing, or over about 60 breaths a minute at rest",
            "Limp, unresponsive, or cannot be woken enough to feed",
            "A seizure",
            "A rash that does not fade when you press a clear glass on it*",
            "Green (bile-colored) or bloody vomit*",
            "A bulging soft spot on his head*",
            "A painful, swollen scrotum or a lump in the groin*",
            "Cord stump that is actively bleeding"]),
        (.info, "Call the pediatrician now, day or night", [
            "Fever at or above the line for his age (above)",
            "Fewer than about 6 wet diapers a day after day 5, no stool for 48 hours in the first weeks, or signs of dehydration: no tears, dry mouth, sunken soft spot",
            "Yellowing skin or eyes that is spreading or deepening, or jaundice with poor feeding or a baby who is hard to wake",
            "Too tired or uninterested to eat, a weak suck, or high-pitched crying that comfort does not settle",
            "Forceful vomiting after every feed (especially at 2 to 8 weeks), or vomiting with a swollen, hard belly",
            "White, pale gray, clay-colored or red stool (call the same day)",
            "Redness, a bad smell or discharge around the cord",
            "Rash plus fever under 3 months"]),
        (.plain, "Raise at the next visit, or sooner if it worries you", [
            "Lost a skill he used to have: don't wait, call (CDC \"Act Early\")",
            "Not doing items on the checklist for his age: ask about developmental screening",
            "Not reacting to loud sounds, or not turning to your voice by 4 months",
            "Using one arm or leg much more than the other, or a strong hand preference before 12 months",
            "Body that feels very stiff or very floppy",
            "Eyes that still cross or wander after about 3 months",
            "Weight drifting down across percentile bands over several clinic visits"])
    ]
}
