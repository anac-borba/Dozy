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
                .tabItem { tabLabel("Today", symbol: "capsule.lefthalf.filled") }
            HistoryView(store: store)
                .tabItem { tabLabel("History", symbol: "calendar") }
            RefillsView(store: store)
                .tabItem { tabLabel("Refills", symbol: "shippingbox") }
            YouView(store: store)
                .tabItem { tabLabel("You", symbol: "person") }
        }
        .tint(DozyPalette.ink)
        .preferredColorScheme(store.profile.appearance.colorScheme)
    }

    private func tabLabel(_ title: String, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .environment(\.symbolVariants, .none)
    }
}

struct TodayView: View {
    let store: DoseStore

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var pillSpace
    @State private var holdProgress: CGFloat = 0
    @State private var selectedIndex: Int?
    @State private var isConfirmingUndo = false

    private let dayChanged = NotificationCenter.default
        .publisher(for: .NSCalendarDayChanged)
        .receive(on: RunLoop.main)

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                VStack(spacing: 14) {
                    header
                    MessageView(message: store.message(selecting: selectedIndex))
                }
                BlisterPackView(
                    store: store,
                    pillSpace: pillSpace,
                    holdProgress: $holdProgress,
                    onSelect: { index in selectedIndex = index },
                    onPop: takeToday
                )
                DockView(
                    store: store,
                    pillSpace: pillSpace,
                    holdProgress: $holdProgress,
                    onPop: takeToday,
                    onUndo: { isConfirmingUndo = true }
                )
                .padding(.top, 8)
                .zIndex(1)
            }
            .padding(.horizontal, 22)
            .padding(.top, 6)
            .padding(.bottom, 12)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .background(DozyPalette.backdrop.ignoresSafeArea())
        .task(id: selectedIndex) {
            guard selectedIndex != nil else { return }
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { selectedIndex = nil }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.reload() }
        }
        .onReceive(dayChanged) { _ in store.refreshToday() }
        .confirmationDialog(
            "Undo today's dose?",
            isPresented: $isConfirmingUndo,
            titleVisibility: .visible
        ) {
            Button("I haven't taken it. Undo", role: .destructive) {
                withAnimation(popAnimation) { store.undoToday() }
            }
            Button("Keep as taken", role: .cancel) {}
        } message: {
            Text("Only undo if you haven't swallowed today's pill.")
        }
    }

    private var popAnimation: Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.55, dampingFraction: 0.78)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text(store.profile.avatar)
                .font(DozyFont.bold.fixed(15))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(DozyPalette.avatar.gradient, in: Circle())
                .accessibilityHidden(true)
            Text(DozyDate.day(store.today))
                .font(DozyFont.semibold.size(15))
                .foregroundStyle(DozyPalette.ink)
            Spacer(minLength: 0)
            Text(streakText)
                .font(DozyFont.semibold.size(14))
                .foregroundStyle(DozyPalette.ink)
                .contentTransition(.numericText())
                .padding(.horizontal, 13)
                .frame(minHeight: 32)
                .background(DozyPalette.chip, in: Capsule())
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    private var streakText: String {
        switch store.streak {
        case 0: "Start today"
        case 1: "1 day in a row"
        default: "\(store.streak) days in a row"
        }
    }

    private func takeToday() {
        selectedIndex = nil
        withAnimation(popAnimation) {
            holdProgress = 0
            store.takeToday()
        }
        Task {
            try? await Task.sleep(for: .seconds(0.36))
            SoundPlayer.shared.play(.land)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }
}

struct MessageView: View {
    let message: DoseMessage

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(message.headline)
                .font(DozyFont.bold.size(25, relativeTo: .title2))
                .foregroundStyle(DozyPalette.ink)
            Text(message.detail)
                .font(DozyFont.regular.size(24, relativeTo: .title2))
                .foregroundStyle(DozyPalette.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .id(message)
        .transition(.opacity)
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.easeInOut(duration: 0.3), value: message)
        .accessibilityElement(children: .combine)
    }
}

struct DockView: View {
    let store: DoseStore
    let pillSpace: Namespace.ID
    @Binding var holdProgress: CGFloat
    let onPop: () -> Void
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            pocket
            Text(title)
                .font(DozyFont.semibold.size(15.5))
                .foregroundStyle(DozyPalette.ink.opacity(store.isTodayTaken ? 1 : 0.8))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            if store.isTodayTaken {
                Button("Undo", action: onUndo)
                    .font(DozyFont.semibold.size(15.5))
                    .foregroundStyle(DozyPalette.ink)
                    .frame(minWidth: 60, minHeight: 44)
            }
        }
        .padding(.leading, 8)
        .padding(.trailing, 10)
        .frame(minHeight: 58)
        .background {
            Capsule()
                .fill(DozyPalette.dock)
                .shadow(color: DozyPalette.shade.opacity(0.12), radius: 10, y: 5)
        }
        .overlay {
            if !store.isTodayTaken {
                Color.clear
                    .modifier(HoldToPop(progress: $holdProgress, onPop: onPop))
                    .accessibilityElement()
                    .accessibilityLabel("Take today's pill")
                    .accessibilityHint("Press and hold")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { onPop() }
                    .accessibilityIdentifier("hold-to-pop")
            }
        }
    }

    private var pocket: some View {
        ZStack {
            Capsule()
                .fill(DozyPalette.recess.shadow(.inner(color: DozyPalette.shade.opacity(0.3), radius: 3, y: 2)))
            Capsule()
                .trim(from: 0, to: holdProgress)
                .stroke(DozyPalette.ring, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .opacity(holdProgress == 0 ? 0 : 1)
            if store.isTodayTaken {
                PillView(imprint: store.profile.imprint)
                    .matchedGeometryEffect(id: store.todayIndex, in: pillSpace)
                    .frame(width: PackLayout.pill.width, height: PackLayout.pill.height)
                    .transition(.scale(scale: 1))
            }
        }
        .frame(width: 82, height: 42)
        .accessibilityHidden(true)
    }

    private var title: String {
        guard store.isTodayTaken else { return "Press and hold to pop it out" }
        guard let time = store.takenTime else { return "Taken today" }
        return "Taken at \(DozyDate.time(time))"
    }
}

#Preview("Example history") {
    RootView(store: .sample())
}
