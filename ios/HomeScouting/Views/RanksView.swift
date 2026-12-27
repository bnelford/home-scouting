import SwiftUI

struct RanksView: View {
    private enum Choice: Hashable { case rank(String), project }

    @Environment(Tracker.self) private var tracker
    @State private var selection: Choice?

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(tracker.curriculum.sections) { section in
                    Section(section.title) {
                        ForEach(section.ranks) { rank in
                            NavigationLink(value: Choice.rank(rank.id)) {
                                row(rank.short, rank.ages) { tracker.tally(rank, for: $0) }
                            }
                        }
                        if section.id == tracker.curriculum.sections.last?.id {
                            NavigationLink(value: Choice.project) {
                                row("Eagle Project", nil) { tracker.projectTally(for: $0) }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Ranks")
            .toolbar { BoyFilter() }
        } detail: {
            switch selection {
            case .rank(let id):
                if let rank = tracker.curriculum.ranks.first(where: { $0.id == id }) {
                    NavigationStack { RankDetailView(rank: rank) }.id(id)
                }
            case .project: NavigationStack { ProjectView() }
            case nil: DetailPlaceholder(title: "Select a Rank", icon: "checklist")
            }
        }
        .selectsInitially { selection = selection ?? tracker.curriculum.ranks.first.map { .rank($0.id) } }
    }

    private func row(_ title: String, _ subtitle: String?, tally: @escaping (String) -> Tally) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
            if let subtitle { Text(subtitle).font(.caption).foregroundStyle(.secondary) }
            HStack(spacing: 6) {
                ForEach(tracker.visibleBoys) { boy in
                    ProgressRing(tally: tally(boy.id), color: Color(hex: boy.color), size: 18)
                }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(tracker.visibleBoys.map { "\($0.name), \(tally($0.id).done) of \(tally($0.id).total)" }.joined(separator: "; "))
    }
}

/// Chooses which boys the Ranks tab shows.
struct BoyFilter: ToolbarContent {
    @Environment(Tracker.self) private var tracker

    var body: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            if tracker.boys.count > 1 {
                let visible = tracker.visibleBoys
                Menu("Boys Shown", systemImage: visible.count < tracker.boys.count ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle") {
                    Section("Boys Shown") {
                        ForEach(tracker.boys) { boy in
                            let isOn = visible.contains(boy)
                            Toggle(boy.name, isOn: Binding { isOn } set: { tracker.setHidden(!$0, boy.id) })
                                .disabled(isOn && visible.count == 1)
                        }
                    }
                }
            }
        }
    }
}

extension Curriculum.Section {
    var title: String { heading?.title ?? section }

    var heading: (title: String, intro: String)? {
        switch section {
        case "foundations": ("Core Foundations", "Do these first and revisit them often. All boys work through them together, led by Dad.")
        case "cub": ("Cub Scout Phase", "Each rank has 6 required adventures, one in each focus area, plus 2 electives. Emphasize fun and exploration early; increase independence later.")
        case "scout-ranks": ("Scout to First Class", "Requirements may be worked on at the same time, but ranks are earned in sequence. Emphasize demonstration and teaching others.")
        case "star-life": ("Star and Life", "Shift to sustained activity, positions of responsibility, service hours, and broad knowledge.")
        case "eagle": ("Eagle", "Active 6 months as Life, 21 merit-badge equivalents, 6 months of leadership, and a major service project.")
        default: nil
        }
    }
}

struct RankDetailView: View {
    @Environment(Tracker.self) private var tracker
    let rank: Rank
    /// Set when opened from one boy's page.
    var onlyBoy: String?
    @State private var opened: Requirement?

    private var boys: [Boy] { onlyBoy.map { [tracker.boy($0)].compactMap { $0 } } ?? tracker.visibleBoys }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    if let ages = rank.ages { Text(ages).font(.subheadline).foregroundStyle(.secondary) }
                    ForEach([rank.blurb ?? intro, rank.note].compactMap { $0 }, id: \.self) { Text($0).font(.subheadline) }
                }
                ForEach(boys) { boy in
                    let tally = tracker.tally(rank, for: boy.id)
                    HStack(spacing: 12) {
                        ProgressRing(tally: tally, color: Color(hex: boy.color))
                        Text(boy.name)
                        Spacer()
                        Text("\(tally.done) of \(tally.total)").monospacedDigit().foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            Section {
                ForEach(rank.reqs) { requirement in
                    RequirementRow(rank: rank, requirement: requirement, boys: boys) { opened = requirement }
                }
            } header: {
                Text("Requirements")
            } footer: {
                Text(boys.count > 1
                    ? "Tap a boy’s initials to sign him off. Tap a requirement to sign off several boys or change a date."
                    : "Tap a circle to sign off. Tap a requirement to change its date or add a note.")
            }

            Section("Rank Signed Off By") {
                ForEach(boys) { boy in
                    LabeledContent(boy.name) {
                        TextField("\(boy.name), signed off by", text: tracker.binding("checks", "\(rank.id).__signoff", boy.id, "note"), prompt: Text("Dad / initials"))
                            .multilineTextAlignment(.trailing)
                    }
                }
            }
        }
        .keyboardDoneButton()
        .navigationTitle(rank.short)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { if onlyBoy == nil { BoyFilter() } }
        .sheet(item: $opened) { RequirementSheet(rank: rank, requirement: $0, boys: boys) }
    }

    private var intro: String? {
        tracker.curriculum.sections.first { $0.ranks.contains(rank) }?.heading?.intro
    }
}

private struct RequirementRow: View {
    @Environment(Tracker.self) private var tracker
    let rank: Rank
    let requirement: Requirement
    let boys: [Boy]
    let open: () -> Void
    @ScaledMetric private var scale: CGFloat = 1

    var body: some View {
        if boys.count == 1, let boy = boys.first {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                SignOffButton(rank: rank, requirement: requirement, boy: boy, showsInitials: false)
                details(note(for: boy))
            }
        } else {
            VStack(alignment: .leading, spacing: 4) {
                details(nil)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: max(44, 40 * scale)), spacing: 4)], alignment: .leading, spacing: 4) {
                    ForEach(boys) { SignOffButton(rank: rank, requirement: requirement, boy: $0, showsInitials: true) }
                }
            }
        }
    }

    private func details(_ note: String?) -> some View {
        Button(action: open) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(requirement.text).foregroundStyle(Color.primary)
                    if let detail = requirement.detail { Text(detail).font(.subheadline).foregroundStyle(.secondary) }
                    if let note { Text(note).font(.footnote).foregroundStyle(.tint) }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                Image(systemName: "info.circle").foregroundStyle(.tint).accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityHint("Shows dates and notes")
    }

    private func note(for boy: Boy) -> String? {
        let key = "\(rank.id).\(requirement.id)"
        let day = Day.display(tracker.text("checks", key, boy.id, "date"))
        let note = tracker.text("checks", key, boy.id, "note")
        let parts = [day, note.isEmpty ? nil : note].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}

private struct SignOffButton: View {
    @Environment(Tracker.self) private var tracker
    let rank: Rank
    let requirement: Requirement
    let boy: Boy
    let showsInitials: Bool
    @ScaledMetric private var scale: CGFloat = 1

    var body: some View {
        let isDone = tracker.isDone(requirement, in: rank, for: boy.id)
        let color = Color(hex: boy.color)
        Button { tracker.setDone(!isDone, requirement, in: rank, for: boy.id) } label: {
            Group {
                if showsInitials {
                    Text(boy.initials)
                        .font(.system(size: 14 * scale, weight: .semibold, design: .rounded))
                        .foregroundStyle(isDone ? Color.white : Color.primary)
                        .frame(width: 34 * scale, height: 34 * scale)
                        .background { if isDone { Circle().fill(color) } else { Circle().strokeBorder(color, lineWidth: 2) } }
                        .overlay(alignment: .bottomTrailing) {
                            if isDone {
                                Image(systemName: "checkmark.circle.fill").font(.system(size: 14 * scale)).foregroundStyle(color, .white).offset(x: 3, y: 3)
                            }
                        }
                } else {
                    Image(systemName: isDone ? "checkmark.circle.fill" : "circle").font(.title2)
                        .foregroundStyle(isDone ? color : Color.secondary)
                }
            }
            .frame(width: max(44, 40 * scale), height: max(44, 40 * scale))
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .sensoryFeedback(.success, trigger: isDone) { _, new in new }
        .accessibilityLabel("\(boy.name), \(requirement.text)")
        .accessibilityValue(isDone ? "Signed off" : "Not signed off")
        .accessibilityAddTraits(.isToggle)
    }
}

/// Sign-offs, dates, and notes for one requirement.
private struct RequirementSheet: View {
    @Environment(Tracker.self) private var tracker
    @Environment(\.dismiss) private var dismiss
    let rank: Rank
    let requirement: Requirement
    let boys: [Boy]

    var body: some View {
        let key = "\(rank.id).\(requirement.id)"
        NavigationStack {
            Form {
                Section {
                    Text(requirement.text).font(.headline)
                    if let detail = requirement.detail { Text(detail) }
                    if boys.count > 1 {
                        Button(boys.count == 2 ? "Sign Off Both Boys" : "Sign Off All \(boys.count) Boys") {
                            for boy in boys { tracker.setDone(true, requirement, in: rank, for: boy.id) }
                        }
                        .disabled(boys.allSatisfy { tracker.isDone(requirement, in: rank, for: $0.id) })
                    }
                } footer: {
                    Text("Sign off only when it’s solidly demonstrated.")
                }
                ForEach(boys) { boy in
                    Section {
                        Toggle(isOn: Binding { tracker.isDone(requirement, in: rank, for: boy.id) } set: { tracker.setDone($0, requirement, in: rank, for: boy.id) }) {
                            Text(boy.name).font(.headline)
                        }
                        .tint(Color(hex: boy.color))
                        DayField(title: "Date", day: tracker.binding("checks", key, boy.id, "date"))
                        if let prompt = requirement.input {
                            NoteField(title: "Note", prompt: prompt, text: tracker.binding("checks", key, boy.id, "note"))
                        }
                    }
                }
            }
            .navigationTitle(rank.short)
            .navigationBarTitleDisplayMode(.inline)
            .keyboardDoneButton()
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

struct ProjectView: View {
    @Environment(Tracker.self) private var tracker
    var onlyBoy: String?

    var body: some View {
        let id = onlyBoy ?? tracker.boy(tracker.text("projectScout"))?.id ?? tracker.boys[0].id
        List {
            Section {
                if onlyBoy == nil, tracker.boys.count > 1 {
                    Picker("Boy", selection: Binding { id } set: { tracker.set($0, "projectScout") }) {
                        ForEach(tracker.boys) { Text($0.name).tag($0.id) }
                    }
                }
                Text("The capstone. The Scout plans, develops, and leads others in a project that helps a religious institution, school, or community.").font(.subheadline)
            } footer: {
                Text("A stage counts as done once it has a date.")
            }
            ForEach(tracker.curriculum.stages) { stage in
                Section(stage.name) {
                    DayField(title: "Date", day: tracker.binding("projects", id, stage.id, "date"))
                    NoteField(title: "Details", prompt: stage.prompt, text: tracker.binding("projects", id, stage.id, "text"))
                    NoteField(title: "Signed / approved by", prompt: "Name", text: tracker.binding("projects", id, stage.id, "by"))
                }
            }
            .id(id)
        }
        .keyboardDoneButton()
        .navigationTitle("Eagle Project")
        .navigationBarTitleDisplayMode(.inline)
    }
}
