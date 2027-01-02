import SwiftUI

enum PackLayout {
    static let slots = 14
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

struct PillSlotView: View {
    let index: Int
    let status: DoseStatus
    let imprint: String
    var progress: CGFloat = 0
    var pillSpace: Namespace.ID?

    var body: some View {
        ZStack {
            Image("Torn\(index)")
                .resizable()
                .frame(width: PackLayout.tear.width, height: PackLayout.tear.height)
                .opacity(status == .taken ? 1 : 0)

            if status != .taken {
                pill
                    .frame(width: PackLayout.pill.width, height: PackLayout.pill.height)
                    .scaleEffect(1 - progress * 0.1)
                    .opacity(pillOpacity)
                    .transition(.scale(scale: 1))
            }

            todayRing
        }
        .frame(width: PackLayout.pocket.width, height: PackLayout.pocket.height)
    }

    @ViewBuilder
    private var pill: some View {
        if let pillSpace {
            PillView(imprint: imprint).matchedGeometryEffect(id: index, in: pillSpace)
        } else {
            PillView(imprint: imprint)
        }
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
                .stroke(DozyPalette.mark.opacity(0.75), lineWidth: 1.3)
            Capsule()
                .trim(from: 0, to: progress)
                .stroke(DozyPalette.mark, style: StrokeStyle(lineWidth: 3, lineCap: .round))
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
                    .foregroundStyle(DozyPalette.shade.opacity(0.26))
                    .shadow(color: .white, radius: 0.3, x: 0.6, y: 0.9)
                    .offset(x: -14)
            }
            .shadow(color: DozyPalette.shade.opacity(0.35), radius: 2.5, x: 1, y: 3)
            .accessibilityHidden(true)
    }
}
