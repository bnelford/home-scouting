import SwiftUI

extension Color {
    /// "#RRGGBB", the format the website's color picker uses.
    init(hex: String) {
        let value = UInt32(hex.trimmingCharacters(in: ["#"]), radix: 16) ?? 0x6B7280
        self.init(red: Double(value >> 16 & 0xFF) / 255, green: Double(value >> 8 & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }

    var hex: String {
        var (red, green, blue): (CGFloat, CGFloat, CGFloat) = (0, 0, 0)
        UIColor(self).getRed(&red, green: &green, blue: &blue, alpha: nil)
        let bytes = [red, green, blue].map { Int((min(max($0, 0), 1) * 255).rounded()) }
        return String(format: "#%02X%02X%02X", bytes[0], bytes[1], bytes[2])
    }
}

extension Binding {
    /// True while an optional has a value; setting false clears it.
    func isPresent<Wrapped>() -> Binding<Bool> where Value == Wrapped? {
        Binding<Bool> { wrappedValue != nil } set: { if !$0 { wrappedValue = nil } }
    }
}

struct Avatar: View {
    let boy: Boy
    @ScaledMetric private var size: CGFloat = 40

    var body: some View {
        Text(boy.initials)
            .font(.system(size: size * 0.4, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Color(hex: boy.color), in: Circle())
            .accessibilityHidden(true)
    }
}

struct ProgressRing: View {
    let tally: Tally
    let color: Color
    private let baseSize: CGFloat
    @ScaledMetric private var scale: CGFloat = 1
    private var size: CGFloat { baseSize * scale }

    init(tally: Tally, color: Color, size: CGFloat = 28) {
        self.tally = tally
        self.color = color
        baseSize = size
    }

    var body: some View {
        ZStack {
            if tally.isComplete {
                Image(systemName: "checkmark.circle.fill").resizable().foregroundStyle(.white, color)
            } else {
                Circle().inset(by: size * 0.07).stroke(.quaternary, lineWidth: size * 0.14)
                Circle().inset(by: size * 0.07).trim(to: tally.fraction)
                    .stroke(color, style: StrokeStyle(lineWidth: size * 0.14, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// A date that may be empty. The system picker always has a value, so an empty
/// one shows an Add button instead of a misleading date.
struct DayField: View {
    let title: String
    @Binding var day: String
    var start: Date = .now
    var range: ClosedRange<Date> = .distantPast ... .distantFuture

    var body: some View {
        if let date = Day.date(day) {
            HStack {
                DatePicker(title, selection: Binding { date } set: { day = Day.string($0) }, in: range, displayedComponents: .date)
                Button { day = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Color.secondary) }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Clear \(title)")
            }
        } else {
            Button { day = Day.string(start) } label: {
                LabeledContent { Text("Add Date").foregroundStyle(.tint) } label: { Text(title).foregroundStyle(Color.primary) }
            }
        }
    }
}

struct BoyPicker: View {
    @Environment(Tracker.self) private var tracker
    let title: String
    @Binding var selection: String

    var body: some View {
        Picker(title, selection: $selection) {
            Text("None").tag("")
            ForEach(tracker.boys) { Text($0.name).tag($0.id) }
            if !selection.isEmpty, tracker.boy(selection) == nil { Text("Removed boy").tag(selection) }
        }
    }
}

/// A growing text field with a visible label, since a placeholder disappears.
struct NoteField: View {
    let title: String
    var prompt = ""
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline).foregroundStyle(.secondary).accessibilityHidden(true)
            TextField(title, text: $text, prompt: Text(prompt), axis: .vertical).accessibilityLabel(title)
        }
    }
}

extension View {
    /// Return adds a line in notes and number pads have no Return, so both need
    /// another way to put the keyboard away.
    func keyboardDoneButton() -> some View {
        scrollDismissesKeyboard(.interactively).toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
            }
        }
    }

    /// Fills the detail pane at launch where the list and details show side by side.
    func selectsInitially(_ select: @escaping () -> Void) -> some View { modifier(InitialSelection(select: select)) }
}

private struct InitialSelection: ViewModifier {
    @Environment(\.horizontalSizeClass) private var sizeClass
    let select: () -> Void
    func body(content: Content) -> some View {
        content.onAppear { if sizeClass == .regular { select() } }
    }
}

struct ShareFile: Identifiable {
    let id = UUID()
    let url: URL
    var onShared: () -> Void = {}
}

struct ShareSheet: UIViewControllerRepresentable {
    let file: ShareFile

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: [file.url], applicationActivities: nil)
        controller.completionWithItemsHandler = { _, completed, _, _ in if completed { file.onShared() } }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

struct DetailPlaceholder: View {
    let title: String
    let icon: String
    var body: some View { ContentUnavailableView(title, systemImage: icon) }
}
