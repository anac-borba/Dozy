import Foundation
import Observation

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

struct Medication {
    let name: String
    let strength: String
    let instructions: String
    let lot: String
    let expiry: String

    static let example = Medication(
        name: "Exemplina",
        strength: "10 mg",
        instructions: "14 comprimidos · 1 por dia",
        lot: "A00000",
        expiry: "00/0000"
    )
}

struct DoseRecord: Codable {
    var trackingStart: String
    var packStart: String
    var takenDays: Set<String>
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

    static func distance(from start: String, to end: String) -> Int {
        calendar.dateComponents([.day], from: date(from: start), to: date(from: end)).day ?? 0
    }

    static func mondayIndex(of key: String) -> Int {
        (calendar.component(.weekday, from: date(from: key)) + 5) % 7
    }
}

@MainActor
@Observable
final class DoseStore {
    static let packSize = 14
    private static let storageKey = "dozy.doseRecord"

    let medication: Medication
    private(set) var record: DoseRecord
    private(set) var todayKey: String
    private let defaults: UserDefaults?

    init(medication: Medication, record: DoseRecord, defaults: UserDefaults? = nil) {
        self.medication = medication
        self.record = record
        self.defaults = defaults
        self.todayKey = Day.key(for: Date())
        refreshToday()
    }

    static func saved() -> DoseStore {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: storageKey),
           let record = try? JSONDecoder().decode(DoseRecord.self, from: data) {
            return DoseStore(medication: .example, record: record, defaults: defaults)
        }
        let today = Day.key(for: Date())
        let record = DoseRecord(
            trackingStart: today,
            packStart: Day.shift(today, by: -Day.mondayIndex(of: today)),
            takenDays: []
        )
        let store = DoseStore(medication: .example, record: record, defaults: defaults)
        store.save()
        return store
    }

    static func sample() -> DoseStore {
        let today = Day.key(for: Date())
        let todayIndex = Day.mondayIndex(of: today) + 7
        let start = Day.shift(today, by: -todayIndex)
        let missedTuesday = 1
        let taken = (0..<todayIndex)
            .filter { $0 != missedTuesday }
            .map { Day.shift(start, by: $0) }
        let record = DoseRecord(trackingStart: start, packStart: start, takenDays: Set(taken))
        return DoseStore(medication: .example, record: record)
    }

    var today: Date { Day.date(from: todayKey) }

    var todayIndex: Int { Day.distance(from: record.packStart, to: todayKey) }

    var isTodayTaken: Bool { record.takenDays.contains(todayKey) }

    var streak: Int {
        var key = isTodayTaken ? todayKey : Day.shift(todayKey, by: -1)
        var count = 0
        while record.takenDays.contains(key) {
            count += 1
            key = Day.shift(key, by: -1)
        }
        return count
    }

    var headline: String {
        if let missed = lastMissedIndex {
            return "\(name(ofMissedDay: missed)) got missed."
        }
        return isTodayTaken ? "That's today sorted." : "One today."
    }

    var detail: String {
        if lastMissedIndex != nil { return "Leave it. Don't take two." }
        return isTodayTaken ? "Nothing else to do." : "That's all."
    }

    func status(of index: Int) -> DoseStatus {
        let key = Day.shift(record.packStart, by: index)
        if record.takenDays.contains(key) { return .taken }
        if key == todayKey { return .today }
        if key > todayKey { return .upcoming }
        return key < record.trackingStart ? .untracked : .missed
    }

    func takeToday() {
        guard !isTodayTaken else { return }
        record.takenDays.insert(todayKey)
        save()
    }

    func undoToday() {
        guard isTodayTaken else { return }
        record.takenDays.remove(todayKey)
        save()
    }

    func refreshToday() {
        todayKey = Day.key(for: Date())
        let index = todayIndex
        guard !(0..<Self.packSize).contains(index) else { return }
        let packs = Int((Double(index) / Double(Self.packSize)).rounded(.down))
        record.packStart = Day.shift(record.packStart, by: packs * Self.packSize)
        save()
    }

    private func save() {
        guard let defaults, let data = try? JSONEncoder().encode(record) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }

    private var lastMissedIndex: Int? {
        (0..<Self.packSize).last { status(of: $0) == .missed }
    }

    private func name(ofMissedDay index: Int) -> String {
        if index == todayIndex - 1 { return "Yesterday" }
        let weekday = Weekday.allCases[index % 7].rawValue
        return index / 7 < todayIndex / 7 ? "Last \(weekday)" : weekday
    }
}
