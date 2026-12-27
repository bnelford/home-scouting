import XCTest
@testable import HomeScouting

/// These read the real index.html, so an edit there that would break the app fails here.
final class CurriculumTests: XCTestCase {
    private let curriculum = Curriculum.shared

    func testReadsEverythingFromThePage() {
        XCTAssertFalse(curriculum.ranks.isEmpty)
        XCTAssertTrue(curriculum.ranks.allSatisfy { !$0.reqs.isEmpty })
        XCTAssertFalse(curriculum.stages.isEmpty)
        XCTAssertFalse(curriculum.totals.isEmpty)
        XCTAssertEqual(curriculum.law.count, 12)
        XCTAssertGreaterThanOrEqual(curriculum.colors.count, curriculum.maxBoys)
    }

    /// Saved progress is matched by these ids.
    func testIDsAreUnique() {
        XCTAssertEqual(Set(curriculum.ranks.map(\.id)).count, curriculum.ranks.count)
        for rank in curriculum.ranks { XCTAssertEqual(Set(rank.reqs.map(\.id)).count, rank.reqs.count, rank.name) }
    }

    func testEverySectionHasATitle() {
        for section in curriculum.sections { XCTAssertNotNil(section.heading, section.section) }
    }

    func testBrokenPageIsReported() {
        XCTAssertThrowsError(try Curriculum(html: "<html></html>"))
        XCTAssertThrowsError(try Curriculum(html: "const CURRICULUM = [ {; const STORAGE_KEY"))
    }
}
