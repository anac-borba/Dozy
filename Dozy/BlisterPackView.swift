import SwiftUI
import UIKit

enum DozyPalette {
    static let background = Color(red: 0.965, green: 0.945, blue: 0.910)
    static let card = Color(red: 0.995, green: 0.988, blue: 0.973)
    static let ink = Color(red: 0.23, green: 0.21, blue: 0.20)
    static let missed = Color(red: 0.70, green: 0.36, blue: 0.16)

    static let foilLight = Color(red: 0.95, green: 0.95, blue: 0.94)
    static let foilMid = Color(red: 0.80, green: 0.80, blue: 0.81)
    static let foilDark = Color(red: 0.63, green: 0.63, blue: 0.65)
    static let holeDark = Color(red: 0.10, green: 0.09, blue: 0.09)
    static let holeLight = Color(red: 0.27, green: 0.25, blue: 0.24)

    static let red = Color(red: 0.82, green: 0.13, blue: 0.13)
}

struct PillStyle {
    let light: Color
    let base: Color
    let dark: Color
    let gloss: Double

    static let white = PillStyle(
        light: .white,
        base: Color(red: 0.96, green: 0.95, blue: 0.93),
        dark: Color(red: 0.74, green: 0.72, blue: 0.70),
        gloss: 0.95
    )
}

struct BlisterPackView: View {
    let store: DoseStore
    var pillStyle: PillStyle = .white
    @Binding var holdProgress: CGFloat

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 8) {
                ForEach(Weekday.allCases) { day in
                    row(for: day)
                }
            }
            PerforationLine()
            PackLabel(medication: store.medication)
        }
        .padding(.top, 22)
        .padding(.bottom, 18)
        .padding(.horizontal, 22)
        .frame(width: 304)
        .background(FoilSheet())
    }

    private func row(for day: Weekday) -> some View {
        HStack(spacing: 0) {
            slot(day: day, week: 0)
            Text(day.abbreviation)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(DozyPalette.ink.opacity(0.9))
                .shadow(color: .white.opacity(0.9), radius: 0, y: 1)
                .frame(width: 72)
                .accessibilityHidden(true)
            slot(day: day, week: 1)
        }
    }

    private func slot(day: Weekday, week: Int) -> some View {
        let index = week * 7 + day.index
        let status = store.status(of: index)
        return PillSlotView(
            status: status,
            seed: index + 1,
            pillStyle: pillStyle,
            progress: status == .today ? holdProgress : 0
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(day.rawValue), week \(week + 1)")
        .accessibilityValue(status.rawValue)
        .modifier(
            HoldToPop(
                progress: $holdProgress,
                isEnabled: status == .today,
                onPop: { store.takeToday() }
            )
        )
    }
}

struct HoldToPop: ViewModifier {
    @Binding var progress: CGFloat
    let isEnabled: Bool
    var duration: Double = 0.9
    let onPop: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
            .allowsHitTesting(isEnabled)
            .accessibilityAddTraits(isEnabled ? .isButton : [])
            .accessibilityAction { pop() }
    }

    private func updatePress(_ isPressing: Bool) {
        if isPressing && isEnabled {
            impact.prepare()
            withAnimation(.linear(duration: duration)) { progress = 1 }
        } else {
            withAnimation(.easeOut(duration: 0.25)) { progress = 0 }
        }
    }

    private func pop() {
        guard isEnabled else { return }
        impact.impactOccurred(intensity: 1)
        let animation: Animation = reduceMotion
            ? .easeOut(duration: 0.2)
            : .spring(response: 0.42, dampingFraction: 0.68)
        withAnimation(animation) {
            progress = 0
            onPop()
        }
    }
}

struct PillSlotView: View {
    let status: DoseStatus
    let seed: Int
    let pillStyle: PillStyle
    let progress: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let pocketSize = CGSize(width: 94, height: 44)
    private let pillSize = CGSize(width: 78, height: 30)

    private var isTaken: Bool { status == .taken }
    private var isMissed: Bool { status == .missed }

    var body: some View {
        ZStack {
            FoilPocket(seed: seed, openness: isTaken ? 1 : 0)

            TabletView(style: pillStyle)
                .frame(width: pillSize.width, height: pillSize.height)
                .saturation(isMissed ? 0.2 : 1)
                .scaleEffect(pillScale)
                .rotationEffect(.degrees(pillRotation))
                .offset(y: isTaken && !reduceMotion ? -42 : 0)
                .opacity(pillOpacity)

            PocketGloss()
                .opacity(isTaken ? 0.35 : 1)

            if isMissed {
                missedMark
            }

            todayRing
        }
        .frame(width: pocketSize.width, height: pocketSize.height)
    }

    private var missedMark: some View {
        ZStack {
            Capsule()
                .strokeBorder(
                    DozyPalette.missed,
                    style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])
                )
            Text("missed")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(DozyPalette.missed, in: Capsule())
        }
    }

    private var todayRing: some View {
        ZStack {
            Capsule()
                .stroke(DozyPalette.red.opacity(0.3), lineWidth: 2)
            Capsule()
                .trim(from: 0, to: progress)
                .stroke(DozyPalette.red, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                .opacity(progress == 0 ? 0 : 1)
        }
        .padding(-3)
        .opacity(status == .today ? 1 : 0)
    }

    private var pillOpacity: Double {
        if isTaken { return 0 }
        return isMissed || status == .untracked ? 0.45 : 1
    }

    private var pillScale: CGFloat {
        if isTaken { return reduceMotion ? 1 : 1.3 }
        return 1 - progress * 0.1
    }

    private var pillRotation: Double {
        guard isTaken, !reduceMotion else { return 0 }
        return seed.isMultiple(of: 2) ? 20 : -20
    }
}

struct TabletView: View {
    let style: PillStyle

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height

            ZStack {
                Capsule()
                    .fill(bodyGradient)

                Rectangle()
                    .fill(style.dark.opacity(0.6))
                    .frame(width: 1.2)

                Rectangle()
                    .fill(style.light.opacity(0.7))
                    .frame(width: 1)
                    .offset(x: 1.2)

                Capsule()
                    .fill(.white.opacity(style.gloss))
                    .frame(width: width * 0.66, height: height * 0.14)
                    .blur(radius: 1.4)
                    .offset(y: -height * 0.24)
            }
            .frame(width: width, height: height)
            .clipShape(Capsule())
        }
        .shadow(color: .black.opacity(0.35), radius: 3, x: 1, y: 3)
    }

    private var bodyGradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: style.base, location: 0),
                .init(color: style.light, location: 0.28),
                .init(color: style.base, location: 0.6),
                .init(color: style.dark, location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

struct PackLabel: View {
    let medication: Medication

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(medication.name) \(medication.strength)")
                    .font(.system(size: 17, weight: .heavy))
                Text(medication.instructions)
                    .font(.system(size: 11, weight: .medium))
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 1) {
                Text("LOT \(medication.lot)")
                Text("EXP \(medication.expiry)")
            }
            .font(.system(size: 9, weight: .medium, design: .monospaced))
            .opacity(0.75)
        }
        .foregroundStyle(DozyPalette.ink)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .shadow(color: .white.opacity(0.7), radius: 0, y: 1)
        .accessibilityElement(children: .combine)
    }
}

struct FoilPocket: View {
    let seed: Int
    let openness: CGFloat

    var body: some View {
        ZStack {
            Capsule()
                .fill(
                    foilGradient
                        .shadow(.inner(color: .black.opacity(0.45), radius: 5, x: 1, y: 3))
                )

            TornFoilView(seed: seed)
                .scaleEffect(max(openness, 0.01))
                .opacity(openness)
        }
        .clipShape(Capsule())
    }

    private var foilGradient: LinearGradient {
        LinearGradient(
            colors: [
                DozyPalette.foilDark,
                DozyPalette.foilMid,
                DozyPalette.foilLight,
                DozyPalette.foilDark
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

struct TornFoilView: View {
    let seed: Int

    var body: some View {
        Canvas { context, size in
            let tear = TearGeometry(seed: seed, size: size)
            drawRim(tear, in: context, size: size)
            drawHole(tear, in: context, size: size)
        }
    }

    private func drawRim(_ tear: TearGeometry, in context: GraphicsContext, size: CGSize) {
        var raised = context
        raised.addFilter(.shadow(color: .black.opacity(0.4), radius: 2, x: 0, y: 1.5))
        raised.fill(
            tear.outline(radius: tear.rimRadius),
            with: .linearGradient(
                Gradient(colors: [
                    DozyPalette.foilMid,
                    DozyPalette.foilLight,
                    DozyPalette.foilMid,
                    .white
                ]),
                startPoint: .zero,
                endPoint: CGPoint(x: size.width * 0.6, y: size.height)
            )
        )
        for index in 0..<16 {
            let color: Color = index.isMultiple(of: 2) ? .white.opacity(0.85) : .black.opacity(0.2)
            context.stroke(tear.crease(index), with: .color(color), lineWidth: 0.9)
        }
    }

    private func drawHole(_ tear: TearGeometry, in context: GraphicsContext, size: CGSize) {
        let hole = tear.outline(radius: tear.holeRadius)
        context.fill(
            hole,
            with: .linearGradient(
                Gradient(colors: [DozyPalette.holeDark, DozyPalette.holeLight]),
                startPoint: .zero,
                endPoint: CGPoint(x: 0, y: size.height)
            )
        )

        var inside = context
        inside.clip(to: hole)
        for index in 0..<12 {
            let color: Color = index.isMultiple(of: 2) ? .white.opacity(0.07) : .black.opacity(0.22)
            inside.fill(tear.facet(index), with: .color(color))
        }
        for width in [9.0, 6.0, 3.0] {
            inside.stroke(hole, with: .color(.black.opacity(0.24)), lineWidth: width)
        }

        context.stroke(
            hole,
            with: .linearGradient(
                Gradient(colors: [DozyPalette.foilDark, .white]),
                startPoint: .zero,
                endPoint: CGPoint(x: 0, y: size.height)
            ),
            lineWidth: 0.9
        )
    }
}

struct TearGeometry {
    let seed: Int
    let size: CGSize

    func rimRadius(_ angle: Double) -> Double {
        var radius = 0.84
        radius += wave(angle, frequency: 2, phase: 1, amount: 0.050)
        radius += wave(angle, frequency: 3, phase: 2, amount: 0.040)
        radius += wave(angle, frequency: 5, phase: 3, amount: 0.028)
        radius += wave(angle, frequency: 9, phase: 4, amount: 0.016)
        return radius
    }

    func holeRadius(_ angle: Double) -> Double {
        var radius = rimRadius(angle) - 0.17
        radius -= wave(angle, frequency: 3, phase: 5, amount: 0.055)
        radius -= wave(angle, frequency: 7, phase: 6, amount: 0.030)
        radius -= wave(angle, frequency: 13, phase: 7, amount: 0.014)
        return radius
    }

    func outline(radius: (Double) -> Double) -> Path {
        let count = 72
        let points = (0..<count).map { index -> CGPoint in
            let angle = Double(index) / Double(count) * 2 * Double.pi
            return point(angle: angle, radius: radius(angle))
        }
        var path = Path()
        path.move(to: midpoint(points[count - 1], points[0]))
        for index in 0..<count {
            path.addQuadCurve(
                to: midpoint(points[index], points[(index + 1) % count]),
                control: points[index]
            )
        }
        path.closeSubpath()
        return path
    }

    func crease(_ index: Int) -> Path {
        let start = (Double(index) + noise(20 + index) * 0.8) / 16 * 2 * Double.pi
        let end = start + (noise(40 + index) - 0.5) * 0.35
        var path = Path()
        path.move(to: point(angle: start, radius: holeRadius(start)))
        path.addLine(to: point(angle: end, radius: rimRadius(end) * (0.9 + noise(60 + index) * 0.14)))
        return path
    }

    func facet(_ index: Int) -> Path {
        let angle = noise(80 + index) * 2 * Double.pi
        let radius = noise(100 + index) * 0.6
        var path = Path()
        path.move(to: point(angle: angle, radius: radius))
        path.addLine(to: point(angle: angle + 0.5 + noise(120 + index), radius: radius + 0.25))
        path.addLine(to: point(angle: angle - 0.3, radius: radius + 0.15 + noise(140 + index) * 0.3))
        path.closeSubpath()
        return path
    }

    private func wave(_ angle: Double, frequency: Double, phase index: Int, amount: Double) -> Double {
        let input: Double = frequency * angle + phase(index)
        return amount * sin(input)
    }

    private func point(angle: Double, radius: Double) -> CGPoint {
        let horizontal: Double = 1 + rounded(cos(angle)) * radius
        let vertical: Double = 1 + rounded(sin(angle)) * radius
        return CGPoint(
            x: size.width / 2 * CGFloat(horizontal),
            y: size.height / 2 * CGFloat(vertical)
        )
    }

    private func rounded(_ value: Double) -> Double {
        copysign(pow(abs(value), 0.72), value)
    }

    private func midpoint(_ first: CGPoint, _ second: CGPoint) -> CGPoint {
        CGPoint(x: (first.x + second.x) / 2, y: (first.y + second.y) / 2)
    }

    private func phase(_ index: Int) -> Double {
        noise(index) * 2 * Double.pi
    }

    private func noise(_ index: Int) -> Double {
        let value = sin(Double(seed * 31 + index) * 12.9898) * 43758.5453
        return value - value.rounded(.down)
    }
}

struct PocketGloss: View {
    var body: some View {
        ZStack {
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [.white.opacity(0.32), .clear, .white.opacity(0.14)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Capsule()
                .strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.95), .white.opacity(0.2), .black.opacity(0.22)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.5
                )
        }
        .shadow(color: .black.opacity(0.18), radius: 3, y: 2)
        .allowsHitTesting(false)
    }
}

struct FoilSheet: View {
    private let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)

    var body: some View {
        shape
            .fill(sheetGradient)
            .overlay(embossing.clipShape(shape))
            .overlay(shape.strokeBorder(borderGradient, lineWidth: 1.5))
            .shadow(color: DozyPalette.ink.opacity(0.10), radius: 2, y: 1)
            .shadow(color: DozyPalette.ink.opacity(0.18), radius: 18, y: 12)
    }

    private var embossing: some View {
        Canvas { context, size in
            var path = Path()
            for x in stride(from: -size.height, to: size.width, by: 7) {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x + size.height, y: size.height))
                path.move(to: CGPoint(x: x + size.height, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
            }
            context.stroke(path, with: .color(.white.opacity(0.3)), lineWidth: 0.6)
        }
    }

    private var sheetGradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: DozyPalette.foilMid, location: 0),
                .init(color: DozyPalette.foilLight, location: 0.22),
                .init(color: DozyPalette.foilMid, location: 0.45),
                .init(color: DozyPalette.foilLight, location: 0.7),
                .init(color: DozyPalette.foilMid, location: 1)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var borderGradient: LinearGradient {
        LinearGradient(
            colors: [.white, DozyPalette.foilDark.opacity(0.6)],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

struct PerforationLine: View {
    var body: some View {
        Canvas { context, size in
            var path = Path()
            path.move(to: CGPoint(x: 0, y: size.height / 2))
            path.addLine(to: CGPoint(x: size.width, y: size.height / 2))
            context.stroke(
                path,
                with: .color(DozyPalette.ink.opacity(0.28)),
                style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [5, 5])
            )
        }
        .frame(height: 2)
        .accessibilityHidden(true)
    }
}

private struct BlisterPackPreview: View {
    @State private var store = DoseStore.sample()
    @State private var progress: CGFloat = 0

    var body: some View {
        ZStack {
            DozyPalette.background.ignoresSafeArea()
            BlisterPackView(store: store, holdProgress: $progress)
        }
    }
}

#Preview {
    BlisterPackPreview()
}
