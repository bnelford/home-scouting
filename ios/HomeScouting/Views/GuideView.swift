import SwiftUI

struct GuideView: View {
    @State private var selection: String?

    var body: some View {
        NavigationSplitView {
            List(GuideTopic.all, selection: $selection) { topic in
                NavigationLink(value: topic.id) { Label(topic.title, systemImage: topic.icon) }
            }
            .navigationTitle("Guide")
        } detail: {
            if let topic = GuideTopic.all.first(where: { $0.id == selection }) {
                NavigationStack {
                    List(topic.parts) { part in
                        Section {
                            ForEach(part.items, id: \.self) { item in
                                // Markdown gives the bold lead-ins and links.
                                Text(LocalizedStringKey(item)).padding(.vertical, 2)
                            }
                        } header: {
                            if let title = part.title { Text(title) }
                        }
                    }
                    .navigationTitle(topic.title)
                    .navigationBarTitleDisplayMode(.inline)
                }
                .id(topic.id)
            } else {
                DetailPlaceholder(title: "Select a Topic", icon: "map")
            }
        }
        .selectsInitially { selection = selection ?? GuideTopic.all[0].id }
    }
}

struct GuideTopic: Identifiable {
    struct Part: Identifiable {
        var title: String?
        let items: [String]
        var id: String { title ?? items[0] }
    }

    let title: String
    let icon: String
    let parts: [Part]
    var id: String { title }

    static let all = [
        GuideTopic(title: "How It Works", icon: "flag", parts: [
            Part(items: [
                "The same requirements apply to every boy, but each boy works at his own pace. Sign off only when a requirement is solidly demonstrated.",
                "**Core principle:** Competence + Character + Leadership + Service. The Oath and Law are the operating system, not decoration.",
            ]),
            Part(title: "The 12 Points of the Scout Law", items: [Curriculum.shared.law.joined(separator: ", ")]),
            Part(title: "Reflection", items: [
                "Every activity ends with reflection on how the Oath and Law were applied. Service is habitual, not just required hours. Leadership means responsibility for results and people, not a title.",
                "Add a reflection after each rank and periodically throughout the journey.",
            ]),
        ]),
        GuideTopic(title: "First 30 Days", icon: "calendar", parts: [
            Part(items: [
                "Set up your boys (names, birthdates, gaps, and a bridge plan)",
                "Complete the Foundations checklist together (Oath/Law, sign/salute, first-aid kit, pocketknife safety, personal safety)",
                "First family campout (backyard or local park); every boy participates at his level",
                "Oldest boys begin learning the 6 basic knots (square, two half-hitches, taut-line, clove hitch, bowline, figure-8)",
                "Boys working toward Scout/Tenderfoot begin first-aid basics (cuts, blisters, burns, choking)",
                "Arrow of Light–age boys begin nature identification walks",
                "Youngest boys begin nature exploration and basic safety rules",
                "Family discussion of duty to God / reverence",
                "First “Scoutmaster conference” with each boy (one-on-one conversation about goals and expectations)",
            ]),
        ]),
        GuideTopic(title: "Starting Late", icon: "clock.arrow.circlepath", parts: [
            Part(items: ["Starting at an older age means skill gaps from skipped phases. **All boys work Foundations together**, older boys do a compressed “Bridge” covering the essential skills they missed, and peer teaching reinforces learning for everyone. Don’t rush; consolidate before advancing."]),
            Part(title: "Up to about 7", items: [
                "**Typical target:** Lion / Tiger → Wolf",
                "**Key gaps:** None. This is the natural time to start.",
                "**Plan:** Proceed normally. Work through each rank at the natural pace. Family adventures are the foundation.",
            ]),
            Part(title: "About 8–10", items: [
                "**Typical target:** Arrow of Light → Scout",
                "**Key gaps:** Earlier Cub phases: basic knots, campfire cooking, flag ceremonies, map/compass intro, first aid basics, community service, nature identification, buddy/lost protocols, fitness tracking",
                "**Compressed Bridge:** Cover Foundations and key Cub skills (knots, first aid, cooking help, flag ceremony, map intro) *while* working Arrow of Light. Teach younger brothers skills as you learn them. Target Scout rank within 6 months of starting.",
            ]),
            Part(title: "About 11–13", items: [
                "**Typical target:** Scout → First Class",
                "**Key gaps:** Everything from Lion through Webelos: Oath/Law depth, knots, knife safety, campout skills, first aid, navigation basics, fitness, flag ceremony, community service, Outdoor Code",
                "**Foundation Bridge:** Complete the Foundations checklist immediately. Learn all knots, knife safety, first aid, Outdoor Code. Work Scout → Tenderfoot simultaneously. Target First Class within 12–18 months. Use peer teaching with younger boys to reinforce.",
            ]),
            Part(title: "About 14 and up", items: [
                "**Typical target:** Star → Life → Eagle",
                "**Key gaps:** Entire trail: all Cub phases, Scout ranks through First Class, Star leadership/service, merit breadth, first aid mastery, citizenship, communication, cooking, fitness, emergency preparedness, environmental science, personal management, camping nights",
                "**Accelerated Master Plan:** Complete Foundations and all Scout ranks through First Class as a priority bridge. Then move to Star/Life. Focus on Eagle-required merit areas first. Leadership positions and service hours accumulate concurrently. The Eagle project is non-negotiable. 2–3 years is realistic.",
            ]),
        ]),
        GuideTopic(title: "Catch-Up Strategies", icon: "hare", parts: [
            Part(items: [
                "**All boys together for Foundations.** Oath/Law, sign/salute, first-aid kit, pocketknife safety, personal safety, duty to God. Every boy starts here at the same time.",
                "**Peer teaching.** Older boys teach younger ones. Teaching cements knowledge and builds leadership: your oldest teaches knots to your youngest; a middle son teaches fire safety.",
                "**Family outings serve multiple purposes.** One campout can cover a young boy’s outdoor adventure, an older boy’s campout requirement, and another’s hiking requirement.",
                "**Prioritize by impact.** For older boys, first aid, outdoor skills, fitness, and cooking matter more than earning every elective. Build competence first, breadth second.",
                "**Don’t skip character.** Reflection on the Oath and Law, service projects, and duty-to-God discussions are constant. Older boys can lead these discussions for the whole family.",
                "**Adjust pacing.** A 14-year-old starting fresh may need 2–3 years to reach Eagle; a 12-year-old may need 12–18 months to reach First Class. Neither is slow: this is real mastery.",
                "**Use the overlap.** First aid, camping, fitness, and citizenship appear across phases. Once a boy has learned first aid, he doesn’t re-learn it for the next rank.",
            ]),
        ]),
        GuideTopic(title: "Pacing", icon: "figure.hiking", parts: [
            Part(items: [
                "**Cub phase:** Roughly school-year aligned. One rank per year is ideal but flexible. For boys starting late, compress earlier phases into a “Bridge” while working the current rank.",
                "**Scout → First Class:** Ideally within 12–18 months of starting that phase. For boys starting late, learn knots, first aid, and the Outdoor Code in the first 30 days to accelerate.",
                "**Star → Eagle:** Takes years of consistent effort. Do not rush. Fitness and camping nights accumulate over time. A 14-year-old starting fresh realistically needs 2–3 years.",
                "**Overlap:** Boys can work on overlapping ranks simultaneously where sensible. First Class and Star requirements overlap significantly, so leverage it.",
                "**Starting late is okay:** The course is designed for adaptation. Aim for real competence over checking boxes.",
            ]),
        ]),
        GuideTopic(title: "Safety", icon: "cross.case", parts: [
            Part(title: "SAFE Checklist before every outing", items: ["Safety-Awareness", "First-Aid", "Emergency-planning", "Communications"]),
            Part(title: "Always", items: [
                "Age-appropriate supervision at all times",
                "Two-deep adult presence on outings when possible",
                "Medical forms/permissions on file",
                "Weather/gear readiness; teach risk assessment explicitly",
                "Knife/tool safety is non-negotiable: no tool use without explicit instruction and supervision",
            ]),
            Part(title: "Training", items: [
                "American Red Cross or equivalent first-aid/CPR courses (highly recommended)",
                "Age-appropriate personal safety discussions (use current public parenting resources)",
            ]),
        ]),
        GuideTopic(title: "Motivation and Records", icon: "star", parts: [
            Part(items: [
                "Keep this tracker current. Sign-offs, dates, and notes save automatically. Back up regularly from Settings.",
                "Keep a physical binder: photos, maps, meal plans, service logs, project workbook pages, reflection essays",
                "Print a boy’s progress record for the binder: open the boy, then tap Share",
                "Hold “Scoutmaster conferences”: scheduled one-on-one discussions about progress and goals",
                "Hold family Courts of Honor for recognition",
                "Optional “palms” or special recognition for extra work beyond rank requirements",
                "Track cumulative totals on each boy’s page: nights camped, miles hiked, service hours",
                "To move to another device, back up on one and restore on the other",
            ]),
        ]),
        GuideTopic(title: "Several Boys", icon: "person.3", parts: [
            Part(items: [
                "Boys teach each other: older boys instruct younger ones on skills",
                "Group activities where possible (campouts, service projects, hikes)",
                "Individual challenges where appropriate (each boy on his own rank ladder)",
                "Scale for interests: electives can differ per boy",
                "Urban vs rural adjustments: adapt outdoor activities to your local environment",
                "Special needs: modify requirements as needed. The spirit matters more than the letter.",
            ]),
        ]),
        GuideTopic(title: "Eagle Project", icon: "hammer", parts: [
            Part(items: [
                "**This is the non-negotiable capstone.** The Scout plans, develops, and gives leadership to others in a project that helps a religious institution, school, or community (not Scouting itself).",
                "**Real scope required:** identify need → written proposal → approvals → execute while leading others → document with before/after, hours, photos, lessons learned, final report.",
                "Typical successful projects involve dozens of hours of leadership and work with tangible, lasting benefit (build something, organize an ongoing program, major restoration, educational campaign, etc.).",
            ]),
        ]),
        GuideTopic(title: "Resources", icon: "link", parts: [
            Part(title: "Official / Reference", items: [
                "[Scouting America (BSA)](https://www.scouting.org/)",
                "[Scouts BSA program](https://www.scouting.org/programs/scouts-bsa/)",
                "[Cub Scouts program](https://www.scouting.org/programs/cub-scouts/)",
                "[Merit badge list and requirements](https://www.scouting.org/skills/merit-badges/)",
                "[Eagle-required merit badges](https://www.scouting.org/skills/merit-badges/eagle-required/)",
                "[Leave No Trace](https://www.scouting.org/outdoor-programs/leave-no-trace/)",
            ]),
            Part(title: "Skill and Requirement Help", items: [
                "[Boy Scout Trail](https://www.boyscouttrail.com/): activity ideas and requirement breakdowns",
                "[Scouter Mom](https://scoutermom.com/): rank and merit badge helps, printables",
                "[U.S. Scouting Service Project](https://www.usscouts.org/): extensive advancement resources",
                "On YouTube, search “Scout knots”, “Tenderfoot first aid”, “Leave No Trace”, or “map and compass orienteering” for visual demos",
                "Local library or used bookstores for older Scout handbooks (excellent practical content)",
                "Local parks for practice; the library for citizenship and environment reading",
            ]),
        ]),
    ]
}
