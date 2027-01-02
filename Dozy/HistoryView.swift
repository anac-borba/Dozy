import SwiftUI

struct HistoryView: View {
    let store: DoseStore

    @State private var monthOffset = 0
    @State private var selectedKey: String?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        ScreenLayout(message: message) {
            Card {
                monthPicker
                calendar
                Divider()
                HStack {
                    Text(selectionText)
                        .font(DozyFont.semibold.size(15))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("day-detail")
                    if let key = selectedKey, store.status(on: key) == .missed || store.isLate(key) {
                        Button(store.isLate(key) ? "Undo" : "I took it") { store.fix(key) }
                            .font(DozyFont.semibold.size(14))
                            .padding(.horizontal, 16)
                            .frame(minHeight: 44)
                            .background(DozyPalette.ink.opacity(0.08), in: Capsule())
                            .accessibilityIdentifier("fix-day")
                    }
                }
                .frame(minHeight: 44)
            }
            HStack(spacing: 12) {
                stat("Current", value: store.streak)
                stat("Longest", value: store.longestStreak)
                stat("All time", value: store.record.takenDays.count)
            }
        }
    }

    private var monthKeys: [String] {
        Day.monthKeys(containing: store.todayKey, offset: monthOffset)
    }

    private var message: DoseMessage {
        let statuses = monthKeys.map { store.status(on: $0) }
        let taken = statuses.filter { $0 == .taken }.count
        let missed = statuses.filter { $0 == .missed }.count
        return DoseMessage(
            headline: "\(taken) taken \(monthOffset == 0 ? "this month" : "that month").",
            detail: missed == 0 ? "None missed." : "\(missed) missed. It happens."
        )
    }

    private var monthPicker: some View {
        HStack {
            Text(DozyDate.month(Day.date(from: monthKeys[0])))
                .font(DozyFont.bold.size(18))
            Spacer()
            monthButton("chevron.left", label: "Previous month", isEnabled: canGoBack) { monthOffset -= 1 }
            monthButton("chevron.right", label: "Next month", isEnabled: monthOffset < 0) { monthOffset += 1 }
        }
    }

    private var canGoBack: Bool {
        monthKeys[0] > store.record.trackingStart
    }

    private func monthButton(
        _ symbol: String,
        label: String,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            selectedKey = nil
            action()
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 44, height: 40)
        }
        .accessibilityLabel(label)
        .opacity(isEnabled ? 1 : 0.25)
        .disabled(!isEnabled)
    }

    private var calendar: some View {
        LazyVGrid(columns: columns, spacing: 6) {
            ForEach(Weekday.allCases) { day in
                Text(day.abbreviation)
                    .font(DozyFont.semibold.size(12))
                    .foregroundStyle(DozyPalette.secondary)
                    .accessibilityHidden(true)
            }
            ForEach(0..<Day.mondayIndex(of: monthKeys[0]), id: \.self) { _ in
                Color.clear.frame(height: 38)
            }
            ForEach(monthKeys, id: \.self) { key in
                dayCell(key)
            }
        }
    }

    private func dayCell(_ key: String) -> some View {
        let status = store.status(on: key)
        let isFaint = status == .upcoming || status == .untracked
        return Button {
            selectedKey = key
        } label: {
            Text(String(Int(key.suffix(2)) ?? 0))
                .font(DozyFont.semibold.size(15))
                .foregroundStyle(status == .taken ? .white : DozyPalette.ink.opacity(isFaint ? 0.4 : 1))
                .frame(width: 38, height: 38)
                .background { DayMark(status: status) }
                .overlay {
                    Circle()
                        .stroke(DozyPalette.ink, lineWidth: 2)
                        .padding(-3)
                        .opacity(selectedKey == key ? 1 : 0)
                }
        }
        .accessibilityLabel(DozyDate.day(Day.date(from: key)))
        .accessibilityValue(status.rawValue)
        .accessibilityIdentifier("day-\(key)")
    }

    private var selectionText: String {
        guard let key = selectedKey else { return "Tap a day to see its time." }
        let day = DozyDate.day(Day.date(from: key))
        if let time = store.record.takenTimes?[key] {
            return "\(day): taken at \(DozyDate.time(time))"
        }
        if store.isLate(key) { return "\(day): taken, no time" }
        return "\(day): \(store.status(on: key).rawValue.lowercased())"
    }

    private func stat(_ title: String, value: Int) -> some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(DozyFont.bold.size(26, relativeTo: .title2))
            Text(title)
                .font(DozyFont.semibold.size(13))
                .foregroundStyle(DozyPalette.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 78)
        .background(
            DozyPalette.dock.opacity(0.72),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}

struct DayMark: View {
    let status: DoseStatus

    var body: some View {
        switch status {
        case .taken:
            Circle().fill(DozyPalette.avatar)
        case .missed:
            Circle().strokeBorder(DozyPalette.ink.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
        case .today:
            Circle().strokeBorder(DozyPalette.ring, lineWidth: 1.8)
        case .upcoming, .untracked:
            Color.clear
        }
    }
}
