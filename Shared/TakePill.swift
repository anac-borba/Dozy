import AppIntents
import Foundation

/// The widget's button. A `LiveActivityIntent` runs in the app's own process, which is the only one that can cancel today's reminder.
struct TakePillIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Take today's pill"
    static let isDiscoverable = false

    @Parameter(title: "Day")
    var day: String

    init() {}

    init(day: String) {
        self.day = day
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        TakePill.mark(day)
        return .result()
    }
}

@MainActor
enum TakePill {
    /// The app replaces this with its own store. On its own, it only writes the dose, and the app picks it up when it opens.
    static var mark: (String) -> Void = { day in
        guard day == Day.key(for: Date()), var record = Storage.load(DoseRecord.self, key: Storage.recordKey) else { return }
        var profile = Storage.load(Profile.self, key: Storage.profileKey) ?? .initial
        guard record.take(on: day, at: Date(), from: &profile) else { return }
        Storage.save(record, key: Storage.recordKey)
        Storage.save(profile, key: Storage.profileKey)
    }
}

extension DoseRecord {
    /// Returns false when the day was already marked, so a second tap can't use a second pill.
    mutating func take(on day: String, at time: Date, from profile: inout Profile) -> Bool {
        guard takenDays.insert(day).inserted else { return false }
        takenTimes = (takenTimes ?? [:]).merging([day: time]) { $1 }
        if let stock = profile.stock, stock > 0 {
            profile.stock = stock - 1
            stockUsedOn = day
        }
        return true
    }
}
