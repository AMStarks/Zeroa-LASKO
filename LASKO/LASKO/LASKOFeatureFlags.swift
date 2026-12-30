import Foundation

/// Compile-time style feature gates for the LASKO App Store build.
/// Flip these to `true` when the feature has a real backend and is ready for shipping.
enum LASKOFeatureFlags {
    /// FluxDrive storage UI and side-menu entry. Off for 1.0.1 — placeholders priced in TLS.
    static let fluxDriveEnabled = false

    /// Subscription / "Unlock AI Features" UI. Off for 1.0.1 — placeholder, no StoreKit.
    static let subscriptionEnabled = false

    // MARK: - Look shell (1.0.1)

    /// Channels / hubs / spaces — no Halo backend yet. Keep tab hidden.
    static let channelsEnabled = false

    /// Events / RSVP / live threads — no backend. Keep tab hidden.
    static let eventsEnabled = false

    /// Notifications / activity inbox — store build has no inbox API. Keep tab hidden.
    static let notificationsEnabled = false

    /// Following feed tab — needs LASKOSocialAPI from main. Hide until ported.
    static let followingFeedEnabled = false

    /// Pulse catch-up feed — no backend.
    static let pulseFeedEnabled = false

    /// Discover / installable feeds — no backend.
    static let discoverFeedEnabled = false

    /// Creator Studio, analytics, memberships, tips, schedule.
    static let studioEnabled = false

    /// Starter packs, invite QR / 7-day look links.
    static let invitesEnabled = false

    /// Youth / guardian controls (kids-category obligations).
    static let youthGuardianEnabled = false

    /// Guest browsing of the public feed without Zeroa (read-only). Live 1.0 already allowed browsing after Get Started; keep as an explicit Welcome action.
    static let guestBrowseEnabled = true
}
