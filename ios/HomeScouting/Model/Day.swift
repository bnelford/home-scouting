import Foundation

/// Calendar days stored as "2026-12-27", the format the website uses.
enum Day {
    static let calendar = Calendar(identifier: .gregorian)

    static func string(_ date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    static func date(_ string: String) -> Date? {
        let parts = string.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        let components = DateComponents(year: parts[0], month: parts[1], day: parts[2])
        guard components.isValidDate(in: calendar) else { return nil }
        return calendar.date(from: components)
    }

    static func display(_ string: String) -> String? {
        date(string)?.formatted(date: .abbreviated, time: .omitted)
    }

    static func age(_ birthdate: String, on now: Date = .now) -> Int? {
        guard let birth = date(birthdate), birth <= now else { return nil }
        return calendar.dateComponents([.year], from: birth, to: now).year
    }

    static func monthsUntil18(_ birthdate: String, on now: Date = .now) -> Int? {
        guard let birth = date(birthdate), let adult = calendar.date(byAdding: .year, value: 18, to: birth) else { return nil }
        return calendar.dateComponents([.month], from: now, to: adult).month
    }
}
