import SwiftUI

/// LASKO brand colours from `brand/LASKO_Branding_Kit/07_Colors`.
/// Primary orange `#FF6505` ships as the `LaskoOrange` asset (Swift: `Color.laskoOrange`).
/// Do **not** use `#3D89F0` — that blue was a mislabeled swatch on an earlier colour sheet
/// (see COLORS_AND_ACCESSIBILITY.md). App UI stays light-only.
extension Color {
    /// Alias kept for kit drop-in call sites; same as asset `LaskoOrange` / `#FF6505`.
    static var laskoBrandOrange: Color { .laskoOrange }

    static let laskoBlack = Color.black // #000000
    static let laskoWhite = Color.white // #FFFFFF
    static let laskoSurfaceDark = Color(red: 18 / 255, green: 18 / 255, blue: 18 / 255) // #121212
    static let laskoCardDark = Color(red: 30 / 255, green: 30 / 255, blue: 30 / 255) // #1E1E1E
    /// Accessible orange for text links on white (WCAG AA) — `#B84700`.
    static let laskoOrangeTextAA = Color(red: 184 / 255, green: 71 / 255, blue: 0 / 255)
    /// Muted captions on white (WCAG AAA) — `#525252`.
    static let laskoMuted = Color(red: 82 / 255, green: 82 / 255, blue: 82 / 255)
}
