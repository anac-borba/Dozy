import Combine
import SwiftUI

struct RootView: View {
    @State private var store: DoseStore

    init(store: DoseStore) {
        _store = State(initialValue: store)
    }

    var body: some View {
        TabView {
            TodayView(store: store)
                .tabItem { Label("Today", systemImage: "pills.fill") }
            PlaceholderView(title: "History", symbol: "calendar")
                .tabItem { Label("History", systemImage: "calendar") }
            PlaceholderView(title: "Refills", symbol: "shippingbox")
                .tabItem { Label("Refills", systemImage: "shippingbox") }
            PlaceholderView(title: "You", symbol: "person")
                .tabItem { Label("You", systemImage: "person") }
        }
        .tint(DozyPalette.red)
        .preferredColorScheme(.light)
    }
}

struct TodayView: View {
    let store: DoseStore

    @Environment(\.scenePhase) private var scenePhase
    @State private var holdProgress: CGFloat = 0
    @State private var isConfirmingUndo = false

    private let dayChanged = NotificationCenter.default
        .publisher(for: .NSCalendarDayChanged)
        .receive(on: RunLoop.main)

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                header
                message
                BlisterPackView(store: store, holdProgress: $holdProgress)
                VStack(spacing: 4) {
                    HoldToPopButton(
                        isTaken: store.isTodayTaken,
                        progress: $holdProgress,
                        onPop: { store.takeToday() }
                    )
                    undoButton
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .scrollIndicators(.hidden)
        .background(DozyPalette.background.ignoresSafeArea())
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.refreshToday() }
        }
        .onReceive(dayChanged) { _ in store.refreshToday() }
        .confirmationDialog(
            "Undo today's dose?",
            isPresented: $isConfirmingUndo,
            titleVisibility: .visible
        ) {
            Button("I haven't taken it. Undo", role: .destructive) {
                withAnimation(.spring) { store.undoToday() }
            }
            Button("Keep as taken", role: .cancel) {}
        } message: {
            Text("Only undo if you haven't swallowed today's pill.")
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Label(dateText, systemImage: "calendar")
                .font(.system(.callout, design: .rounded, weight: .semibold))
                .foregroundStyle(DozyPalette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            StreakBadge(days: store.streak)
        }
    }

    private var message: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(store.headline)
                .font(.system(.title2, design: .rounded, weight: .bold))
            Text(store.detail)
                .font(.system(.title3, design: .rounded))
                .opacity(0.75)
        }
        .foregroundStyle(DozyPalette.ink)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var undoButton: some View {
        Button("Popped by mistake? Undo") { isConfirmingUndo = true }
            .font(.system(.footnote, design: .rounded, weight: .semibold))
            .foregroundStyle(DozyPalette.ink.opacity(0.75))
            .frame(minHeight: 44)
            .opacity(store.isTodayTaken ? 1 : 0)
            .disabled(!store.isTodayTaken)
            .accessibilityHidden(!store.isTodayTaken)
    }

    private var dateText: String {
        let style = Date.FormatStyle.dateTime
            .weekday(.wide)
            .month(.abbreviated)
            .day()
            .locale(Locale(identifier: "en_US"))
        return store.today.formatted(style)
    }
}

struct StreakBadge: View {
    let days: Int

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "flame.fill")
                .foregroundStyle(DozyPalette.red)
            Text(title)
                .foregroundStyle(DozyPalette.ink)
                .contentTransition(.numericText())
        }
        .font(.system(.footnote, design: .rounded, weight: .bold))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(DozyPalette.card, in: Capsule())
        .shadow(color: DozyPalette.ink.opacity(0.08), radius: 6, y: 3)
        .accessibilityElement(children: .combine)
    }

    private var title: String {
        switch days {
        case 0: "Start today"
        case 1: "1 day in a row"
        default: "\(days) days in a row"
        }
    }
}

struct HoldToPopButton: View {
    let isTaken: Bool
    @Binding var progress: CGFloat
    let onPop: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            HoldIndicator(progress: progress, isTaken: isTaken)
            Text(isTaken ? "Taken. See you tomorrow" : "Press and hold to pop it out")
                .font(.system(.body, design: .rounded, weight: .semibold))
                .foregroundStyle(DozyPalette.ink)
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: 56)
        .background(.white, in: Capsule())
        .overlay(Capsule().strokeBorder(DozyPalette.ink.opacity(0.14), lineWidth: 1))
        .shadow(color: DozyPalette.ink.opacity(0.10), radius: 10, y: 5)
        .scaleEffect(1 - progress * 0.03)
        .accessibilityElement(children: .combine)
        .modifier(HoldToPop(progress: $progress, isEnabled: !isTaken, onPop: onPop))
    }
}

struct HoldIndicator: View {
    let progress: CGFloat
    let isTaken: Bool

    var body: some View {
        ZStack {
            Circle()
                .stroke(DozyPalette.ink.opacity(0.18), lineWidth: 2.5)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(DozyPalette.red, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .opacity(progress == 0 ? 0 : 1)
            Circle()
                .fill(DozyPalette.red)
                .padding(5)
                .scaleEffect(isTaken ? 1.7 : max(progress, 0.01))
            Image(systemName: "checkmark")
                .font(.system(size: 11, weight: .heavy))
                .foregroundStyle(.white)
                .opacity(isTaken ? 1 : 0)
        }
        .frame(width: 24, height: 24)
        .accessibilityHidden(true)
    }
}

struct PlaceholderView: View {
    let title: String
    let symbol: String

    var body: some View {
        ContentUnavailableView(title, systemImage: symbol, description: Text("Coming soon"))
            .background(DozyPalette.background.ignoresSafeArea())
    }
}

#Preview("Example history") {
    RootView(store: .sample())
}
