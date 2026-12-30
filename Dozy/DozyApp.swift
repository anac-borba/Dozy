import SwiftUI

@main
struct DozyApp: App {
    private let usesSampleData = ProcessInfo.processInfo.arguments.contains("--sample")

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
        RootView(store: usesSampleData ? .sample() : .saved())
    }
}

#if DEBUG
private struct WidgetGallery: View {
    let store: DoseStore

    var body: some View {
        VStack(spacing: 24) {
            row
            Color.clear.frame(height: 1).onAppear { store.takeToday() }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.gray)
    }

    private var row: some View {
        VStack(spacing: 20) {
            HStack(spacing: 20) {
                TodayWidgetView(dose: due).modifier(WidgetFrame(width: 158))
                TodayWidgetView(dose: taken).modifier(WidgetFrame(width: 158))
            }
            WeekWidgetView(dose: due).modifier(WidgetFrame(width: 338))
            WeekWidgetView(dose: taken).modifier(WidgetFrame(width: 338))
        }
    }

    private var taken: DoseSnapshot { DoseSnapshot(record: store.record, imprint: store.profile.imprint, todayKey: store.todayKey) }
    private var due: DoseSnapshot {
        var record = store.record
        record.takenDays.remove(store.todayKey)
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
