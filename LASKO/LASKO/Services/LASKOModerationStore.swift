import Foundation
import Combine

/// Local-first block / hide store for Apple Guideline 1.2 (UGC safety).
/// Persists in standard UserDefaults so it survives relaunches and works offline.
@MainActor
final class LASKOModerationStore: ObservableObject {
    static let shared = LASKOModerationStore()

    private enum Keys {
        static let blocked = "lasko_blocked_user_ids"
        static let hiddenPosts = "lasko_hidden_post_ids"
    }

    @Published private(set) var blockedUserIds: Set<String> = []
    @Published private(set) var hiddenPostIds: Set<String> = []

    private init() {
        blockedUserIds = Self.loadSet(forKey: Keys.blocked)
        hiddenPostIds = Self.loadSet(forKey: Keys.hiddenPosts)
    }

    // MARK: - Identity helpers

    /// Prefer on-chain / Halo address; fall back to author handle.
    static func identity(for post: Post) -> String {
        let raw = (post.tlsAddress?.isEmpty == false ? post.tlsAddress! : post.author)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return raw
    }

    func isBlocked(_ identity: String) -> Bool {
        let key = normalize(identity)
        guard !key.isEmpty else { return false }
        return blockedUserIds.contains(key)
    }

    func isPostHidden(_ postId: String) -> Bool {
        hiddenPostIds.contains(postId)
    }

    func shouldShow(_ post: Post) -> Bool {
        if isPostHidden(post.id) { return false }
        if isBlocked(Self.identity(for: post)) { return false }
        return true
    }

    func visiblePosts(from posts: [Post]) -> [Post] {
        posts.filter { shouldShow($0) }
    }

    func visibleReplies(from replies: [Post]) -> [Post] {
        replies.filter { shouldShow($0) }
    }

    // MARK: - Mutations

    func hidePost(id: String) {
        var next = hiddenPostIds
        next.insert(id)
        hiddenPostIds = next
        persist(next, forKey: Keys.hiddenPosts)
    }

    func blockUser(identity: String) {
        let key = normalize(identity)
        guard !key.isEmpty else { return }
        var next = blockedUserIds
        next.insert(key)
        blockedUserIds = next
        persist(next, forKey: Keys.blocked)
    }

    func unblockUser(identity: String) {
        let key = normalize(identity)
        var next = blockedUserIds
        next.remove(key)
        blockedUserIds = next
        persist(next, forKey: Keys.blocked)
    }

    /// Sorted list for Settings UI.
    var blockedUsersSorted: [String] {
        blockedUserIds.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    func clearAll() {
        blockedUserIds = []
        hiddenPostIds = []
        UserDefaults.standard.removeObject(forKey: Keys.blocked)
        UserDefaults.standard.removeObject(forKey: Keys.hiddenPosts)
    }

    // MARK: - Persistence

    private func normalize(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func persist(_ set: Set<String>, forKey key: String) {
        UserDefaults.standard.set(Array(set), forKey: key)
    }

    private static func loadSet(forKey key: String) -> Set<String> {
        if let arr = UserDefaults.standard.array(forKey: key) as? [String] {
            return Set(arr.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
        }
        return []
    }
}

extension Notification.Name {
    static let laskoDidDeleteAccount = Notification.Name("laskoDidDeleteAccount")
    static let laskoModerationToast = Notification.Name("laskoModerationToast")
}
