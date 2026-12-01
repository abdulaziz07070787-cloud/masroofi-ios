import SwiftUI
import UIKit
import CoreText

/// الاتجاه «ج. فاخر»: كحلي عميق وذهبي.
enum Theme {
    static let bg      = dyn(0xF8FAFC, 0x0A1226)
    static let card    = dyn(0xFFFFFF, 0x121C38)
    static let ink     = dyn(0x0B1530, 0xF1F5F9)
    static let muted   = dyn(0x55627A, 0x9AA6BC)
    static let line    = dyn(0xE2E8F0, 0x22305A)
    static let navy    = dyn(0x0F1B3D, 0x16244F)   // البطاقة الرئيسية والأزرار
    static let onNavy  = dyn(0xF5E6C4, 0xF5E6C4)   // ذهبي فاتح على الكحلي
    static let gold    = dyn(0xA16207, 0xE2B65C)   // الباقي والتوفير
    static let goldSoft = dyn(0xF6EFDF, 0x2A2614)
    static let red     = dyn(0xB4232A, 0xF2777C)   // الصرف
    static let redSoft = dyn(0xFBE9EA, 0x3A1A1F)
    static let green   = dyn(0x0F7A55, 0x4FD1A1)   // الدخل

    static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }

    // الخطوط: Noto Kufi Arabic للعناوين والأرقام الكبيرة، Noto Sans Arabic للنص.
    // إذا الخطوط مو موجودة في الحزمة، النظام يرجع للخط الافتراضي (SF Arabic) بدون مشاكل.
    static func head(_ size: CGFloat, _ weight: Font.Weight = .bold, _ style: Font.TextStyle = .title) -> Font {
        .custom("Noto Kufi Arabic", size: size, relativeTo: style).weight(weight)
    }
    static func body(_ size: CGFloat = 15, _ weight: Font.Weight = .regular, _ style: Font.TextStyle = .body) -> Font {
        .custom("Noto Sans Arabic", size: size, relativeTo: style).weight(weight)
    }

    static func registerFonts() {
        for ext in ["ttf", "otf"] {
            for url in Bundle.main.urls(forResourcesWithExtension: ext, subdirectory: nil) ?? [] {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
            for url in Bundle.main.urls(forResourcesWithExtension: ext, subdirectory: "Fonts") ?? [] {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

/// حلقة «تقدر تصرف اليوم».
struct RingView: View {
    var progress: Double
    var lineWidth: CGFloat = 8
    var color: Color = Theme.gold
    var track: Color = Theme.line

    var body: some View {
        ZStack {
            Circle().stroke(track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, min(1, progress)))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .accessibilityHidden(true)
    }
}
