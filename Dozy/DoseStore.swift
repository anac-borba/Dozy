import Foundation
import Observation
import SwiftUI
import WidgetKit

struct DoseMessage: Hashable {
    let headline: String
    let detail: String
}

@MainActor
@Observable
final class DoseStore {
    static let packSize = PackLayout.slots

    private(set) var profile: Profile
    private(set) var record: DoseRecord
    private(set) var todayKey: String
    private let defaults: UserDefaults?

    init(profile: Profile, record: DoseRecord, defaults: UserDefaults? = nil) {
        self.profile = profile
        self.record = record
        self.defaults = defaults
        self.todayKey = Day.key(for: Date())
        SoundPlayer.shared.isEnabled = profile.isSoundOn
        refreshToday()
    }

    static let shared = saved()

    private static func saved() -> DoseStore {
        Storage.moveToSharedGroup()
        return DoseStore(
            profile: Storage.load(Profile.self, key: Storage.profileKey) ?? .initial,
            record: Storage.load(DoseRecord.self, key: Storage.recordKey) ?? newRecord(),
            defaults: Storage.defaults
        )
    }

    static func sample() -> DoseStore {
        let today = Day.key(for: Date())
        let todayIndex = Day.mondayIndex(of: today) + 7
        let start = Day.shift(today, by: -todayIndex)
        let missedTuesday = 1
        let taken = (0..<todayIndex)
            .filter { $0 != missedTuesday }
            .map { Day.shift(start, by: $0) }
        let times = taken.enumerated().map { offset, key in
            (key, DozyDate.exampleTime(on: key, minutes: 482 + offset * 7 % 23))
        }
        let record = DoseRecord(
            trackingStart: start,
            packStart: start,
            takenDays: Set(taken),
            takenTimes: Dictionary(uniqueKeysWithValues: times)
        )
        var profile = Profile.initial
        profile.lot = "2281A"
        profile.expiry = "03/2028"
        profile.stock = 18
        return DoseStore(profile: profile, record: record)
    }

    private static func newRecord() -> DoseRecord {
        let today = Day.key(for: Date())
        return DoseRecord(
            trackingStart: today,
            packStart: Day.shift(today, by: -Day.mondayIndex(of: today)),
            takenDays: []
        )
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

    var longestStreak: Int {
        var longest = 0
        var run = 0
        var previous: String?
        for key in record.takenDays.sorted() {
            let isConsecutive = previous.map { Day.shift($0, by: 1) == key } ?? false
            run = isConsecutive ? run + 1 : 1
            longest = max(longest, run)
            previous = key
        }
        return longest
    }

    var lastCoveredDay: String? {
        guard let stock = profile.stock, stock > 0 else { return nil }
        return Day.shift(todayKey, by: isTodayTaken ? stock : stock - 1)
    }

    var csv: String {
        let length = max(Day.distance(from: record.trackingStart, to: todayKey), 0)
        let rows = (0...length).map { offset -> String in
            let key = Day.shift(record.trackingStart, by: offset)
            let time = record.takenTimes?[key].map(DozyDate.time) ?? ""
            return "\(key),\(status(on: key).rawValue),\(time)"
        }
        return (["Date,Status,Time"] + rows).joined(separator: "\n")
    }

    var takenTime: Date? { record.takenTimes?[todayKey] }

    func message(selecting index: Int?) -> DoseMessage {
        guard let index, status(of: index) != .today else { return todayMessage }
        let weekday = weekdayName(of: index)
        switch status(of: index) {
        case .missed:
            return missedMessage(for: index)
        case .taken:
            return DoseMessage(headline: "That's \(weekday) done.", detail: "Nothing to do here.")
        case .untracked:
            return DoseMessage(headline: "That was before Dozy.", detail: "Nothing to catch up on.")
        case .today, .upcoming:
            let isNextWeek = index / 7 > todayIndex / 7
            return DoseMessage(
                headline: isNextWeek ? "That's next \(weekday)'s." : "That's \(weekday)'s.",
                detail: isTodayTaken ? "You've already had today's." : "Today is \(weekdayName(of: todayIndex))."
            )
        }
    }

    func status(of index: Int) -> DoseStatus {
        status(on: Day.shift(record.packStart, by: index))
    }

    func status(on key: String) -> DoseStatus {
        record.status(on: key, today: todayKey)
    }

    func takeToday() {
        guard record.take(on: todayKey, at: Date(), from: &profile) else { return }
        save()
    }

    /// A widget left on the screen past midnight still asks for yesterday, and that tap is ignored.
    func take(on day: String) {
        refreshToday()
        if day == todayKey { takeToday() }
    }

    /// Reads what the widget may have written while the app was away.
    func reload() {
        if defaults != nil {
            profile = Storage.load(Profile.self, key: Storage.profileKey) ?? profile
            record = Storage.load(DoseRecord.self, key: Storage.recordKey) ?? record
        }
        refreshToday()
    }

    func undoToday() {
        guard isTodayTaken else { return }
        record.takenDays.remove(todayKey)
        record.takenTimes?[todayKey] = nil
        if record.stockUsedOn == todayKey, let stock = profile.stock {
            profile.stock = stock + 1
        }
        record.stockUsedOn = nil
        save()
    }

    /// A day marked later has no time, which is how it can be told apart and put back.
    func isLate(_ key: String) -> Bool {
        key != todayKey && record.takenDays.contains(key) && record.takenTimes?[key] == nil
    }

    func fix(_ key: String) {
        if isLate(key) {
            record.takenDays.remove(key)
            if let stock = profile.stock { profile.stock = min(stock + 1, 999) }
        } else if status(on: key) == .missed {
            record.takenDays.insert(key)
            if let stock = profile.stock, stock > 0 { profile.stock = stock - 1 }
        }
        save()
    }

    func addBox(count: Int, lot: String, expiry: String) {
        update {
            $0.stock = ($0.stock ?? 0) + count
            $0.lot = lot.trimmingCharacters(in: .whitespaces)
            $0.expiry = expiry.trimmingCharacters(in: .whitespaces)
        }
    }

    func setNotification(_ setting: WritableKeyPath<Profile, Bool>, to isOn: Bool) async -> Bool {
        if isOn {
            guard await Reminders.requestPermission() else { return false }
        }
        update { $0[keyPath: setting] = isOn }
        return true
    }

    func update(_ change: (inout Profile) -> Void) {
        change(&profile)
        SoundPlayer.shared.isEnabled = profile.isSoundOn
        save()
    }

    func binding<Value>(_ keyPath: WritableKeyPath<Profile, Value>) -> Binding<Value> {
        Binding {
            self.profile[keyPath: keyPath]
        } set: { value in
            self.update { $0[keyPath: keyPath] = value }
        }
    }

    var stockBinding: Binding<Int> {
        Binding {
            self.profile.stock ?? 0
        } set: { value in
            self.update { $0.stock = value }
        }
    }

    func deleteAll() {
        profile = .initial
        record = Self.newRecord()
        update { _ in }
    }

    func refreshToday() {
        todayKey = Day.key(for: Date())
        let index = todayIndex
        if !(0..<Self.packSize).contains(index) {
            let packs = Int((Double(index) / Double(Self.packSize)).rounded(.down))
            record.packStart = Day.shift(record.packStart, by: packs * Self.packSize)
        }
        save()
    }

    private func save() {
        guard let defaults else { return }
        let encoder = JSONEncoder()
        if let data = try? encoder.encode(record) { defaults.set(data, forKey: Storage.recordKey) }
        if let data = try? encoder.encode(profile) { defaults.set(data, forKey: Storage.profileKey) }
        Reminders.apply(reminderPlan)
        WidgetCenter.shared.reloadAllTimelines()
    }

    private var reminderPlan: ReminderPlan {
        var plan = ReminderPlan(minutes: profile.reminderMinutes)
        if profile.isReminderOn {
            plan.doseDays = (0..<30)
                .map { Day.shift(todayKey, by: $0) }
                .filter { !record.takenDays.contains($0) }
        }
        if profile.isRefillAlertOn, let last = lastCoveredDay {
            plan.refillDay = Day.shift(last, by: -profile.refillLeadDays)
        }
        return plan
    }

    private var todayMessage: DoseMessage {
        let weekday = weekdayName(of: todayIndex)
        if isTodayTaken {
            let time = profile.isReminderOn ? " at \(DozyDate.time(minutes: profile.reminderMinutes))" : ""
            return DoseMessage(headline: "That's \(weekday) done.", detail: "Next one tomorrow\(time).")
        }
        if todayIndex > 0, status(of: todayIndex - 1) == .missed {
            return missedMessage(for: todayIndex - 1)
        }
        return DoseMessage(headline: "Time for \(weekday)'s pill.", detail: "One, and you're done.")
    }

    private func missedMessage(for index: Int) -> DoseMessage {
        DoseMessage(
            headline: "\(name(ofMissedDay: index)) got missed.",
            detail: "Leave it. Don't take two."
        )
    }

    private func name(ofMissedDay index: Int) -> String {
        if index == todayIndex - 1 { return "Yesterday" }
        let weekday = weekdayName(of: index)
        return index / 7 < todayIndex / 7 ? "Last \(weekday)" : weekday
    }

    private func weekdayName(of index: Int) -> String {
        Weekday.allCases[index % 7].rawValue
    }
}
