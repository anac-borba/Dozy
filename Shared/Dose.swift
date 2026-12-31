import Foundation

enum Weekday: String, CaseIterable, Identifiable {
    case monday = "Monday"
    case tuesday = "Tuesday"
    case wednesday = "Wednesday"
    case thursday = "Thursday"
    case friday = "Friday"
    case saturday = "Saturday"
    case sunday = "Sunday"

    var id: String { rawValue }
    var abbreviation: String { String(rawValue.prefix(3)) }
    var index: Int { Self.allCases.firstIndex(of: self) ?? 0 }
}

enum DoseStatus: String {
    case taken = "Taken"
    case missed = "Missed"
    case untracked = "Not tracked"
    case today = "Due today"
    case upcoming = "Upcoming"
}

struct DoseRecord: Codable {
    var trackingStart: String
    var packStart: String
    var takenDays: Set<String>
    var takenTimes: [String: Date]?
    var stockUsedOn: String?
}

enum Day {
    static var calendar: Calendar { Calendar(identifier: .gregorian) }

    static func key(for date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static func date(from key: String) -> Date {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return Date() }
        let components = DateComponents(year: parts[0], month: parts[1], day: parts[2])
        return calendar.date(from: components) ?? Date()
    }

    static func shift(_ key: String, by days: Int) -> String {
        let start = date(from: key)
        let shifted = calendar.date(byAdding: .day, value: days, to: start) ?? start
        return self.key(for: shifted)
    }

    static func monthKeys(containing key: String, offset: Int) -> [String] {
        let parts = calendar.dateComponents([.year, .month], from: date(from: key))
        guard let current = calendar.date(from: parts),
              let first = calendar.date(byAdding: .month, value: offset, to: current),
              let days = calendar.range(of: .day, in: .month, for: first)
        else { return [key] }
        let start = self.key(for: first)
        return days.map { shift(start, by: $0 - 1) }
    }

    static func distance(from start: String, to end: String) -> Int {
        calendar.dateComponents([.day], from: date(from: start), to: date(from: end)).day ?? 0
    }

    static func mondayIndex(of key: String) -> Int {
        (calendar.component(.weekday, from: date(from: key)) + 5) % 7
    }
}

extension DoseRecord {
    func status(on key: String, today: String) -> DoseStatus {
        if takenDays.contains(key) { return .taken }
        if key == today { return .today }
        if key > today { return .upcoming }
        return key < trackingStart ? .untracked : .missed
    }
}

enum Storage {
    static let recordKey = "dozy.doseRecord"
    static let profileKey = "dozy.profile"

    static let group = "group.com.anacborba.dozy"

    static let shared: UserDefaults? = FileManager.default
        .containerURL(forSecurityApplicationGroupIdentifier: group)
        .flatMap { _ in UserDefaults(suiteName: group) }

    static var defaults: UserDefaults { shared ?? .standard }

    static func moveToSharedGroup() {
        guard let shared else { return }
        let old = UserDefaults.standard
        for key in [recordKey, profileKey] {
            guard let data = old.data(forKey: key) else { continue }
            if shared.data(forKey: key) == nil { shared.set(data, forKey: key) }
            old.removeObject(forKey: key)
        }
    }

    static func save<Value: Encodable>(_ value: Value, key: String) {
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
    }

    static func load<Value: Decodable>(_ type: Value.Type, key: String) -> Value? {
        guard let data = defaults.data(forKey: key) else { return nil }
        if let value = try? JSONDecoder().decode(type, from: data) { return value }
        defaults.set(data, forKey: key + ".unreadable")
        return nil
    }
}
