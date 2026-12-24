import Foundation
import UserNotifications

struct ReminderPlan {
    var doseDays: [String] = []
    var refillDay: String?
    var minutes = 0
}

enum Reminders {
    static func requestPermission() async -> Bool {
        let center = UNUserNotificationCenter.current()
        return (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func apply(_ plan: ReminderPlan) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        for day in plan.doseDays {
            schedule("Time for today's.", id: "dose-\(day)", day: day, minutes: plan.minutes)
        }
        if let day = plan.refillDay {
            schedule("Running low. Time to restock.", id: "refill", day: day, minutes: plan.minutes)
        }
    }

    private static func schedule(_ body: String, id: String, day: String, minutes: Int) {
        var parts = Day.calendar.dateComponents([.year, .month, .day], from: Day.date(from: day))
        parts.hour = minutes / 60
        parts.minute = minutes % 60
        guard let date = Day.calendar.date(from: parts), date > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = "Dozy"
        content.body = body
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }
}
