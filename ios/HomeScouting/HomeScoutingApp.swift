import SwiftUI

@main
struct HomeScoutingApp: App {
    var body: some Scene {
        WindowGroup {
            TrackerView().ignoresSafeArea()
        }
    }
}

private struct TrackerView: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> TrackerViewController { TrackerViewController() }
    func updateUIViewController(_ controller: TrackerViewController, context: Context) {}
}
