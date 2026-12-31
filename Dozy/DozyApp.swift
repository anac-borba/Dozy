import SwiftUI

@main
struct DozyApp: App {
    private let usesSampleData = ProcessInfo.processInfo.arguments.contains("--sample")

    init() {
        TakePill.mark = { DoseStore.shared.take(on: $0) }
    }

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--widgets") {
                WidgetGallery(store: .sample())
            } else {
                root
            }
            #else
            root
            #endif
        }
    }

    private var root: some View {
        RootView(store: usesSampleData ? .sample() : .shared)
    }
}

#if DEBUG
private struct WidgetGallery: View {
    let store: DoseStore

    var body: some View {
        VStack(spacing: 20) {
            HStack(spacing: 20) {
                TodayWidgetView(dose: snapshot(isTaken: false)).modifier(WidgetFrame(width: 158))
                TodayWidgetView(dose: snapshot(isTaken: true)).modifier(WidgetFrame(width: 158))
            }
            WeekWidgetView(dose: snapshot(isTaken: false)).modifier(WidgetFrame(width: 338))
            WeekWidgetView(dose: snapshot(isTaken: true)).modifier(WidgetFrame(width: 338))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.gray)
    }

    private func snapshot(isTaken: Bool) -> DoseSnapshot {
        var record = store.record
        if isTaken {
            record.takenDays.insert(store.todayKey)
            record.takenTimes = [store.todayKey: DozyDate.exampleTime(on: store.todayKey, minutes: 482)]
        }
        return DoseSnapshot(record: record, imprint: store.profile.imprint, todayKey: store.todayKey)
    }
}

private struct WidgetFrame: ViewModifier {
    let width: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(16)
            .frame(width: width, height: 158)
            .background(DozyPalette.backdrop, in: RoundedRectangle(cornerRadius: 22))
    }
}
#endif
