import CoreText
import SwiftUI

enum DozyPalette {
    static let ink = Color(red: 0.23, green: 0.06, blue: 0.09)
    static let secondary = Color(red: 0.23, green: 0.06, blue: 0.09).opacity(0.64)
    static let print = Color(red: 0.36, green: 0.17, blue: 0.20)
    static let avatar = Color(red: 0.38, green: 0.11, blue: 0.16)
    static let ring = Color(red: 0.76, green: 0.12, blue: 0.20)
    static let dock = Color(red: 1.0, green: 0.98, blue: 0.975)
    static let recess = Color(red: 0.90, green: 0.84, blue: 0.835)
    static let backdrop = LinearGradient(
        colors: [
            Color(red: 0.945, green: 0.935, blue: 0.935),
            Color(red: 0.815, green: 0.805, blue: 0.810)
        ],
        startPoint: .top,
        endPoint: .bottom
    )
}

enum DozyFont: String {
    case regular = "AtkinsonHyperlegibleNext-Regular"
    case semibold = "AtkinsonHyperlegibleNext-SemiBold"
    case bold = "AtkinsonHyperlegibleNext-Bold"

    private static let registration: Void = {
        let urls = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? []
        for url in urls {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }()

    func size(_ size: CGFloat, relativeTo style: Font.TextStyle = .body) -> Font {
        _ = Self.registration
        return .custom(rawValue, size: size, relativeTo: style)
    }

    func fixed(_ size: CGFloat) -> Font {
        _ = Self.registration
        return .custom(rawValue, fixedSize: size)
    }
}
