import SwiftUI
import WidgetKit

struct DoseEntry: TimelineEntry {
    let date: Date
    let dose: DoseSnapshot
}

struct DoseProvider: TimelineProvider {
    private static let daysAhead = 3

    func placeholder(in context: Context) -> DoseEntry {
        let today = Day.key(for: Date())
        let monday = Day.shift(today, by: -Day.mondayIndex(of: today))
        let taken = Set((0..<Day.mondayIndex(of: today)).map { Day.shift(monday, by: $0) })
        let record = DoseRecord(trackingStart: monday, packStart: monday, takenDays: taken)
        return DoseEntry(date: Date(), dose: DoseSnapshot(record: record, imprint: Profile.initial.imprint, todayKey: today))
    }

    func getSnapshot(in context: Context, completion: @escaping (DoseEntry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : entry(on: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DoseEntry>) -> Void) {
        let now = Date()
        let midnight = Day.calendar.startOfDay(for: now)
        let nextDays = (1...Self.daysAhead).compactMap { Day.calendar.date(byAdding: .day, value: $0, to: midnight) }
        completion(Timeline(entries: ([now] + nextDays).map(entry), policy: .atEnd))
    }

    private func entry(on date: Date) -> DoseEntry {
        let today = Day.key(for: date)
        let record = Storage.load(DoseRecord.self, key: Storage.recordKey) ?? DoseRecord(
            trackingStart: today,
            packStart: Day.shift(today, by: -Day.mondayIndex(of: today)),
            takenDays: []
        )
        let profile = Storage.load(Profile.self, key: Storage.profileKey) ?? .initial
        return DoseEntry(date: date, dose: DoseSnapshot(record: record, imprint: profile.imprint, todayKey: today))
    }
}

struct DozyWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DoseEntry

    var body: some View {
        content.containerBackground(for: .widget) { DozyPalette.backdrop }
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryCircular: LockScreenWidgetView(dose: entry.dose)
        case .systemMedium: WeekWidgetView(dose: entry.dose)
        default: TodayWidgetView(dose: entry.dose)
        }
    }
}

@main
struct DozyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DozyWidget", provider: DoseProvider()) { DozyWidgetView(entry: $0) }
            .configurationDisplayName("Today")
            .description("See if you've had today's pill. Tap to open the pack.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular])
    }
}
