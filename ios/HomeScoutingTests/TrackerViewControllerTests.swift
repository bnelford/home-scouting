import WebKit
import XCTest
@testable import HomeScouting

/// Loads the real index.html and Bridge.js, with saves going to a temporary folder.
@MainActor
final class TrackerViewControllerTests: XCTestCase {
    private var directory: URL!
    private var store: TrackerStore!
    private var window: UIWindow!

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        store = TrackerStore(directory: directory)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        window = UIWindow(windowScene: scene)
    }

    override func tearDown() async throws {
        window.isHidden = true
        window = nil
        try? FileManager.default.removeItem(at: directory)
    }

    func testFirstLaunchLoadsPageAndSaves() async throws {
        let tracker = try await launch()
        try await waitUntil("first save") { try self.savedState()["scouts"] != nil }
        let status = try await js(tracker, "document.getElementById('saveStatus').textContent")
        XCTAssertEqual(status, "✓ Saved in this app")
    }

    func testChangesSurviveRelaunch() async throws {
        let name = "Te\"st </script> \u{2028} ⛺"
        let first = try await launch()
        try await rename(first, to: name)
        try await waitUntil("rename to be saved") { try self.savedName() == name }

        let second = try await launch()
        let restored = try await js(second, "document.querySelector('.scout-name').value")
        XCTAssertEqual(restored, name)
    }

    func testCheckingRequirementFillsInDate() async throws {
        let tracker = try await launch()
        let date = try await js(tracker, """
            document.querySelector('#foundations input[type=checkbox]').click();
            document.querySelector('#foundations input[type=date]').value
            """)
        XCTAssertNotNil(date.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression), "Got \(date)")
    }

    /// iOS can kill the web process at any time. The reload must use the newest
    /// save, not the one from launch.
    func testReloadAfterWebProcessTerminationKeepsNewestData() async throws {
        let tracker = try await launch()
        try await rename(tracker, to: "Newest")
        try await waitUntil("rename to be saved") { try self.savedName() == "Newest" }

        _ = try await js(tracker, "window.beforeReload = true; ''")
        tracker.webViewWebContentProcessDidTerminate(tracker.webView)
        try await waitUntil("page to reload") {
            try await self.js(tracker, "String(!window.beforeReload && !!document.querySelector('.scout-name'))") == "true"
        }
        let name = try await js(tracker, "document.querySelector('.scout-name').value")
        XCTAssertEqual(name, "Newest")
    }

    func testUnreadableFileShowsErrorAndIsNotOverwritten() async throws {
        try store.save("{}")
        let damaged = Data([0xFF, 0xFE, 0x00, 0xD8, 0x80])
        try damaged.write(to: store.fileURL)

        let tracker = show()
        try await waitUntil("error alert") { tracker.presentedViewController is UIAlertController }
        XCTAssertNil(tracker.webView.url)
        XCTAssertEqual(try Data(contentsOf: store.fileURL), damaged)
    }

    func testBackUpOpensShareSheet() async throws {
        let tracker = try await launch()
        _ = try await js(tracker, "document.getElementById('backupBtn').click(); ''")
        try await waitUntil("share sheet") { tracker.presentedViewController is UIActivityViewController }
    }

    /// The bar grows after the page loads; section links must allow for its real height.
    func testSectionLinksClearTheStickyBar() async throws {
        let tracker = try await launch()
        try await waitUntil("measured bar height to match") {
            try await self.js(tracker, """
                String(getComputedStyle(document.documentElement).getPropertyValue('--bar-h').trim()
                    === document.getElementById('bar').offsetHeight + 'px')
                """) == "true"
        }
    }

    // MARK: Helpers

    private func show() -> TrackerViewController {
        let tracker = TrackerViewController(store: store)
        window.rootViewController = tracker
        window.makeKeyAndVisible()
        return tracker
    }

    private func launch() async throws -> TrackerViewController {
        let tracker = show()
        try await waitUntil("page to load") {
            try await self.js(tracker, "String(!!document.querySelector('.scout-name'))") == "true"
        }
        return tracker
    }

    private func rename(_ tracker: TrackerViewController, to name: String) async throws {
        let literal = String(decoding: try JSONEncoder().encode(name), as: UTF8.self)
        _ = try await js(tracker, """
            const field = document.querySelector('.scout-name');
            field.value = \(literal);
            field.dispatchEvent(new Event('input', { bubbles: true }));
            ''
            """)
    }

    private func js(_ tracker: TrackerViewController, _ script: String) async throws -> String {
        let result = try await tracker.webView.evaluateJavaScript(script)
        return try XCTUnwrap(result as? String)
    }

    private func savedState() throws -> [String: Any] {
        guard let json = try store.load() else { return [:] }
        return try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any] ?? [:]
    }

    private func savedName() throws -> String? {
        (try savedState()["scouts"] as? [[String: Any]])?.first?["name"] as? String
    }

    private struct TimedOut: Error, CustomStringConvertible {
        let description: String
    }

    /// Generous limit: the first web view on a cold CI simulator can be slow.
    private func waitUntil(_ what: String, _ condition: () async throws -> Bool) async throws {
        let deadline = Date().addingTimeInterval(60)
        while Date() < deadline {
            if (try? await condition()) == true { return }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        throw TimedOut(description: "Timed out waiting for \(what)")
    }
}
