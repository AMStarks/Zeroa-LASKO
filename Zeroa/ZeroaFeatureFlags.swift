import Foundation

/// Ship gates for App Store. Flip on when a feature is ready for reviewers.
enum ZeroaFeatureFlags {
    /// Switchboard / Hybrid Messaging (needs live HTTPS relay).
    static let switchboardEnabled = false
    /// AI / Nova / xAI surfaces (consent + network).
    static let aiFeaturesEnabled = false

    // MARK: - Coins (1.1.2: Telestai only)

    /// Display names used by HomeView / Filters. Services for other coins stay in the tree for a later release.
    static let enabledCoinNames: [String] = ["Telestai"]

    /// `CoinType` cases that may appear in pickers, history, send, and receive.
    static let enabledCoinTypes: [CoinType] = [.telestai]

    static func isCoinNameEnabled(_ name: String) -> Bool {
        enabledCoinNames.contains(name)
    }

    static func isCoinTypeEnabled(_ type: CoinType) -> Bool {
        enabledCoinTypes.contains(type)
    }
}

extension CoinType {
    /// Cases allowed to ship in the current build (gated by `ZeroaFeatureFlags`).
    static var shippedCases: [CoinType] {
        allCases.filter { ZeroaFeatureFlags.isCoinTypeEnabled($0) }
    }
}
