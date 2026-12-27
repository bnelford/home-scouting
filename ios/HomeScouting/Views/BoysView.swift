import SwiftUI

struct BoysView: View {
    @Environment(Tracker.self) private var tracker
    @State private var selection: String?
    @State private var editing: EditedBoy?
    @State private var showsSettings = false

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section {
                    ForEach(tracker.boys) { boy in
                        NavigationLink(value: boy.id) { BoyRow(boy: boy) }
                    }
                } footer: {
                    if tracker.boys.contains(where: { $0.birthdate.isEmpty }) {
                        Text("Open a boy and tap Edit to add his name and birthdate.")
                    }
                }
            }
            .navigationTitle("Boys")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Settings", systemImage: "gearshape") { showsSettings = true }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Add Boy", systemImage: "plus") {
                        if let id = tracker.addBoy() { editing = EditedBoy(id: id) }
                    }
                    .disabled(!tracker.canAddBoy)
                }
            }
        } detail: {
            if let selection, tracker.boy(selection) != nil {
                NavigationStack { BoyDetailView(id: selection) }.id(selection)
            } else {
                DetailPlaceholder(title: "Select a Boy", icon: "person.2")
            }
        }
        .sheet(item: $editing) { BoyEditor(id: $0.id) }
        .selectsInitially { selection = selection ?? tracker.boys.first?.id }
        .sheet(isPresented: $showsSettings) { SettingsView() }
    }
}

struct EditedBoy: Identifiable { let id: String }

private struct BoyRow: View {
    @Environment(Tracker.self) private var tracker
    let boy: Boy

    var body: some View {
        let goal = tracker.goal(for: boy)
        HStack(spacing: 12) {
            Avatar(boy: boy)
            VStack(alignment: .leading, spacing: 2) {
                Text(boy.name).font(.headline)
                Text([boy.age.map { "Age \($0)" }, goal.title].compactMap { $0 }.joined(separator: " · "))
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if let tally = tracker.tally(goal, for: boy.id) {
                ProgressRing(tally: tally, color: Color(hex: boy.color))
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

extension Tracker.Goal {
    var title: String {
        switch self {
        case .rank(let rank): rank.short
        case .project: "Eagle Project"
        case .finished: "All requirements complete"
        }
    }
}

extension Tracker {
    func tally(_ goal: Goal, for boy: String) -> Tally? {
        switch goal {
        case .rank(let rank): tally(rank, for: boy)
        case .project: projectTally(for: boy)
        case .finished: nil
        }
    }
}

struct BoyDetailView: View {
    @Environment(Tracker.self) private var tracker
    let id: String
    @State private var editing: EditedBoy?
    @State private var record: ShareFile?

    var body: some View {
        // The boy can be removed while this is still on screen.
        if let boy = tracker.boy(id) { content(boy) }
    }

    private func content(_ boy: Boy) -> some View {
        let color = Color(hex: boy.color)
        let goal = tracker.goal(for: boy)
        return List {
            Section {
                HStack(spacing: 14) {
                    Avatar(boy: boy)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ageText(boy)).font(.headline)
                        if let track = Tracker.suggestedTrack(age: boy.age) {
                            Text("Suggested start: \(track)").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }

            if goal != .finished {
                Section("Working On") { goalLink(goal, color: color) }
            }

            Section {
                ForEach(tracker.curriculum.totals) { total in
                    LabeledContent(total.name) {
                        TextField(total.name, text: number(total), prompt: Text("0"))
                            // iPad shows the decimal pad as a popover that swallows the next tap
                            // and leaves the field focused, so use a full keyboard there.
                            .keyboardType(UIDevice.current.userInterfaceIdiom == .pad ? .numbersAndPunctuation : .decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                }
            } header: {
                Text("Running Totals")
            } footer: {
                Text("These add up across every rank.")
            }

            ForEach(tracker.curriculum.sections) { section in
                Section(section.title) {
                    ForEach(section.ranks) { goalLink(.rank($0), color: color) }
                    if section.id == tracker.curriculum.sections.last?.id { goalLink(.project, color: color) }
                }
            }

            Section("Plan") {
                NoteField(title: "Gaps to close", prompt: "Skills missed from earlier phases", text: tracker.binding("scouts", id, "gaps"))
                NoteField(title: "Bridge plan / next steps", prompt: "What to work on next, and target dates", text: tracker.binding("scouts", id, "plan"))
            }
        }
        .keyboardDoneButton()
        .navigationTitle(boy.name)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("Share Progress Record", systemImage: "square.and.arrow.up") {
                    record = (try? ProgressRecord(tracker: tracker, boy: boy).write()).map { ShareFile(url: $0) }
                }
                Button("Edit") { editing = EditedBoy(id: id) }
            }
        }
        .sheet(item: $editing) { BoyEditor(id: $0.id) }
        .sheet(item: $record) { ShareSheet(file: $0).presentationDetents([.medium, .large]) }
    }

    private func ageText(_ boy: Boy) -> String {
        guard let age = boy.age else { return "Tap Edit to add a birthdate" }
        guard (11..<18).contains(age), let months = Day.monthsUntil18(boy.birthdate) else { return "Age \(age)" }
        return "Age \(age) · \(months / 12) yr \(months % 12) mo until 18"
    }

    /// Some regions' number pads type a comma; the website needs a point.
    private func number(_ total: RunningTotal) -> Binding<String> {
        let value = tracker.binding("totals", id, total.id)
        return Binding { value.wrappedValue } set: { value.wrappedValue = $0.replacingOccurrences(of: ",", with: ".") }
    }

    @ViewBuilder
    private func goalLink(_ goal: Tracker.Goal, color: Color) -> some View {
        NavigationLink {
            switch goal {
            case .rank(let rank): RankDetailView(rank: rank, onlyBoy: id)
            default: ProjectView(onlyBoy: id)
            }
        } label: {
            if let tally = tracker.tally(goal, for: id) {
                HStack(spacing: 12) {
                    ProgressRing(tally: tally, color: color)
                    Text(goal.title)
                    Spacer()
                    Text("\(tally.done) of \(tally.total)").font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }
}

struct BoyEditor: View {
    @Environment(Tracker.self) private var tracker
    @Environment(\.dismiss) private var dismiss
    let id: String
    @State private var confirmsRemoval = false

    var body: some View {
        let boy = tracker.boy(id)
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: tracker.binding("scouts", id, "name"))
                        .textContentType(.givenName)
                        .submitLabel(.done)
                    DayField(title: "Birthdate", day: tracker.binding("scouts", id, "dob"),
                             start: Day.calendar.date(byAdding: .year, value: -10, to: .now)!, range: .distantPast ... .now)
                }
                Section("Color") { colors(selected: boy?.color ?? "") }
                if tracker.boys.count > 1 {
                    Button("Remove Boy", role: .destructive) { confirmsRemoval = true }
                        .confirmationDialog("Remove \(boy?.name ?? "this boy")?", isPresented: $confirmsRemoval, titleVisibility: .visible) {
                            Button("Remove Boy", role: .destructive) { dismiss(); tracker.removeBoy(id) }
                        } message: {
                            Text("All of his sign-offs, dates, and notes will be deleted.")
                        }
                }
            }
            .navigationTitle("Edit Boy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func colors(selected: String) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 44))], spacing: 8) {
            ForEach(Array(tracker.curriculum.colors.enumerated()), id: \.element) { index, hex in
                let isSelected = hex.caseInsensitiveCompare(selected) == .orderedSame
                Button { tracker.set(hex, "scouts", id, "color") } label: {
                    Circle().fill(Color(hex: hex)).frame(width: 34, height: 34)
                        .overlay { if isSelected { Image(systemName: "checkmark").bold().foregroundStyle(.white) } }
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Self.names.indices.contains(index) ? Self.names[index] : hex)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
            ColorPicker("Custom color", selection: Binding { Color(hex: selected) } set: { tracker.set($0.hex, "scouts", id, "color") }, supportsOpacity: false)
                .labelsHidden()
                .frame(width: 44, height: 44)
        }
    }

    private static let names = ["Blue", "Purple", "Green", "Orange", "Red", "Teal", "Pink", "Olive"]
}
