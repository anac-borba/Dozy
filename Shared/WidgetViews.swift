import AppIntents
import SwiftUI
import WidgetKit

struct DoseSnapshot {
    let record: DoseRecord
    let imprint: String
    let todayKey: String

    var status: DoseStatus { record.status(on: todayKey, today: todayKey) }
    var isTaken: Bool { status == .taken }
    var weekday: Weekday { Weekday.allCases[Day.mondayIndex(of: todayKey)] }

    var slotIndex: Int {
        let distance = Day.distance(from: record.packStart, to: todayKey)
        return ((distance % PackLayout.slots) + PackLayout.slots) % PackLayout.slots
    }

    var headline: String {
        isTaken ? "That's \(weekday.rawValue) done." : "Time for \(weekday.rawValue)'s pill."
    }

    var detail: String {
        guard isTaken else { return "One, and you're done." }
        return record.takenTimes?[todayKey].map { "Taken at \(DozyDate.time($0))." } ?? "Next one tomorrow."
    }

    var week: [(day: Weekday, slot: Int, status: DoseStatus)] {
        let today = Day.mondayIndex(of: todayKey)
        return Weekday.allCases.map { day in
            let key = Day.shift(todayKey, by: day.index - today)
            let slot = (slotIndex - today + day.index + PackLayout.slots) % PackLayout.slots
            return (day, slot, record.status(on: key, today: todayKey))
        }
    }
}

struct TodayWidgetView: View {
    let dose: DoseSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(dose.weekday.rawValue)
                .font(DozyFont.semibold.fixed(14))
                .foregroundStyle(DozyPalette.secondary)
            WidgetSlot(slot: dose.slotIndex, status: dose.status, imprint: dose.imprint, scale: 1.3)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            if dose.isTaken {
                Text("Done.")
                    .font(DozyFont.bold.fixed(16))
                    .foregroundStyle(DozyPalette.ink)
                    .privacySensitive()
            } else {
                TakeButton(day: dose.todayKey).frame(maxWidth: .infinity)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityElement(children: dose.isTaken ? .ignore : .contain)
        .accessibilityLabel("\(dose.headline) \(dose.detail)")
    }
}

struct WeekWidgetView: View {
    let dose: DoseSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(dose.headline)
                        .font(DozyFont.bold.fixed(17))
                        .foregroundStyle(DozyPalette.ink)
                    Text(dose.detail)
                        .font(DozyFont.regular.fixed(14))
                        .foregroundStyle(DozyPalette.secondary)
                }
                .privacySensitive()
                Spacer(minLength: 8)
                if !dose.isTaken { TakeButton(day: dose.todayKey) }
            }
            Spacer(minLength: 8)
            HStack(spacing: 0) {
                ForEach(dose.week, id: \.day) { item in
                    VStack(spacing: 8) {
                        Text(item.day.abbreviation)
                            .font(DozyFont.semibold.fixed(12))
                            .foregroundStyle(DozyPalette.secondary)
                        WidgetSlot(slot: item.slot, status: item.status, imprint: "", scale: 0.44)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityElement(children: dose.isTaken ? .ignore : .contain)
        .accessibilityLabel("\(dose.headline) \(dose.detail)")
    }
}

/// Marks today's pill without opening the app. The undo is in the app.
private struct TakeButton: View {
    let day: String

    var body: some View {
        Button(intent: TakePillIntent(day: day)) {
            Text("Took it")
                .font(DozyFont.semibold.fixed(14))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .frame(height: 32)
                .background(DozyPalette.avatar, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

private struct WidgetSlot: View {
    let slot: Int
    let status: DoseStatus
    let imprint: String
    let scale: CGFloat

    var body: some View {
        PillSlotView(index: slot, status: status, imprint: imprint)
            .scaleEffect(scale)
            .frame(width: PackLayout.pocket.width * scale, height: PackLayout.pocket.height * scale)
            .privacySensitive()
    }
}

struct LockScreenWidgetView: View {
    let dose: DoseSnapshot

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            Image(systemName: dose.isTaken ? "checkmark" : "pill")
                .font(.title2.weight(.semibold))
                .privacySensitive()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(dose.isTaken ? "Done for today" : "Time for today's")
    }
}
