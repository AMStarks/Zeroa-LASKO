import Foundation

/// Compile-time style feature gates for the LASKO App Store build.
/// Flip these to `true` when the feature is ready for shipping (and StoreKit / IAP is wired).
enum LASKOFeatureFlags {
    /// FluxDrive storage UI and side-menu entry. Off for 1.0 — placeholders priced in TLS.
    static let fluxDriveEnabled = false

    /// Subscription / "Unlock AI Features" UI and side-menu entry. Off for 1.0 — placeholder, no StoreKit.
    static let subscriptionEnabled = false
}
