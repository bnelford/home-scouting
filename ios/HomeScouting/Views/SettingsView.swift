import SwiftUI

struct SettingsView: View {
    @Environment(Tracker.self) private var tracker
    @Environment(\.dismiss) private var dismiss
    @State private var backup: ShareFile?
    @State private var backupError: String?
    @State private var confirmsReset = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button("Back Up…", systemImage: "square.and.arrow.up") { backUp() }
                    RestoreButton()
                } header: {
                    Text("Your Data")
                } footer: {
                    Text("\(lastBackup) Everything is saved on this device only; nothing is uploaded. Deleting the app deletes your data, so back up now and then. Backups also open on the website.")
                }
                Section {
                    Button("Start Over", role: .destructive) { confirmsReset = true }
                        .confirmationDialog("Start over?", isPresented: $confirmsReset, titleVisibility: .visible) {
                            Button("Erase Everything", role: .destructive) { tracker.startOver() }
                        } message: {
                            Text("This erases every boy, sign-off, and note in this app. Back up first if you might want them back.")
                        }
                }
                Section("About") {
                    Text("An independent educational tool, not affiliated with, endorsed by, or official material of Scouting America / Boy Scouts of America.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .sheet(item: $backup) { ShareSheet(file: $0).presentationDetents([.medium, .large]) }
            .alert("Couldn’t create the backup", isPresented: $backupError.isPresent()) {
                Button("OK") {}
            } message: {
                Text(backupError ?? "")
            }
        }
    }

    private var lastBackup: String {
        guard let date = tracker.lastBackup else { return "No backup yet." }
        return "Last backup: \(date.formatted(date: .abbreviated, time: .omitted))."
    }

    private func backUp() {
        let now = Date.now
        do {
            backup = ShareFile(url: try tracker.writeBackup(at: now)) { tracker.recordBackup(at: now) }
        } catch {
            backupError = error.localizedDescription
        }
    }
}

struct RestoreButton: View {
    @Environment(Tracker.self) private var tracker
    @State private var picksFile = false
    @State private var found: (names: [String], state: JSONValue)?
    @State private var error: String?

    var body: some View {
        Button("Restore from Backup…", systemImage: "arrow.counterclockwise") { picksFile = true }
            .fileImporter(isPresented: $picksFile, allowedContentTypes: [.json]) { result in
                do {
                    let url = try result.get()
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    found = try Tracker.readBackup(Data(contentsOf: url))
                } catch {
                    self.error = error.localizedDescription
                }
            }
            .alert("Restore this backup?", isPresented: $found.isPresent(), presenting: found) { backup in
                Button("Replace", role: .destructive) { tracker.restore(backup.state) }
                Button("Cancel", role: .cancel) {}
            } message: { backup in
                Text("Everything in this app will be replaced with the backup for \(backup.names.formatted(.list(type: .and))).")
            }
            .alert("Can’t restore", isPresented: $error.isPresent()) {
                Button("OK") {}
            } message: {
                Text(error ?? "")
            }
    }
}
