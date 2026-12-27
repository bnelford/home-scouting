import PDFKit
import XCTest
@testable import HomeScouting

@MainActor
final class TrackerTests: XCTestCase {
    private var store: TrackerStore!
    private var directory: URL!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        store = TrackerStore(directory: directory)
    }

    override func tearDown() async throws { try? FileManager.default.removeItem(at: directory) }

    /// Saved by the website, plus a field ("future") that the app doesn't know.
    private let websiteFile = #"""
        {"version":1,"scouts":[{"id":"aaa","name":"Sam ⛺","dob":"2014-03-09","color":"#2563EB","gaps":"","plan":"Knots"},
        {"id":"bbb","name":"Eli","dob":"","color":"#7C3AED","gaps":"","plan":"","future":[1,2.5,null]}],"hidden":["bbb"],
        "checks":{"foundations.oath":{"aaa":{"done":true,"date":"2026-01-05"},"bbb":{"done":true,"date":"2026-01-06"}},
        "scout.__signoff":{"aaa":{"note":"Dad"}}},"totals":{"aaa":{"nights":"12.5"},"bbb":{"miles":"3"}},
        "projects":{"bbb":{"need":{"date":"2026-02-02"}}},"projectScout":"aaa",
        "reflections":[{"id":"r1","date":"2026-01-07","scout":"bbb","activity":"Hike","law":{"Brave":{"show":"Crossed the creek"}}}],
        "court":{"rank":"Scout"},"courtLog":[{"id":"c1","date":"2026-01-08"}],"lastBackup":"2026-01-09T10:11:12.345Z","tourDone":true}
        """#

    private func open(_ json: String? = nil) throws -> Tracker {
        if let json { try store.save(json) }
        return Tracker(store: store)
    }

    private func saved() throws -> JSONValue {
        try JSONDecoder().decode(JSONValue.self, from: Data(XCTUnwrap(try store.load()).utf8))
    }

    private var foundations: Rank { Curriculum.shared.ranks[0] }

    // MARK: Files

    func testWebsiteFileSurvivesAnEditUnchangedElsewhere() throws {
        let tracker = try open(websiteFile)
        XCTAssertEqual(tracker.boys.map(\.name), ["Sam ⛺", "Eli"])
        XCTAssertEqual(tracker.text("totals", "aaa", "nights"), "12.5")
        tracker.binding("scouts", "aaa", "plan").wrappedValue = "First aid"
        tracker.saveNow()

        var expected = try JSONDecoder().decode(JSONValue.self, from: Data(websiteFile.utf8))
        expected.set(.string("First aid"), at: ["scouts", "aaa", "plan"])
        XCTAssertEqual(try saved(), expected)
    }

    func testEditsAreSavedWithoutAskingAndSurviveRelaunch() async throws {
        let tracker = try open()
        tracker.set("Te\"st \u{2028} ⛺", "scouts", tracker.boys[0].id, "name")
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(try open().boys[0].name, "Te\"st \u{2028} ⛺")
    }

    func testDamagedFileIsNeverOverwritten() throws {
        for damaged in [Data([0xFF, 0xFE, 0x00, 0xD8]), Data("{\"scouts\":".utf8)] {
            try store.save("{}")
            try damaged.write(to: store.fileURL)
            let tracker = Tracker(store: store)
            XCTAssertNotNil(tracker.loadError)
            XCTAssertFalse(tracker.showsWelcome)
            tracker.addBoy()
            tracker.saveNow()
            XCTAssertEqual(try Data(contentsOf: store.fileURL), damaged)
        }
    }

    func testRestoreOverDamagedFileKeepsACopy() throws {
        try store.save("not json")
        let tracker = Tracker(store: store)
        tracker.restore(try Tracker.readBackup(Data(websiteFile.utf8)).state)
        XCTAssertNil(tracker.loadError)
        XCTAssertEqual(try open().boys.count, 2)
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        let copy = try XCTUnwrap(files.first { $0.lastPathComponent.hasPrefix("tracker-unreadable") })
        XCTAssertEqual(try String(contentsOf: copy, encoding: .utf8), "not json")
    }

    func testBackupRoundTrip() throws {
        let tracker = try open(websiteFile)
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let backup = try Tracker.readBackup(Data(contentsOf: tracker.writeBackup(at: now)))
        XCTAssertEqual(backup.names, ["Sam ⛺", "Eli"])
        tracker.recordBackup(at: now)
        XCTAssertEqual(backup.state, tracker.root)
        XCTAssertEqual(tracker.lastBackup, now)

        tracker.startOver()
        XCTAssertEqual(tracker.boys.map(\.name), ["Boy 1"])
        tracker.restore(backup.state)
        XCTAssertEqual(tracker.root, backup.state)
        XCTAssertEqual(try saved(), backup.state)
    }

    func testRestoreRejectsOtherFiles() {
        for text in ["nope", "[]", "{}", #"{"scouts":[]}"#, #"{"scouts":[1]}"#] {
            XCTAssertThrowsError(try Tracker.readBackup(Data(text.utf8)), text)
        }
    }

    // MARK: Sign-offs

    func testSigningOffFillsInTodayButKeepsAnEarlierDate() throws {
        let tracker = try open(websiteFile)
        let law = foundations.reqs[1]
        tracker.setDone(true, law, in: foundations, for: "aaa")
        XCTAssertEqual(tracker.text("checks", "foundations.law", "aaa", "date"), Day.string(.now))
        XCTAssertEqual(tracker.tally(foundations, for: "aaa").done, 2)

        let oath = foundations.reqs[0]
        tracker.setDone(false, oath, in: foundations, for: "aaa")
        tracker.setDone(true, oath, in: foundations, for: "aaa")
        XCTAssertEqual(tracker.text("checks", "foundations.oath", "aaa", "date"), "2026-01-05")
    }

    func testGoalFollowsProgress() throws {
        let tracker = try open()
        let ranks = Curriculum.shared.ranks
        var boy: Boy { tracker.boys[0] }
        func complete(_ id: String) {
            let rank = ranks.first { $0.id == id }!
            for requirement in rank.reqs { tracker.setDone(true, requirement, in: rank, for: boy.id) }
        }
        func start(_ id: String) {
            let rank = ranks.first { $0.id == id }!
            tracker.setDone(true, rank.reqs[0], in: rank, for: boy.id)
        }
        func goal() -> String { tracker.goal(for: boy).title }

        XCTAssertEqual(goal(), "Foundations")
        complete("foundations")
        XCTAssertEqual(goal(), "Lion / Tiger")
        let twelve = Day.calendar.date(byAdding: .year, value: -12, to: .now)!
        tracker.set(Day.string(twelve), "scouts", boy.id, "dob")
        XCTAssertEqual(goal(), "Scout")
        start("scout"); start("tenderfoot")
        XCTAssertEqual(goal(), "Scout")
        complete("scout")
        XCTAssertEqual(goal(), "Tenderfoot")
        complete("life"); complete("eagleelect")
        XCTAssertEqual(goal(), "Eagle — required areas")
        complete("eaglereq"); complete("eaglefinal")
        XCTAssertEqual(goal(), "Eagle Project")
        for stage in Curriculum.shared.stages { tracker.set("2026-01-01", "projects", boy.id, stage.id, "date") }
        XCTAssertEqual(tracker.goal(for: boy), .finished)
    }

    // MARK: Boys

    func testRemovingABoyErasesOnlyHisRecords() throws {
        let tracker = try open(websiteFile)
        tracker.removeBoy("bbb")
        XCTAssertEqual(tracker.boys.map(\.id), ["aaa"])
        XCTAssertNil(tracker.root.value(at: ["checks", "foundations.oath", "bbb"]))
        XCTAssertNil(tracker.root.value(at: ["totals", "bbb"]))
        XCTAssertNil(tracker.root.value(at: ["projects", "bbb"]))
        XCTAssertEqual(tracker.root.value(at: ["hidden"]), .array([]))
        XCTAssertEqual(tracker.text("checks", "foundations.oath", "aaa", "date"), "2026-01-05")
        XCTAssertEqual(tracker.boyName("bbb"), "Removed boy")
        tracker.removeBoy("aaa")
        XCTAssertEqual(tracker.boys.count, 1, "The last boy can't be removed")
    }

    func testAddingBoysStopsAtTheLimitWithDistinctColors() throws {
        let tracker = try open()
        while tracker.addBoy() != nil {}
        XCTAssertEqual(tracker.boys.count, Curriculum.shared.maxBoys)
        XCTAssertEqual(Set(tracker.boys.map(\.color)).count, Curriculum.shared.maxBoys)
    }

    func testAtLeastOneBoyStaysVisible() throws {
        let tracker = try open(websiteFile)
        XCTAssertEqual(tracker.visibleBoys.map(\.id), ["aaa"])
        tracker.setHidden(true, "aaa")
        XCTAssertEqual(tracker.visibleBoys.map(\.id), ["aaa"])
        tracker.setHidden(false, "bbb")
        XCTAssertEqual(tracker.visibleBoys.map(\.id), ["aaa", "bbb"])
    }

    // MARK: Dates and the printed record

    func testAges() {
        let now = Day.date("2026-12-27")!
        XCTAssertEqual(Day.age("2014-12-27", on: now), 12)
        XCTAssertEqual(Day.age("2014-12-28", on: now), 11)
        XCTAssertNil(Day.age("2027-01-01", on: now))
        XCTAssertNil(Day.age("", on: now))
        XCTAssertNil(Day.date("2026-02-30"))
        XCTAssertEqual(Day.monthsUntil18("2014-12-27", on: now), 72)
        XCTAssertEqual(Day.monthsUntil18("2014-12-26", on: now), 71)
    }

    func testRecordIncludesOnlyThatBoyAndKeepsLongNotes() throws {
        let tracker = try open(websiteFile)
        let note = (1...3000).map { "word\($0)" }.joined(separator: " ")
        tracker.set(note, "scouts", "aaa", "gaps")
        let document = try XCTUnwrap(PDFDocument(data: ProgressRecord(tracker: tracker, boy: tracker.boys[0]).data()))
        let text = (document.string ?? "").components(separatedBy: .whitespacesAndNewlines).joined(separator: " ")
        XCTAssertGreaterThan(document.pageCount, 2)
        XCTAssertTrue(text.contains("Rank signed off by Dad"))
        for word in ["word1 ", "word1500 ", "word3000 "] { XCTAssertTrue(text.contains(word), word) }
        XCTAssertFalse(text.contains("Crossed the creek"))

        let other = try XCTUnwrap(PDFDocument(data: ProgressRecord(tracker: tracker, boy: tracker.boys[1]).data())?.string)
        XCTAssertTrue(other.contains("Crossed the creek"))
    }
}
