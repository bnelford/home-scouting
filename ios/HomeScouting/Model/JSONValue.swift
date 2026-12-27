import Foundation

/// The tracker's data as plain JSON. Working on the JSON itself, rather than
/// fixed structs, means anything the website adds later survives a trip
/// through the app.
enum JSONValue: Codable, Equatable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { self = .null }
        else if let value = try? container.decode(Bool.self) { self = .bool(value) }
        else if let value = try? container.decode(Double.self) { self = .number(value) }
        else if let value = try? container.decode(String.self) { self = .string(value) }
        else if let value = try? container.decode([JSONValue].self) { self = .array(value) }
        else { self = .object(try container.decode([String: JSONValue].self)) }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .null: try container.encodeNil()
        case .bool(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .string(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        }
    }

    var array: [JSONValue]? { if case .array(let value) = self { value } else { nil } }
    var object: [String: JSONValue]? { if case .object(let value) = self { value } else { nil } }
    var bool: Bool { if case .bool(let value) = self { value } else { false } }

    var text: String {
        switch self {
        case .string(let value): value
        case .number(let value): value.formatted(.number.grouping(.never).precision(.fractionLength(0...6)).locale(Locale(identifier: "en_US_POSIX")))
        default: ""
        }
    }

    var id: String? { object?["id"]?.text }

    /// Follows object keys. In an array, a key is matched against item ids.
    func value(at path: some Collection<String>) -> JSONValue? {
        guard let key = path.first else { return self }
        let next: JSONValue? = switch self {
        case .object(let members): members[key]
        case .array(let items): items.first { $0.id == key }
        default: nil
        }
        return next?.value(at: path.dropFirst())
    }

    /// Creates missing objects along the way, but never a missing array item.
    mutating func set(_ value: JSONValue, at path: some Collection<String>) {
        guard let key = path.first else { self = value; return }
        if case .array(var items) = self {
            guard let index = items.firstIndex(where: { $0.id == key }) else { return }
            items[index].set(value, at: path.dropFirst())
            self = .array(items)
        } else {
            var members = object ?? [:]
            var next = members[key] ?? .null
            next.set(value, at: path.dropFirst())
            members[key] = next
            self = .object(members)
        }
    }
}
