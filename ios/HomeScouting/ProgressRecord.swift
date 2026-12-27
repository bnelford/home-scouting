import UIKit

/// A printable PDF of one boy's progress, for a binder or a Court of Honor.
@MainActor
struct ProgressRecord {
    let tracker: Tracker
    let boy: Boy

    private nonisolated static let page = CGRect(x: 0, y: 0, width: 612, height: 792)
    private nonisolated static let margin: CGFloat = 54

    func write() throws -> URL {
        let name = boy.name.components(separatedBy: CharacterSet(charactersIn: "/:\\")).joined(separator: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(name) – Scouting Record.pdf")
        try data().write(to: url, options: .atomic)
        return url
    }

    func data() -> Data {
        UIGraphicsPDFRenderer(bounds: Self.page).pdfData { context in
            var layout = Layout(context: context, footer: "\(boy.name) · Home Scouting Tracker · \(Date.now.formatted(date: .abbreviated, time: .omitted))")
            draw(in: &layout)
        }
    }

    private func draw(in layout: inout Layout) {
        layout.text(boy.name, .boldSystemFont(ofSize: 24))
        let born = Day.display(boy.birthdate).map { "Born \($0)" }
        layout.text([boy.age.map { "Age \($0)" }, born].compactMap { $0 }.joined(separator: " · "), .systemFont(ofSize: 11), .darkGray)

        layout.heading("Summary")
        for rank in tracker.curriculum.ranks {
            let tally = tracker.tally(rank, for: boy.id)
            layout.columns(rank.short, "\(tally.done) of \(tally.total)\(tally.isComplete ? "  ✓" : "")")
        }
        let project = tracker.projectTally(for: boy.id)
        layout.columns("Eagle Project", "\(project.done) of \(project.total)\(project.isComplete ? "  ✓" : "")")

        layout.heading("Running Totals")
        for total in tracker.curriculum.totals {
            let value = tracker.text("totals", boy.id, total.id)
            layout.columns(total.name, value.isEmpty ? "0" : value)
        }

        section("Plan", [("Gaps to close", tracker.text("scouts", boy.id, "gaps")), ("Next steps", tracker.text("scouts", boy.id, "plan"))], in: &layout)

        for rank in tracker.curriculum.ranks where hasEntries(rank) {
            layout.heading(rank.name)
            for requirement in rank.reqs {
                let key = "\(rank.id).\(requirement.id)"
                let isDone = tracker.isDone(requirement, in: rank, for: boy.id)
                layout.columns("\(isDone ? "☑" : "☐")  \(requirement.text)", Day.display(tracker.text("checks", key, boy.id, "date")) ?? "")
                layout.text(tracker.text("checks", key, boy.id, "note"), .italicSystemFont(ofSize: 10), .darkGray, indent: 20)
            }
            let signer = tracker.text("checks", "\(rank.id).__signoff", boy.id, "note")
            if !signer.isEmpty { layout.text("Rank signed off by \(signer)", .boldSystemFont(ofSize: 11)) }
        }

        if tracker.curriculum.stages.contains(where: { stage in ["date", "text", "by"].contains { !tracker.text("projects", boy.id, stage.id, $0).isEmpty } }) {
            layout.heading("Eagle Project")
            for stage in tracker.curriculum.stages {
                let date = tracker.text("projects", boy.id, stage.id, "date")
                let signer = tracker.text("projects", boy.id, stage.id, "by")
                layout.columns("\(date.isEmpty ? "☐" : "☑")  \(stage.name)", Day.display(date) ?? "")
                layout.text(tracker.text("projects", boy.id, stage.id, "text"), .systemFont(ofSize: 10), .darkGray, indent: 20)
                if !signer.isEmpty { layout.text("Approved by \(signer)", .italicSystemFont(ofSize: 10), .darkGray, indent: 20) }
            }
        }

        for entry in tracker.entries("reflections") where entry.object?["scout"]?.text == boy.id {
            let id = entry.id ?? ""
            let activity = tracker.text("reflections", id, "activity")
            let day = Day.display(tracker.text("reflections", id, "date"))
            var lines: [(String, String)] = []
            for point in tracker.curriculum.law {
                lines.append((point, tracker.text("reflections", id, "law", point, "show")))
                lines.append(("\(point), to do better", tracker.text("reflections", id, "law", point, "better")))
            }
            lines.append(("Duty to God / family discussion", tracker.text("reflections", id, "duty")))
            lines.append(("Father’s note", tracker.text("reflections", id, "note")))
            section((["Reflection", activity.isEmpty ? nil : activity, day].compactMap { $0 }).joined(separator: " · "), lines, in: &layout)
        }
    }

    private func hasEntries(_ rank: Rank) -> Bool {
        (rank.reqs.map(\.id) + ["__signoff"]).contains { id in
            guard let entry = tracker.root.value(at: ["checks", "\(rank.id).\(id)", boy.id])?.object else { return false }
            return entry.values.contains { $0.bool || !$0.text.isEmpty }
        }
    }

    private func section(_ title: String, _ lines: [(String, String)], in layout: inout Layout) {
        let filled = lines.filter { !$0.1.isEmpty }
        guard !filled.isEmpty else { return }
        layout.heading(title)
        for (label, text) in filled {
            layout.text(label, .boldSystemFont(ofSize: 10), .darkGray)
            layout.text(text, .systemFont(ofSize: 11))
        }
    }

    /// Places text down the page and starts a new page when one fills up.
    private struct Layout {
        let context: UIGraphicsPDFRendererContext
        let footer: String
        private var y = CGFloat.infinity
        private var pageNumber = 0
        private var width: CGFloat { page.width - 2 * margin }
        private var bottom: CGFloat { page.height - margin - 16 }

        init(context: UIGraphicsPDFRendererContext, footer: String) {
            self.context = context
            self.footer = footer
        }

        private mutating func makeRoom(for height: CGFloat) {
            guard y + height > bottom else { return }
            context.beginPage()
            pageNumber += 1
            y = margin
            styled("\(footer) · Page \(pageNumber)", .systemFont(ofSize: 9), .gray).draw(at: CGPoint(x: margin, y: page.height - margin))
        }

        private func styled(_ text: String, _ font: UIFont, _ color: UIColor) -> NSAttributedString {
            NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
        }

        private func height(_ text: NSAttributedString, _ width: CGFloat) -> CGFloat {
            ceil(text.boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil).height)
        }

        mutating func heading(_ title: String) {
            // Room for a couple of lines, so a heading is never stranded.
            y += 14
            makeRoom(for: 60)
            text(title, .boldSystemFont(ofSize: 14))
            UIColor.lightGray.setFill()
            context.fill(CGRect(x: margin, y: y, width: width, height: 0.5))
            y += 5
        }

        /// Splits text taller than what's left of the page by paragraph, then by word.
        mutating func text(_ string: String, _ font: UIFont, _ color: UIColor = .black, indent: CGFloat = 0) {
            for paragraph in string.split(separator: "\n") {
                var words = paragraph.split(separator: " ")[...]
                while !words.isEmpty {
                    makeRoom(for: font.lineHeight + 4)
                    var count = words.count
                    var line = styled(words.joined(separator: " "), font, color)
                    while count > 1, height(line, width - indent) > bottom - y {
                        count = max(1, count * 3 / 4)
                        line = styled(words.prefix(count).joined(separator: " "), font, color)
                    }
                    let size = height(line, width - indent)
                    line.draw(with: CGRect(x: margin + indent, y: y, width: width - indent, height: size), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
                    y += size + 3
                    words = words.dropFirst(count)
                }
            }
        }

        mutating func columns(_ left: String, _ right: String) {
            let leftText = styled(left, .systemFont(ofSize: 11), .black)
            let rightText = styled(right, .systemFont(ofSize: 11), .darkGray)
            let leftWidth = width - 96
            let size = height(leftText, leftWidth)
            makeRoom(for: size + 4)
            leftText.draw(with: CGRect(x: margin, y: y, width: leftWidth, height: size), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
            rightText.draw(at: CGPoint(x: margin + width - rightText.size().width, y: y))
            y += size + 4
        }
    }
}
