import SwiftUI

enum Appearance: String, Codable, CaseIterable, Identifiable {
    case auto = "Auto"
    case light = "Light"
    case dark = "Dark"

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .auto: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

struct Profile: Codable, Equatable {
    var ownerName: String
    var medicationName: String
    var strength: String
    var lot = ""
    var expiry = ""
    var stock: Int?
    var refillLeadDays = 7
    var isRefillAlertOn = false
    var isReminderOn = false
    var reminderMinutes = 8 * 60
    var isSoundOn = true
    var appearance = Appearance.auto

    var avatar: String {
        ownerName.trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() } ?? "D"
    }

    var imprint: String {
        String(strength.prefix { $0.isNumber }.prefix(3))
    }

    var isExpired: Bool {
        let parts = expiry.split(separator: "/").compactMap { Int($0) }
        guard parts.count == 2, (1...12).contains(parts[0]) else { return false }
        let nextMonth = DateComponents(year: parts[1], month: parts[0] + 1, day: 1)
        guard let end = Day.calendar.date(from: nextMonth) else { return false }
        return Date() >= end
    }
}

extension Profile {
    init(from decoder: Decoder) throws {
        let saved = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            ownerName: try saved.decodeIfPresent(String.self, forKey: .ownerName) ?? "",
            medicationName: try saved.decodeIfPresent(String.self, forKey: .medicationName) ?? "",
            strength: try saved.decodeIfPresent(String.self, forKey: .strength) ?? ""
        )
        lot = try saved.decodeIfPresent(String.self, forKey: .lot) ?? lot
        expiry = try saved.decodeIfPresent(String.self, forKey: .expiry) ?? expiry
        stock = try saved.decodeIfPresent(Int.self, forKey: .stock)
        refillLeadDays = try saved.decodeIfPresent(Int.self, forKey: .refillLeadDays) ?? refillLeadDays
        isRefillAlertOn = try saved.decodeIfPresent(Bool.self, forKey: .isRefillAlertOn) ?? isRefillAlertOn
        isReminderOn = try saved.decodeIfPresent(Bool.self, forKey: .isReminderOn) ?? isReminderOn
        reminderMinutes = try saved.decodeIfPresent(Int.self, forKey: .reminderMinutes) ?? reminderMinutes
        isSoundOn = try saved.decodeIfPresent(Bool.self, forKey: .isSoundOn) ?? isSoundOn
        appearance = (try? saved.decodeIfPresent(Appearance.self, forKey: .appearance)) ?? appearance
    }
}

enum DozyDate {
    private static let english = Locale(identifier: "en_US")

    static func day(_ date: Date, month: Date.FormatStyle.Symbol.Month = .wide) -> String {
        let base = Date.FormatStyle.dateTime.locale(english)
        let parts = [
            date.formatted(base.weekday(.abbreviated)),
            date.formatted(base.day()),
            date.formatted(base.month(month))
        ]
        return parts.joined(separator: " ")
    }

    static func month(_ date: Date) -> String {
        date.formatted(Date.FormatStyle.dateTime.month(.wide).year().locale(english))
    }

    static func time(_ date: Date) -> String {
        date.formatted(Date.FormatStyle.dateTime.hour().minute().locale(english)).lowercased()
    }

    static func time(minutes: Int) -> String {
        time(clock(minutes: minutes))
    }

    static func clock(minutes: Int) -> Date {
        Day.calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
    }

    static func exampleTime(on key: String, minutes: Int) -> Date {
        Day.date(from: key).addingTimeInterval(Double(minutes) * 60)
    }

    static func minutes(from date: Date) -> Int {
        let parts = Day.calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }
}
