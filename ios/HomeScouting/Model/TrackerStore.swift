import Foundation

/// Keeps the tracker's JSON in a file in Application Support, which is included
/// in the device's normal iPhone/iPad backups.
struct TrackerStore {
    let fileURL: URL

    init(directory: URL = .applicationSupportDirectory) {
        fileURL = directory.appendingPathComponent("tracker.json")
    }

    /// Returns nil only when nothing has been saved yet. An existing file that
    /// can't be read throws, so the caller never mistakes it for a new tracker
    /// and overwrites it.
    func load() throws -> String? {
        do {
            return try String(contentsOf: fileURL, encoding: .utf8)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
    }

    func save(_ json: String) throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(json.utf8).write(to: fileURL, options: .atomic)
    }

    func setAsideUnreadableFile() {
        let copy = fileURL.deletingLastPathComponent().appendingPathComponent("tracker-unreadable-\(UUID().uuidString).json")
        try? FileManager.default.moveItem(at: fileURL, to: copy)
    }
}
