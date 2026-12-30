import SwiftUI

/// Brand typefaces from the LASKO kit (Plus Jakarta Sans + Inter).
enum LaskoFont {
    // PostScript names from bundled TTFs
    static let jakartaSemiBold = "PlusJakartaSans-SemiBold"
    static let jakartaBold = "PlusJakartaSans-Bold"
    static let jakartaExtraBold = "PlusJakartaSans-ExtraBold"
    static let interRegular = "Inter-Regular"
    static let interMedium = "Inter-Medium"
    static let interSemiBold = "Inter-SemiBold"
    static let interBold = "Inter-Bold"

    static func wordmark(_ size: CGFloat) -> Font {
        .custom(jakartaExtraBold, size: size)
    }

    static func hero(_ size: CGFloat) -> Font {
        .custom(jakartaBold, size: size)
    }

    static func heading(_ size: CGFloat) -> Font {
        .custom(jakartaBold, size: size)
    }

    static func subhead(_ size: CGFloat) -> Font {
        .custom(jakartaSemiBold, size: size)
    }

    static func body(_ size: CGFloat) -> Font {
        .custom(interRegular, size: size)
    }

    static func bodyMedium(_ size: CGFloat) -> Font {
        .custom(interMedium, size: size)
    }

    static func button(_ size: CGFloat) -> Font {
        .custom(interSemiBold, size: size)
    }

    static func uiBold(_ size: CGFloat) -> Font {
        .custom(interBold, size: size)
    }

    static func caption(_ size: CGFloat) -> Font {
        .custom(interRegular, size: size)
    }
}
