import SwiftUI

/// Session chrome for the Look refresh: guest vs authenticated, selected tab, path for pushed screens.
final class LookShellState: ObservableObject {
    @Published var hasEnteredApp = false
    @Published var isGuest = false
    @Published var selectedTab = 0
    @Published var path = NavigationPath()
    @Published var showComposer = false
    @Published var showSettings = false
    @Published var showSupport = false
    @Published var toast: String?

    func enterAsMember() {
        isGuest = false
        hasEnteredApp = true
        selectedTab = 0
        path = NavigationPath()
    }

    func enterAsGuest() {
        isGuest = true
        hasEnteredApp = true
        selectedTab = 0
        path = NavigationPath()
    }

    func leaveToWelcome() {
        hasEnteredApp = false
        isGuest = false
        selectedTab = 0
        path = NavigationPath()
        showComposer = false
        showSettings = false
        showSupport = false
    }

    func showToast(_ message: String) {
        toast = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self] in
            if self?.toast == message {
                self?.toast = nil
            }
        }
    }
}

enum LookRoute: Hashable {
    case post(String)
    case settings
    case support
    case blockedUsers
    case guidelines
}

/// Root host after welcome: Home + Profile (Channels/Events/Notifications gated off).
struct DashboardHost: View {
    @EnvironmentObject var laskoService: LASKOService
    @EnvironmentObject var authUIState: AuthUIState
    @EnvironmentObject var shell: LookShellState
    @ObservedObject private var moderation = LASKOModerationStore.shared

    var body: some View {
        NavigationStack(path: $shell.path) {
            Group {
                switch shell.selectedTab {
                case 4:
                    LookProfileTab()
                case 1 where LASKOFeatureFlags.channelsEnabled:
                    ComingSoonTab(title: "Channels", systemImage: "person.3", blurb: "Channels and Spaces will appear when the Halo hubs API is ready.")
                case 2 where LASKOFeatureFlags.eventsEnabled:
                    ComingSoonTab(title: "Events", systemImage: "calendar", blurb: "Events and RSVPs will appear when the events API is ready.")
                case 3 where LASKOFeatureFlags.notificationsEnabled:
                    ComingSoonTab(title: "Notifications", systemImage: "bell", blurb: "Activity inbox will appear when notifications are wired.")
                default:
                    LookHomeFeed()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Look.canvas.ignoresSafeArea())
            .safeAreaInset(edge: .bottom, spacing: 0) {
                FloatingTabBar(
                    selectedTab: $shell.selectedTab,
                    profileName: laskoService.username.isEmpty ? "You" : laskoService.username,
                    profileImage: nil
                )
            }
            .navigationBarHidden(true)
            .navigationDestination(for: LookRoute.self) { route in
                switch route {
                case .post(let id):
                    CommentsView(postId: id, sequentialCode: id)
                        .environmentObject(laskoService)
                        .navigationBarHidden(true)
                case .settings:
                    LASKOSettingsView()
                        .environmentObject(laskoService)
                        .environmentObject(authUIState)
                case .support:
                    LASKOSupportView()
                case .blockedUsers:
                    BlockedUsersView()
                case .guidelines:
                    CommunityGuidelinesView()
                }
            }
        }
        .sheet(isPresented: $shell.showComposer) {
            ModernPostComposerView()
        }
        .sheet(isPresented: $shell.showSettings) {
            LASKOSettingsView()
                .environmentObject(laskoService)
                .environmentObject(authUIState)
        }
        .sheet(isPresented: $shell.showSupport) {
            LASKOSupportView()
        }
        .onReceive(NotificationCenter.default.publisher(for: .laskoModerationToast)) { note in
            if let message = note.userInfo?["message"] as? String {
                shell.showToast(message)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .laskoDidDeleteAccount)) { _ in
            shell.leaveToWelcome()
            authUIState.step = .idle
        }
    }
}

struct ComingSoonTab: View {
    let title: String
    let systemImage: String
    let blurb: String

    var body: some View {
        VStack(spacing: 0) {
            TabScreenHeader(title: title)
            Spacer()
            Image(systemName: systemImage)
                .font(.system(size: 56, weight: .light))
                .foregroundColor(Look.orange.opacity(0.7))
            Text("Coming soon")
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(Look.ink)
                .padding(.top, 12)
            Text(blurb)
                .font(.system(size: 15))
                .foregroundColor(Look.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
                .padding(.top, 8)
            Spacer()
                .frame(minHeight: Look.tabBarClearance)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Look.canvas.ignoresSafeArea())
    }
}

// MARK: - Home feed

struct LookHomeFeed: View {
    @EnvironmentObject var laskoService: LASKOService
    @EnvironmentObject var shell: LookShellState
    @ObservedObject private var moderation = LASKOModerationStore.shared

    private var visiblePosts: [Post] {
        moderation.visiblePosts(from: laskoService.posts)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 12) {
                FeedHeaderBrand()
                Spacer(minLength: 0)
                if !shell.isGuest && laskoService.isAuthenticatedWithZeroa {
                    CircleIconButton(systemImage: "square.and.pencil") {
                        shell.showComposer = true
                    }
                    .accessibilityIdentifier("home.compose")
                }
            }
            .frame(height: Look.tabHeaderRowHeight)
            .padding(.horizontal, 20)
            .padding(.top, Look.tabHeaderTopPadding)
            .padding(.bottom, Look.tabHeaderBottomPadding)

            if shell.isGuest {
                Text("You’re a guest. Join via Zeroa to post, reply, or like.")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Look.deep)
                    .frame(maxWidth: .infinity)
                    .padding(10)
                    .background(Look.orange.opacity(0.12))
            } else if !laskoService.isAuthenticatedWithZeroa {
                HStack(spacing: 10) {
                    Image(systemName: "link.circle.fill").foregroundColor(Look.orange)
                    Text("Connect to Zeroa to post and comment")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(Look.ink)
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Look.wash)
                .padding(.horizontal, 16)
            }

            // Only ship feed modes the store backend supports (single chronological feed).
            if LASKOFeatureFlags.followingFeedEnabled
                || LASKOFeatureFlags.pulseFeedEnabled
                || LASKOFeatureFlags.discoverFeedEnabled {
                // Placeholder for future segmented feeds — intentionally unused while flags are false.
                EmptyView()
            }

            if laskoService.isLoading && visiblePosts.isEmpty {
                Spacer()
                ProgressView()
                    .tint(Look.orange)
                    .scaleEffect(1.2)
                Spacer()
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 12) {
                        if visiblePosts.isEmpty {
                            Text("No posts yet. Pull to refresh, or compose the first one.")
                                .font(.system(size: 15))
                                .foregroundColor(Look.secondary)
                                .padding(24)
                        }
                        ForEach(visiblePosts) { post in
                            LookPostCard(post: post) {
                                shell.path.append(LookRoute.post(post.id))
                            }
                        }
                        Color.clear.frame(height: Look.tabBarClearance)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 20)
                    .padding(.top, 8)
                }
                .refreshable {
                    if LASKOService.isScreenshotDemoMode {
                        laskoService.loadMockData()
                    } else {
                        await laskoService.fetchPosts()
                    }
                }
            }
        }
        .onAppear {
            if LASKOService.isScreenshotDemoMode {
                laskoService.loadMockData()
            } else if !shell.isGuest || true {
                Task { await laskoService.fetchPosts() }
            }
        }
    }
}

// MARK: - Post card

struct LookPostCard: View {
    let post: Post
    let onTap: () -> Void
    @EnvironmentObject var laskoService: LASKOService
    @EnvironmentObject var shell: LookShellState
    @State private var isLiked: Bool = false
    @State private var likesCount: Int = 0
    @State private var isAnnounced = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(action: onTap) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        postAvatar
                        VStack(alignment: .leading, spacing: 2) {
                            Text(laskoService.getDisplayName(for: post.author))
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(Look.ink)
                            Text(lookTimeAgo(from: post.timestamp))
                                .font(.system(size: 12))
                                .foregroundColor(Look.secondary)
                        }
                        Spacer()
                        if let rank = getRankImageName(for: post.userRank) {
                            Image(systemName: rank)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Look.orange)
                        }
                    }
                    Text(post.content)
                        .font(.system(size: 16))
                        .foregroundColor(Look.ink)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("feed.post.\(post.id)")
            .accessibilityLabel("Open post")

            HStack(spacing: 0) {
                actionButton(
                    systemImage: "message",
                    count: post.replies,
                    active: false,
                    activeColor: Color(red: 0.35, green: 0.75, blue: 1.0)
                ) {
                    onTap()
                }

                Spacer()

                actionButton(
                    systemImage: "megaphone",
                    count: 0,
                    active: isAnnounced,
                    activeColor: .green
                ) {
                    isAnnounced.toggle()
                }

                Spacer()

                actionButton(
                    systemImage: isLiked ? "flame.fill" : "flame",
                    count: likesCount,
                    active: isLiked,
                    activeColor: .red
                ) {
                    guard !shell.isGuest else {
                        shell.showToast("Join via Zeroa to like posts")
                        return
                    }
                    isLiked.toggle()
                    likesCount += isLiked ? 1 : -1
                    Task { await laskoService.likePost(post) }
                }

                Spacer()

                TelestaiRewardActionButton()

                Spacer()

                ContentModerationMenu(post: post, contentKind: "Post")
                    .environmentObject(laskoService)
                    .accessibilityIdentifier("post.moderationMenu")
            }
        }
        .padding(14)
        .background(Look.wash)
        .clipShape(RoundedRectangle(cornerRadius: Look.cardRadius, style: .continuous))
        .onAppear {
            isLiked = post.isLiked
            likesCount = post.likes
        }
    }

    @ViewBuilder
    private var postAvatar: some View {
        if let urlStr = post.avatarURL, let url = URL(string: urlStr) {
            AsyncImage(url: url) { img in
                img.resizable().scaledToFill()
            } placeholder: {
                AvatarView(name: post.author, size: 40)
            }
            .frame(width: 40, height: 40)
            .clipShape(Circle())
        } else {
            AvatarView(name: laskoService.getDisplayName(for: post.author), size: 40)
        }
    }

    private func actionButton(
        systemImage: String,
        count: Int,
        active: Bool,
        activeColor: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 16, weight: .medium))
                Text("\(count)")
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundColor(active ? activeColor : Look.secondary)
        }
        .buttonStyle(.plain)
    }
}

func lookTimeAgo(from date: Date) -> String {
    let timeInterval = Date().timeIntervalSince(date)
    if timeInterval < 60 { return "now" }
    if timeInterval < 3600 { return "\(Int(timeInterval / 60))m" }
    if timeInterval < 86400 { return "\(Int(timeInterval / 3600))h" }
    return "\(Int(timeInterval / 86400))d"
}

// MARK: - Profile tab

struct LookProfileTab: View {
    @EnvironmentObject var laskoService: LASKOService
    @EnvironmentObject var authUIState: AuthUIState
    @EnvironmentObject var shell: LookShellState
    @ObservedObject private var moderation = LASKOModerationStore.shared
    @State private var showLogout = false
    @State private var showingNameEditor = false
    @State private var showingBioEditor = false
    @State private var bio = "Building the future of decentralized social media on LASKO"
    @AppStorage("lasko_profile_bio") private var storedBio = ""

    private var userPosts: [Post] {
        let addr = laskoService.currentTLSAddress
        return moderation.visiblePosts(from: laskoService.posts.filter { p in
            guard let a = addr, !a.isEmpty else { return false }
            return p.tlsAddress == a
        })
    }

    var body: some View {
        VStack(spacing: 0) {
            TabScreenHeader(title: "Profile") {
                CircleIconButton(systemImage: "gearshape") {
                    shell.showSettings = true
                }
                .accessibilityIdentifier("profile.settings")
            }

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    profileHeader

                    LookCard {
                        VStack(alignment: .leading, spacing: 0) {
                            RowButton(title: "Settings", icon: "gearshape.fill", accessibilityId: "profile.row.settings") {
                                shell.showSettings = true
                            }
                            Divider().padding(.leading, 52)
                            RowButton(title: "Blocked Users", icon: "person.slash", accessibilityId: "profile.row.blocked") {
                                shell.path.append(LookRoute.blockedUsers)
                            }
                            Divider().padding(.leading, 52)
                            RowButton(title: "Community Guidelines", icon: "shield.checkered", accessibilityId: "profile.row.guidelines") {
                                shell.path.append(LookRoute.guidelines)
                            }
                            Divider().padding(.leading, 52)
                            RowButton(title: "Support & Help", icon: "questionmark.circle", accessibilityId: "profile.row.support") {
                                shell.showSupport = true
                            }
                        }
                    }

                    if !shell.isGuest {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Your posts")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(Look.ink)
                            if userPosts.isEmpty {
                                Text("Posts you create will show up here.")
                                    .font(.system(size: 14))
                                    .foregroundColor(Look.secondary)
                                    .padding(.vertical, 8)
                            } else {
                                ForEach(userPosts) { post in
                                    LookPostCard(post: post) {
                                        shell.path.append(LookRoute.post(post.id))
                                    }
                                }
                            }
                        }
                    }

                    Button(shell.isGuest ? "Leave guest" : "Sign out") {
                        showLogout = true
                    }
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(Look.down)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    .accessibilityIdentifier("profile.signOut")

                    Color.clear.frame(height: Look.tabBarClearance + 24)
                }
                .padding(.horizontal, 16)
            }
        }
        .onAppear {
            if !storedBio.isEmpty { bio = storedBio }
        }
        .alert(shell.isGuest ? "Leave guest browsing?" : "Sign out of LASKO?", isPresented: $showLogout) {
            Button("Cancel", role: .cancel) {}
            Button(shell.isGuest ? "Leave" : "Sign out", role: .destructive) {
                if !shell.isGuest {
                    // Clear auth presentation; session teardown is soft (Zeroa holds wallet).
                    authUIState.step = .idle
                }
                shell.leaveToWelcome()
            }
        }
        .sheet(isPresented: $showingNameEditor) {
            NameEditorView(username: $laskoService.username)
        }
        .sheet(isPresented: $showingBioEditor) {
            BioEditorView(bio: $bio)
                .onDisappear { storedBio = bio }
        }
    }

    private var profileHeader: some View {
        HStack(alignment: .top, spacing: 14) {
            AvatarView(name: laskoService.username.isEmpty ? "Guest" : laskoService.username, size: 72)
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(shell.isGuest ? "Guest" : (laskoService.username.isEmpty ? "LASKO user" : laskoService.username))
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(Look.ink)
                    if !shell.isGuest {
                        Button { showingNameEditor = true } label: {
                            Image(systemName: "pencil")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(Look.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                if shell.isGuest {
                    Text("Join via Zeroa to edit your profile and post.")
                        .font(.system(size: 14))
                        .foregroundColor(Look.secondary)
                } else {
                    Button { showingBioEditor = true } label: {
                        Text(bio)
                            .font(.system(size: 14))
                            .foregroundColor(Look.secondary)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    if let addr = laskoService.currentTLSAddress, !addr.isEmpty {
                        Text(String(addr.prefix(12)) + "…" + String(addr.suffix(6)))
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(Look.deep)
                    }
                }
            }
            Spacer()
        }
        .padding(14)
        .background(Look.wash)
        .clipShape(RoundedRectangle(cornerRadius: Look.cardRadius, style: .continuous))
    }
}
