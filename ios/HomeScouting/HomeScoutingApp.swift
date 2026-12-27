import SwiftUI

@main
struct HomeScoutingApp: App {
    @State private var tracker = Tracker()

    var body: some Scene {
        WindowGroup { RootView().environment(tracker) }
    }
}

struct RootView: View {
    @Environment(Tracker.self) private var tracker
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var tracker = tracker
        Group {
            if let error = tracker.loadError {
                UnreadableView(message: error)
            } else {
                TabView {
                    BoysView().tabItem { Label("Boys", systemImage: "person.2.fill") }
                    RanksView().tabItem { Label("Ranks", systemImage: "checklist") }
                    JournalView().tabItem { Label("Journal", systemImage: "book.fill") }
                    GuideView().tabItem { Label("Guide", systemImage: "map.fill") }
                }
            }
        }
        .sheet(isPresented: Binding { tracker.showsWelcome } set: { if !$0 { tracker.finishWelcome() } }) { WelcomeView() }
        .alert("Your changes aren’t being saved", isPresented: $tracker.saveError.isPresent()) {
            Button("OK") {}
        } message: {
            Text("\(tracker.saveError ?? "")\n\nUse Back Up in Settings to keep a copy.")
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { tracker.saveNow() }
        }
    }
}

private struct UnreadableView: View {
    @Environment(Tracker.self) private var tracker
    let message: String

    var body: some View {
        ContentUnavailableView {
            Label("Can’t Open Your Saved Tracker", systemImage: "exclamationmark.triangle")
        } description: {
            Text("\(message)\n\nYour file has not been changed.")
        } actions: {
            Button("Try Again") { tracker.load() }.buttonStyle(.borderedProminent)
            RestoreButton()
        }
    }
}

private struct WelcomeView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Text("Welcome to Home Scouting")
                    .font(.largeTitle.bold())
                    .frame(maxWidth: .infinity, alignment: .center)
                    .multilineTextAlignment(.center)
                    .padding(.top, 48)
                item("person.2.fill", "Add your boys", "Give each boy a name, color, and birthdate to see a suggested starting track.")
                item("checkmark.circle.fill", "Sign off requirements", "Mark one when it’s solidly demonstrated, for one boy or several at once.")
                item("book.fill", "Keep a journal", "Record Oath and Law reflections and family Courts of Honor.")
                item("lock.fill", "Private to this device", "Nothing is uploaded. Back up from Settings now and then.")
            }
            .padding(.horizontal, 28)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom) {
            Button { dismiss() } label: { Text("Continue").font(.headline).frame(maxWidth: 420).padding(.vertical, 6) }
                .buttonStyle(.borderedProminent)
                .padding(24)
        }
    }

    private func item(_ icon: String, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon).font(.title).foregroundStyle(.tint).frame(width: 44).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(text).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
