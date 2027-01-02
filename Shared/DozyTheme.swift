import CoreText
import SwiftUI
import UIKit

enum DozyPalette {
    static let shade = Color(red: 0.23, green: 0.06, blue: 0.09)
    static let mark = Color(red: 0.76, green: 0.12, blue: 0.20)
    static let ink = adaptive(0x3B0F17, dark: 0xF5ECEC)
    static let secondary = ink.opacity(0.66)
    static let print = Color(red: 0.36, green: 0.17, blue: 0.20)
    static let avatar = adaptive(0x611C29, dark: 0x97354A)
    static let ring = adaptive(0xC21F33, dark: 0xFF7D8D)
    static let dock = adaptive(0xFFFAF9, dark: 0x353233)
    static let recess = adaptive(0xE6D6D5, dark: 0x1B191A)
    static let chip = adaptive(0xF8F7F7, dark: 0x3A3738)
    static let backdrop = LinearGradient(
        colors: [adaptive(0xF1EFEF, dark: 0x262425), adaptive(0xD0CDCF, dark: 0x151314)],
        startPoint: .top,
        endPoint: .bottom
    )

    private static func adaptive(_ light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? uiColor(dark) : uiColor(light) })
    }

    private static func uiColor(_ hex: UInt32) -> UIColor {
        UIColor(
            red: CGFloat(hex >> 16 & 0xFF) / 255,
            green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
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
