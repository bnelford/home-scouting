import XCTest
@testable import HomeScouting

final class TrackerStoreTests: XCTestCase {
    private var directory: URL!
    private var store: TrackerStore!

    override func setUp() {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        store = TrackerStore(directory: directory)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: directory)
    }

    func testLoadReturnsNilBeforeFirstSave() throws {
        XCTAssertNil(try store.load())
    }

    func testSaveCreatesDirectoryAndRoundTrips() throws {
        let json = #"{"name":"Te\"st </script> ⛺"}"#
        try store.save(json)
        XCTAssertEqual(try store.load(), json)
    }

    func testSaveReplacesPreviousContents() throws {
        try store.save("a much longer first version")
        try store.save("short")
        XCTAssertEqual(try store.load(), "short")
    }

    func testUnreadableFileThrowsInsteadOfLookingEmpty() throws {
        try store.save("{}")
        try Data([0xFF, 0xFE, 0x00, 0xD8, 0x80]).write(to: store.fileURL)
        XCTAssertThrowsError(try store.load())
    }
}
