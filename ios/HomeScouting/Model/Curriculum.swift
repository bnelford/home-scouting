import Foundation
import JavaScriptCore

struct Requirement: Decodable, Identifiable, Hashable {
    let id: String
    let text: String
    let detail: String?
    /// Placeholder for a per-boy note. Nil when the requirement has no note.
    let input: String?
}

struct Rank: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    let short: String
    let ages: String?
    let badge: String?
    let blurb: String?
    let note: String?
    let reqs: [Requirement]
}

struct ProjectStage: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
    let area: String?
    let text: String?
    var prompt: String { area ?? text ?? "Notes" }
}

struct RunningTotal: Decodable, Identifiable, Hashable {
    let id: String
    let name: String
}

/// Requirements come from the bundled index.html, so the website and the app
/// share one copy and an edit there shows up in both.
struct Curriculum: Decodable {
    struct Section: Decodable, Identifiable {
        let section: String
        let ranks: [Rank]
        var id: String { section }
    }

    let sections: [Section]
    let stages: [ProjectStage]
    let totals: [RunningTotal]
    let law: [String]
    let colors: [String]
    let maxBoys: Int

    var ranks: [Rank] { sections.flatMap(\.ranks) }

    static let shared: Curriculum = {
        do {
            guard let url = Bundle.main.url(forResource: "index", withExtension: "html") else { throw ParseError.missing("index.html") }
            return try Curriculum(html: String(contentsOf: url, encoding: .utf8))
        } catch {
            fatalError("Can’t read the requirements from index.html: \(error)")
        }
    }()

    enum ParseError: Error { case missing(String), script(String) }

    /// Runs the block of constants in the page's script and reads the result.
    init(html: String) throws {
        guard let start = html.range(of: "const CURRICULUM = ["),
              let end = html.range(of: "const STORAGE_KEY", range: start.upperBound..<html.endIndex)
        else { throw ParseError.missing("CURRICULUM … STORAGE_KEY") }
        let context = JSContext()!
        let json = context.evaluateScript("""
            (function () {
            \(html[start.lowerBound..<end.lowerBound])
            return JSON.stringify({ sections: CURRICULUM, stages: PROJECT_STAGES, totals: TOTALS, law: LAW, colors: COLORS, maxBoys: MAX_SCOUTS });
            })()
            """)
        if let exception = context.exception { throw ParseError.script(exception.toString()) }
        self = try JSONDecoder().decode(Curriculum.self, from: Data((json?.toString() ?? "").utf8))
    }
}
