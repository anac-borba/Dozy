import SwiftUI
import UIKit

enum PackLayout {
    static let size = CGSize(width: 288, height: 456)
    static let columns: [CGFloat] = [53, 235]
    static let firstRow: CGFloat = 39
    static let rowPitch: CGFloat = 56
    static let pill = CGSize(width: 72, height: 33)
    static let pocket = CGSize(width: 86, height: 42)
    static let tear = CGSize(width: 106, height: 56)

    static func rowY(_ row: Int) -> CGFloat {
        firstRow + CGFloat(row) * rowPitch
    }
}

struct BlisterPackView: View {
    let store: DoseStore
    let pillSpace: Namespace.ID
    @Binding var holdProgress: CGFloat
    let onSelect: (Int) -> Void
    let onPop: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Image("PackFoil")
                .resizable()
                .accessibilityHidden(true)

            ForEach(Weekday.allCases) { day in
                Text(day.abbreviation)
                    .font(DozyFont.semibold.fixed(15))
                    .foregroundStyle(DozyPalette.print)
                    .position(x: 144, y: PackLayout.rowY(day.index))
                    .accessibilityHidden(true)
            }

            ForEach(0..<DoseStore.packSize, id: \.self) { index in
                slot(index)
                    .position(
                        x: PackLayout.columns[index / 7],
                        y: PackLayout.rowY(index % 7)
                    )
            }

            PackLabel(profile: store.profile)
                .frame(width: 252)
                .position(x: 144, y: 426)
        }
        .frame(width: PackLayout.size.width, height: PackLayout.size.height)
        .shadow(color: DozyPalette.ink.opacity(0.28), radius: 16, x: 3, y: 16)
        .rotation3DEffect(
            .degrees(reduceMotion ? 0 : Double(holdProgress) * 7),
            axis: (x: -0.4, y: 1, z: 0.1),
            perspective: 0.5
        )
    }

    private func slot(_ index: Int) -> some View {
        let status = store.status(of: index)
        let day = Weekday.allCases[index % 7].rawValue
        return PillSlotView(
            index: index,
            status: status,
            imprint: store.profile.imprint,
            progress: status == .today ? holdProgress : 0,
            pillSpace: pillSpace
        )
        .overlay { touchLayer(index, isToday: status == .today) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(day), week \(index / 7 + 1)")
        .accessibilityValue(status.rawValue)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { status == .today ? onPop() : onSelect(index) }
    }

    @ViewBuilder
    private func touchLayer(_ index: Int, isToday: Bool) -> some View {
        if isToday {
            Color.clear.modifier(HoldToPop(progress: $holdProgress, onPop: onPop))
        } else {
            Color.clear
                .contentShape(Capsule())
                .onTapGesture { onSelect(index) }
        }
    }
}

struct PillSlotView: View {
    let index: Int
    let status: DoseStatus
    let imprint: String
    let progress: CGFloat
    let pillSpace: Namespace.ID

    var body: some View {
        ZStack {
            Image("Torn\(index)")
                .resizable()
                .frame(width: PackLayout.tear.width, height: PackLayout.tear.height)
                .opacity(status == .taken ? 1 : 0)

            if status != .taken {
                PillView(imprint: imprint)
                    .matchedGeometryEffect(id: index, in: pillSpace)
                    .frame(width: PackLayout.pill.width, height: PackLayout.pill.height)
                    .scaleEffect(1 - progress * 0.1)
                    .opacity(pillOpacity)
                    .transition(.scale(scale: 1))
            }

            todayRing
        }
        .frame(width: PackLayout.pocket.width, height: PackLayout.pocket.height)
    }

    private var pillOpacity: Double {
        switch status {
        case .missed: 0.55
        case .untracked: 0.25
        default: 1
        }
    }

    private var todayRing: some View {
        ZStack {
            Capsule()
                .stroke(DozyPalette.ring.opacity(0.75), lineWidth: 1.3)
            Capsule()
                .trim(from: 0, to: progress)
                .stroke(DozyPalette.ring, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .opacity(progress == 0 ? 0 : 1)
        }
        .frame(width: PackLayout.pocket.width + 7, height: PackLayout.pocket.height + 7)
        .opacity(status == .today ? 1 : 0)
    }
}

struct PillView: View {
    let imprint: String

    var body: some View {
        Image("PillWhite")
            .resizable()
            .overlay {
                Text(imprint)
                    .font(DozyFont.semibold.fixed(14))
                    .foregroundStyle(DozyPalette.ink.opacity(0.26))
                    .shadow(color: .white, radius: 0.3, x: 0.6, y: 0.9)
                    .offset(x: -14)
            }
            .shadow(color: DozyPalette.ink.opacity(0.35), radius: 2.5, x: 1, y: 3)
            .accessibilityHidden(true)
    }
}

struct PackLabel: View {
    let profile: Profile

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(profile.medicationName) \(profile.strength)")
                    .font(DozyFont.bold.fixed(16.5))
                Text("14 comprimidos · 1 por dia")
                    .font(DozyFont.semibold.fixed(11))
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 4) {
                if !profile.lot.isEmpty { Text("LOT \(profile.lot)") }
                if !profile.expiry.isEmpty { Text("EXP \(profile.expiry)") }
            }
            .font(DozyFont.semibold.fixed(10))
        }
        .foregroundStyle(DozyPalette.print)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityElement(children: .combine)
    }
}

struct HoldToPop: ViewModifier {
    @Binding var progress: CGFloat
    var duration: Double = 0.9
    let onPop: () -> Void

    @State private var impact = UIImpactFeedbackGenerator(style: .rigid)

    func body(content: Content) -> some View {
        content
            .contentShape(Capsule())
            .onLongPressGesture(
                minimumDuration: duration,
                maximumDistance: 40,
                perform: pop,
                onPressingChanged: updatePress
            )
    }

    private func updatePress(_ isPressing: Bool) {
        if isPressing {
            impact.prepare()
            SoundPlayer.shared.play(.crinkle)
            withAnimation(.linear(duration: duration)) { progress = 1 }
        } else {
            SoundPlayer.shared.fadeOut(.crinkle)
            withAnimation(.easeOut(duration: 0.25)) { progress = 0 }
        }
    }

    private func pop() {
        impact.impactOccurred(intensity: 1)
        SoundPlayer.shared.fadeOut(.crinkle)
        SoundPlayer.shared.play(.pop)
        onPop()
    }
}
