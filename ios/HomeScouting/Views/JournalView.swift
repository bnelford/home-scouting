import SwiftUI

struct JournalView: View {
    private enum Choice: Hashable { case plan, reflection(String), court(String) }

    @Environment(Tracker.self) private var tracker
    @State private var selection: Choice?
    @State private var deleting: (list: String, id: String)?

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section("Next Court of Honor") {
                    NavigationLink(value: Choice.plan) {
                        row(tracker.boyName(tracker.text("court", "scout")) ?? "Plan the ceremony", tracker.text("court", "date"), tracker.text("court", "rank"))
                    }
                }
                Section {
                    ForEach(tracker.entries("reflections"), id: \.id) { entry in
                        let id = entry.id ?? ""
                        NavigationLink(value: Choice.reflection(id)) {
                            row(field(entry, "activity") ?? "Untitled activity", field(entry, "date") ?? "", tracker.boyName(field(entry, "scout") ?? "") ?? "")
                        }
                        .swipeActions { deleteButton("reflections", id) }
                    }
                } header: {
                    Text("Reflections")
                } footer: {
                    if tracker.entries("reflections").isEmpty { Text("After an activity, talk through how each boy lived the Oath and Law, and record it here.") }
                }
                Section {
                    ForEach(tracker.entries("courtLog"), id: \.id) { entry in
                        let id = entry.id ?? ""
                        NavigationLink(value: Choice.court(id)) {
                            row(tracker.boyName(field(entry, "scout") ?? "") ?? "Court of Honor", field(entry, "date") ?? "", field(entry, "rank") ?? "")
                        }
                        .swipeActions { deleteButton("courtLog", id) }
                    }
                } header: {
                    Text("Past Courts of Honor")
                } footer: {
                    if tracker.entries("courtLog").isEmpty { Text("Log each family ceremony when a rank is completed.") }
                }
            }
            .navigationTitle("Journal")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu("New Entry", systemImage: "plus") {
                        Button("New Reflection", systemImage: "text.bubble") { selection = .reflection(tracker.addReflection()) }
                        Button("Log a Court of Honor", systemImage: "rosette") { selection = .court(tracker.addCourt()) }
                    }
                }
            }
            .alert("Delete this entry?", isPresented: $deleting.isPresent()) {
                Button("Delete", role: .destructive) {
                    guard let deleting else { return }
                    if selection == .reflection(deleting.id) || selection == .court(deleting.id) { selection = nil }
                    tracker.remove(deleting.id, from: deleting.list)
                }
                Button("Cancel", role: .cancel) {}
            }
        } detail: {
            switch selection {
            case .plan: NavigationStack { CourtPlanView() }
            case .reflection(let id): NavigationStack { ReflectionView(id: id) }.id(id)
            case .court(let id): NavigationStack { CourtView(id: id) }.id(id)
            case nil: DetailPlaceholder(title: "Select an Entry", icon: "book")
            }
        }
    }

    private func field(_ entry: JSONValue, _ key: String) -> String? {
        let text = entry.object?[key]?.text ?? ""
        return text.isEmpty ? nil : text
    }

    private func row(_ title: String, _ day: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            let subtitle = [Day.display(day), detail.isEmpty ? nil : detail].compactMap { $0 }.joined(separator: " · ")
            if !subtitle.isEmpty { Text(subtitle).font(.subheadline).foregroundStyle(.secondary) }
        }
    }

    // Not a destructive role: that would remove the row before the user confirms.
    private func deleteButton(_ list: String, _ id: String) -> some View {
        Button("Delete", systemImage: "trash") { deleting = (list, id) }.tint(.red)
    }
}

private struct ReflectionView: View {
    @Environment(Tracker.self) private var tracker
    let id: String

    var body: some View {
        Form {
            Section {
                NoteField(title: "Activity or rank", prompt: "e.g. Tenderfoot campout", text: tracker.binding("reflections", id, "activity"))
                BoyPicker(title: "Boy", selection: tracker.binding("reflections", id, "scout"))
                DayField(title: "Date", day: tracker.binding("reflections", id, "date"))
            }
            Section("Scout Law") {
                ForEach(tracker.curriculum.law, id: \.self) { point in
                    let isFilled = ["show", "better"].contains { !tracker.text("reflections", id, "law", point, $0).isEmpty }
                    DisclosureGroup {
                        NoteField(title: "How did I show it today?", text: tracker.binding("reflections", id, "law", point, "show"))
                        NoteField(title: "How could I do better?", text: tracker.binding("reflections", id, "law", point, "better"))
                    } label: {
                        HStack {
                            Text(point)
                            Spacer()
                            if isFilled { Image(systemName: "text.alignleft").foregroundStyle(.secondary).accessibilityLabel("Has notes") }
                        }
                    }
                }
            }
            Section {
                NoteField(title: "Duty to God / family discussion", text: tracker.binding("reflections", id, "duty"))
                NoteField(title: "Father’s note", text: tracker.binding("reflections", id, "note"))
            }
        }
        .keyboardDoneButton()
        .navigationTitle("Reflection")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct CourtPlanView: View {
    @Environment(Tracker.self) private var tracker
    private static let program = [
        "Welcome and explanation of the rank", "Boy shares what he learned (teach-back)", "Recitation of Oath and Law",
        "Certificate or recognition card", "Special meal or treat", "Outdoor recognition (campsite ceremony if possible)", "Family photo",
    ]

    var body: some View {
        Form {
            Section {
                BoyPicker(title: "Boy honored", selection: tracker.binding("court", "scout"))
                NoteField(title: "Rank completed", prompt: "e.g. Tenderfoot", text: tracker.binding("court", "rank"))
                DayField(title: "Date", day: tracker.binding("court", "date"))
                NoteField(title: "Setting", prompt: "Location / outdoor setting", text: tracker.binding("court", "setting"))
                NoteField(title: "Guest speakers", prompt: "Other adults, family, mentors", text: tracker.binding("court", "guests"))
            }
            Section("Program Ideas") { ForEach(Self.program, id: \.self) { Text($0) } }
            Section {
                NoteField(title: "Father’s remarks", prompt: "What this means, what you’re proud of, expectations going forward", text: tracker.binding("court", "remarks"))
            }
            Section("Signatures") {
                NoteField(title: "Boy", prompt: "Name", text: tracker.binding("court", "sigScout"))
                NoteField(title: "Father", prompt: "Name", text: tracker.binding("court", "sigParent"))
                NoteField(title: "Guest", prompt: "Name", text: tracker.binding("court", "sigGuest"))
            }
        }
        .keyboardDoneButton()
        .navigationTitle("Next Court of Honor")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct CourtView: View {
    @Environment(Tracker.self) private var tracker
    let id: String

    var body: some View {
        Form {
            BoyPicker(title: "Boy", selection: tracker.binding("courtLog", id, "scout"))
            DayField(title: "Date", day: tracker.binding("courtLog", id, "date"))
            NoteField(title: "Rank", text: tracker.binding("courtLog", id, "rank"))
            NoteField(title: "Guest speaker", text: tracker.binding("courtLog", id, "guest"))
            NoteField(title: "Special meal", text: tracker.binding("courtLog", id, "meal"))
            NoteField(title: "Notes", text: tracker.binding("courtLog", id, "notes"))
        }
        .keyboardDoneButton()
        .navigationTitle("Court of Honor")
        .navigationBarTitleDisplayMode(.inline)
    }
}
