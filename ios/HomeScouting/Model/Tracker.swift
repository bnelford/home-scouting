import Foundation
import Observation
import SwiftUI

struct Boy: Identifiable, Hashable {
    let id: String
    let name: String
    let birthdate: String
    let color: String

    var age: Int? { Day.age(birthdate) }

    var initials: String {
        let words = name.split(separator: " ")
        return words.count > 1 ? words.prefix(2).map { String($0.prefix(1)) }.joined().uppercased() : String(name.prefix(2))
    }
}

struct Tally: Equatable {
    let done: Int
    let total: Int
    var fraction: Double { total == 0 ? 0 : Double(done) / Double(total) }
    var isComplete: Bool { total > 0 && done == total }
}

/// Everything the user has entered. The JSON matches the website's saved data
/// and backups exactly, so files move freely between the two.
@MainActor @Observable
final class Tracker {
    enum Goal: Equatable {
        case rank(Rank)
        case project
        case finished
    }

    enum RestoreError: LocalizedError {
        case notJSON, notABackup
        var errorDescription: String? {
            switch self {
            case .notJSON: "That file isn’t a valid backup."
            case .notABackup: "That file doesn’t look like a Home Scouting Tracker backup."
            }
        }
    }

    let curriculum: Curriculum
    private(set) var root: JSONValue
    /// Set when the saved file exists but can't be read. Nothing is saved until
    /// this clears, so the file is never overwritten by a blank tracker.
    private(set) var loadError: String?
    var saveError: String?

    @ObservationIgnored private let store: TrackerStore
    @ObservationIgnored private var pendingSave: Task<Void, Never>?
    @ObservationIgnored private var hasUnsavedChanges = false
    @ObservationIgnored private var reportedSaveFailure = false

    init(store: TrackerStore = TrackerStore(), curriculum: Curriculum = .shared) {
        self.store = store
        self.curriculum = curriculum
        root = Self.normalized(.null, curriculum)
        load()
    }

    // MARK: Loading and saving

    func load() {
        do {
            if let json = try store.load() {
                let saved = try JSONDecoder().decode(JSONValue.self, from: Data(json.utf8))
                root = Self.normalized(saved, curriculum)
            }
            loadError = nil
        } catch {
            loadError = error.localizedDescription
        }
    }

    private func change(_ edit: (inout JSONValue) -> Void) {
        edit(&root)
        hasUnsavedChanges = true
        pendingSave?.cancel()
        pendingSave = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            if !Task.isCancelled { self?.saveNow() }
        }
    }

    /// Also called when the app leaves the screen, so no edit waits on the timer.
    func saveNow() {
        pendingSave?.cancel()
        guard hasUnsavedChanges, loadError == nil else { return }
        do {
            try store.save(String(decoding: JSONEncoder().encode(root), as: UTF8.self))
            hasUnsavedChanges = false
            reportedSaveFailure = false
        } catch {
            if !reportedSaveFailure { saveError = error.localizedDescription }
            reportedSaveFailure = true
        }
    }

    /// Mirrors normalize() on the website.
    private static func normalized(_ data: JSONValue, _ curriculum: Curriculum) -> JSONValue {
        var state: [String: JSONValue] = [
            "version": .number(1), "projectScout": .null, "lastBackup": .null, "tourDone": .bool(false),
        ]
        state.merge(data.object ?? [:]) { $1 }
        for key in ["hidden", "reflections", "courtLog"] where state[key]?.array == nil { state[key] = .array([]) }
        for key in ["checks", "totals", "projects", "court"] where state[key]?.object == nil { state[key] = .object([:]) }
        var scouts = (state["scouts"]?.array ?? []).compactMap(\.object)
        if scouts.isEmpty { scouts = [newScout(0, curriculum)] }
        for index in scouts.indices {
            if (scouts[index]["id"]?.text ?? "").isEmpty { scouts[index]["id"] = .string(newID()) }
            if (scouts[index]["color"]?.text ?? "").isEmpty { scouts[index]["color"] = .string(curriculum.colors[index % curriculum.colors.count]) }
        }
        state["scouts"] = .array(scouts.map { .object($0) })
        return .object(state)
    }

    private static func newID() -> String {
        String((0..<7).map { _ in "abcdefghijklmnopqrstuvwxyz0123456789".randomElement()! })
    }

    private static func newScout(_ index: Int, _ curriculum: Curriculum) -> [String: JSONValue] {
        ["id": .string(newID()), "name": .string("Boy \(index + 1)"), "dob": .string(""),
         "color": .string(curriculum.colors[index % curriculum.colors.count]), "gaps": .string(""), "plan": .string("")]
    }

    // MARK: Fields

    func text(_ path: String...) -> String { root.value(at: path)?.text ?? "" }

    func set(_ text: String, _ path: String...) {
        guard root.value(at: path)?.text ?? "" != text else { return }
        change { $0.set(.string(text), at: path) }
    }

    func binding(_ path: String...) -> Binding<String> {
        Binding {
            self.root.value(at: path)?.text ?? ""
        } set: { text in
            // Text fields write back their value on focus; that isn't an edit.
            guard self.root.value(at: path)?.text ?? "" != text else { return }
            self.change { $0.set(.string(text), at: path) }
        }
    }

    // MARK: Boys

    var boys: [Boy] { (root.value(at: ["scouts"])?.array ?? []).map(Self.boy) }

    func boy(_ id: String) -> Boy? { root.value(at: ["scouts", id]).map(Self.boy) }

    private static func boy(_ json: JSONValue) -> Boy {
        func field(_ key: String) -> String { json.object?[key]?.text ?? "" }
        let name = field("name").trimmingCharacters(in: .whitespacesAndNewlines)
        return Boy(id: field("id"), name: name.isEmpty ? "Unnamed boy" : name, birthdate: field("dob"), color: field("color"))
    }

    var canAddBoy: Bool { boys.count < curriculum.maxBoys }

    @discardableResult
    func addBoy() -> String? {
        guard canAddBoy else { return nil }
        let existing = boys
        var scout = Self.newScout(existing.count, curriculum)
        let used = Set(existing.map { $0.color.uppercased() })
        if let unused = curriculum.colors.first(where: { !used.contains($0.uppercased()) }) { scout["color"] = .string(unused) }
        change { $0.set(.array(($0.value(at: ["scouts"])?.array ?? []) + [.object(scout)]), at: ["scouts"]) }
        return scout["id"]?.text
    }

    func removeBoy(_ id: String) {
        guard boys.count > 1 else { return }
        remove(id, from: "scouts")
        change { state in
            var checks = state.value(at: ["checks"])?.object ?? [:]
            for (key, row) in checks {
                guard var row = row.object else { continue }
                row[id] = nil
                checks[key] = .object(row)
            }
            state.set(.object(checks), at: ["checks"])
            for key in ["totals", "projects"] {
                var members = state.value(at: [key])?.object ?? [:]
                members[id] = nil
                state.set(.object(members), at: [key])
            }
            let hidden = state.value(at: ["hidden"])?.array ?? []
            state.set(.array(hidden.filter { $0.text != id }), at: ["hidden"])
        }
    }

    func remove(_ id: String, from list: String) {
        change { $0.set(.array(($0.value(at: [list])?.array ?? []).filter { $0.id != id }), at: [list]) }
    }

    /// Boys not hidden in the Ranks tab. The website's name chips use the same list.
    var visibleBoys: [Boy] {
        let hidden = hiddenIDs
        let visible = boys.filter { !hidden.contains($0.id) }
        return visible.isEmpty ? boys : visible
    }

    private var hiddenIDs: Set<String> { Set((root.value(at: ["hidden"])?.array ?? []).map(\.text)) }

    func setHidden(_ isHidden: Bool, _ id: String) {
        var hidden = hiddenIDs.intersection(boys.map(\.id))
        if isHidden { hidden.insert(id) } else { hidden.remove(id) }
        guard hidden.count < boys.count else { return }
        change { $0.set(.array(hidden.sorted().map { .string($0) }), at: ["hidden"]) }
    }

    // MARK: Requirements

    func isDone(_ requirement: Requirement, in rank: Rank, for boy: String) -> Bool {
        root.value(at: ["checks", "\(rank.id).\(requirement.id)", boy, "done"])?.bool ?? false
    }

    /// Signing off fills in today's date unless one is already there.
    func setDone(_ done: Bool, _ requirement: Requirement, in rank: Rank, for boy: String) {
        guard isDone(requirement, in: rank, for: boy) != done else { return }
        let path = ["checks", "\(rank.id).\(requirement.id)", boy]
        change {
            $0.set(.bool(done), at: path + ["done"])
            if done, ($0.value(at: path + ["date"])?.text ?? "").isEmpty {
                $0.set(.string(Day.string(.now)), at: path + ["date"])
            }
        }
    }

    func tally(_ rank: Rank, for boy: String) -> Tally {
        Tally(done: rank.reqs.filter { isDone($0, in: rank, for: boy) }.count, total: rank.reqs.count)
    }

    func projectTally(for boy: String) -> Tally {
        Tally(done: curriculum.stages.filter { !text("projects", boy, $0.id, "date").isEmpty }.count, total: curriculum.stages.count)
    }

    /// What a boy is working on now: the earliest unfinished rank after the last
    /// one he completed. A boy who started late can leave earlier ranks blank.
    func goal(for boy: Boy) -> Goal {
        let ranks = curriculum.ranks
        let tallies = ranks.map { tally($0, for: boy.id) }
        var start = tallies.lastIndex { $0.isComplete }.map { $0 + 1 } ?? 0
        // The Eagle lists are worked on side by side, so any may still be open.
        if let eagle = curriculum.sections.last?.ranks.first?.id, let first = ranks.firstIndex(where: { $0.id == eagle }), start > first {
            start = first
        }
        let later = Array(ranks.indices.dropFirst(start))
        if let started = later.first(where: { tallies[$0].done > 0 && !tallies[$0].isComplete }) { return .rank(ranks[started]) }
        if start == 1, let age = boy.age, let suggested = ranks.first(where: { $0.id == (age <= 7 ? "lion" : age <= 10 ? "aol" : "scout") }) {
            return .rank(suggested)
        }
        if let next = later.first(where: { !tallies[$0].isComplete }) { return .rank(ranks[next]) }
        return projectTally(for: boy.id).isComplete ? .finished : .project
    }

    static func suggestedTrack(age: Int?) -> String? {
        guard let age else { return nil }
        if age <= 7 { return "Foundations → Lion / Tiger → Wolf. No gaps: this is the natural start." }
        if age <= 10 { return "Compressed Bridge → Arrow of Light → Scout. Target Scout rank within 6 months." }
        if age <= 13 { return "Foundation Bridge → Scout → First Class. Target First Class in 12–18 months." }
        return "Accelerated plan: Foundations and Scout ranks, then Star → Life → Eagle. Realistic timeline: 2–3 years."
    }

    // MARK: Journal

    func entries(_ list: String) -> [JSONValue] { (root.value(at: [list])?.array ?? []).filter { $0.id?.isEmpty == false } }

    func addReflection() -> String {
        let id = Self.newID()
        let entry: JSONValue = .object(["id": .string(id), "date": .string(Day.string(.now)),
                                        "scout": .string(boys.count == 1 ? boys[0].id : ""), "activity": .string("")])
        change { $0.set(.array([entry] + ($0.value(at: ["reflections"])?.array ?? [])), at: ["reflections"]) }
        return id
    }

    func addCourt() -> String {
        let id = Self.newID()
        let entry: JSONValue = .object(["id": .string(id), "date": .string(Day.string(.now))])
        change { $0.set(.array(($0.value(at: ["courtLog"])?.array ?? []) + [entry]), at: ["courtLog"]) }
        return id
    }

    /// Entries outlive a removed boy, as on the website.
    func boyName(_ id: String) -> String? { id.isEmpty ? nil : boy(id)?.name ?? "Removed boy" }

    // MARK: Backup, restore, start over

    var showsWelcome: Bool { !(root.value(at: ["tourDone"])?.bool ?? false) && loadError == nil }
    func finishWelcome() { change { $0.set(.bool(true), at: ["tourDone"]) } }

    var lastBackup: Date? {
        let text = text("lastBackup")
        return (try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true))) ?? (try? Date(text, strategy: .iso8601))
    }

    func recordBackup(at date: Date) {
        set(date.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true)), "lastBackup")
    }

    func writeBackup(at date: Date) throws -> URL {
        var copy = root
        copy.set(.string(date.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true))), at: ["lastBackup"])
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("home-scouting-backup-\(Day.string(date)).json")
        try encoder.encode(copy).write(to: url, options: .atomic)
        return url
    }

    /// Checks a backup without applying it, so the user can confirm first.
    static func readBackup(_ data: Data) throws -> (names: [String], state: JSONValue) {
        guard let state = try? JSONDecoder().decode(JSONValue.self, from: data) else { throw RestoreError.notJSON }
        let scouts = (state.value(at: ["scouts"])?.array ?? []).filter { $0.object != nil }
        guard !scouts.isEmpty else { throw RestoreError.notABackup }
        return (scouts.map { boy($0).name }, state)
    }

    func restore(_ state: JSONValue) {
        // An unreadable file is about to be replaced; keep it in case it can be recovered.
        if loadError != nil { store.setAsideUnreadableFile() }
        loadError = nil
        replace(with: state)
    }

    func startOver() { replace(with: .null) }

    private func replace(with state: JSONValue) {
        change {
            $0 = Self.normalized(state, curriculum)
            $0.set(.bool(true), at: ["tourDone"])
        }
        saveNow()
    }
}
