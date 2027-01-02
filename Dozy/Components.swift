import SwiftUI

struct ScreenLayout<Content: View>: View {
    let message: DoseMessage
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                MessageView(message: message)
                    .accessibilityAddTraits(.isHeader)
                content
            }
            .padding(.horizontal, 22)
            .padding(.top, 14)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .background(DozyPalette.backdrop.ignoresSafeArea())
        .foregroundStyle(DozyPalette.ink)
        .font(DozyFont.semibold.size(16))
    }
}

struct Card<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) { content }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                DozyPalette.dock.opacity(0.72),
                in: RoundedRectangle(cornerRadius: 24, style: .continuous)
            )
            .shadow(color: DozyPalette.shade.opacity(0.06), radius: 10, y: 5)
    }
}

struct ValueRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .font(DozyFont.regular.size(16))
                .foregroundStyle(DozyPalette.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(DozyFont.semibold.size(16))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(DozyPalette.avatar, in: Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}
