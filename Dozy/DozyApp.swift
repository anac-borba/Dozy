import SwiftUI

@main
struct DozyApp: App {
    private let usesSampleData = ProcessInfo.processInfo.arguments.contains("--sample")

    var body: some Scene {
        WindowGroup {
            RootView(store: usesSampleData ? .sample() : .saved())
        }
    }
}
