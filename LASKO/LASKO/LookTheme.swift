import SwiftUI

/// LASKO Look design tokens and shared components (from LASKO Look prototype, Aug 2026).
/// Orange brand, light canvas — live app uses LASKOService, never LookSession dummy data.
enum Look {
    static let orange = Color(red: 1.0, green: 0.60, blue: 0.0)
    static let deep = Color(red: 0.85, green: 0.32, blue: 0.02)
    static let gold = Color(red: 0.61, green: 0.60, blue: 0.46)
    static let ink = Color(red: 0.07, green: 0.07, blue: 0.08)
    static let secondary = Color(red: 0.42, green: 0.42, blue: 0.45)
    static let canvas = Color.white
    static let wash = Color(red: 0.955, green: 0.948, blue: 0.940)
    static let up = Color(red: 0.12, green: 0.62, blue: 0.38)
    static let down = Color(red: 0.82, green: 0.22, blue: 0.24)
    static let warn = Color(red: 0.85, green: 0.45, blue: 0.08)
    static let radius: CGFloat = 20
    static let cardRadius: CGFloat = 18
    static let welcomeCharcoal = Color(red: 0.15, green: 0.15, blue: 0.15)
    static let tabTitleFont = Font.system(size: 28, weight: .bold)
    static let tabHeaderRowHeight: CGFloat = 40
    static let tabHeaderTopPadding: CGFloat = 12
    static let tabHeaderBottomPadding: CGFloat = 8
    /// Extra scroll padding once FloatingTabBar is in `.safeAreaInset`.
    static let tabBarClearance: CGFloat = 28
}

// MARK: - Buttons

struct FillButton: View {
    let title: String
    var enabled: Bool = true
    var isLoading: Bool = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        .scaleEffect(0.8)
                }
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(enabled && !isLoading ? Look.orange : Look.orange.opacity(0.35))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!enabled || isLoading)
    }
}

struct OutlineButton: View {
    let title: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(Look.deep)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(Look.canvas)
                .overlay(Capsule().stroke(Look.deep, lineWidth: 1.5))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct WelcomeOutlineButton: View {
    let title: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(Color.clear)
                .overlay(Capsule().stroke(Color.white.opacity(0.35), lineWidth: 1.5))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct SquircleButton: View {
    let title: String
    let systemImage: String
    var emphasized: Bool = false
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(emphasized ? .white : Look.ink)
                    .frame(width: 58, height: 58)
                    .background(emphasized ? Look.orange : Look.wash)
                    .clipShape(RoundedRectangle(cornerRadius: Look.radius, style: .continuous))
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Look.ink)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
}

struct CircleIconButton: View {
    let systemImage: String
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(Look.ink)
                .frame(width: 40, height: 40)
                .background(Look.wash)
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Cards / chrome

struct LookCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Look.wash)
            .clipShape(RoundedRectangle(cornerRadius: Look.cardRadius, style: .continuous))
    }
}

struct ScreenHeader: View {
    let title: String
    var back: (() -> Void)? = nil
    var trailing: String? = nil
    var trailingAction: (() -> Void)? = nil

    var body: some View {
        HStack {
            if let back {
                Button("Back", action: back)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(Look.deep)
                    .frame(minWidth: 56, alignment: .leading)
            }
            Spacer()
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(Look.ink)
            Spacer()
            if let trailing, let trailingAction {
                Button(trailing, action: trailingAction)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(Look.deep)
                    .frame(minWidth: 56, alignment: .trailing)
            } else if back != nil {
                Color.clear.frame(width: 56, height: 1)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
}

struct TabScreenHeader<Trailing: View>: View {
    let title: String
    @ViewBuilder var trailing: () -> Trailing

    init(title: String, @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }) {
        self.title = title
        self.trailing = trailing
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(title.uppercased())
                .font(Look.tabTitleFont)
                .foregroundColor(Look.ink)
            Spacer(minLength: 0)
            trailing()
        }
        .frame(height: Look.tabHeaderRowHeight)
        .padding(.horizontal, 20)
        .padding(.top, Look.tabHeaderTopPadding)
        .padding(.bottom, Look.tabHeaderBottomPadding)
    }
}

struct FeedHeaderBrand: View {
    var body: some View {
        HStack(spacing: 10) {
            Image("LaskoFullLogo")
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 40, height: 40)
            Text("LASKO")
                .font(Look.tabTitleFont)
                .foregroundColor(Look.ink)
        }
    }
}

struct RowButton: View {
    let title: String
    var icon: String? = nil
    var value: String? = nil
    var destructive: Bool = false
    var accessibilityId: String? = nil
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(destructive ? Look.down : Look.orange)
                        .frame(width: 24)
                }
                Text(title)
                    .font(.system(size: 16))
                    .foregroundColor(destructive ? Look.down : Look.ink)
                Spacer()
                if let value {
                    Text(value)
                        .font(.system(size: 15))
                        .foregroundColor(Look.secondary)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Look.secondary.opacity(0.5))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(accessibilityId ?? "")
    }
}

struct Chip: View {
    let text: String
    var filled: Bool = false
    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(filled ? .white : Look.deep)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(filled ? Look.orange : Look.orange.opacity(0.12))
            .clipShape(Capsule())
    }
}

struct ToastBanner: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 14, weight: .medium))
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Look.ink.opacity(0.92))
            .clipShape(Capsule())
            .padding(.bottom, 88)
    }
}

struct AvatarView: View {
    let name: String
    var size: CGFloat = 40
    var body: some View {
        Text(lookInitials(name))
            .font(.system(size: size * 0.36, weight: .semibold))
            .foregroundColor(.white)
            .frame(width: size, height: size)
            .background(lookAvatarColor(name))
            .clipShape(Circle())
    }
}

struct LookProfileAvatar: View {
    let image: UIImage?
    let name: String
    var size: CGFloat = 40

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                AvatarView(name: name, size: size)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}

func lookInitials(_ name: String) -> String {
    let parts = name.split(separator: " ")
    let letters = parts.prefix(2).compactMap { $0.first }
    if letters.isEmpty {
        return String(name.prefix(1)).uppercased()
    }
    return String(letters).uppercased()
}

func lookAvatarColor(_ name: String) -> Color {
    let palette: [Color] = [
        Look.deep,
        Color(red: 0.18, green: 0.42, blue: 0.38),
        Color(red: 0.28, green: 0.28, blue: 0.52),
        Color(red: 0.55, green: 0.28, blue: 0.18),
        Color(red: 0.20, green: 0.36, blue: 0.55)
    ]
    let idx = abs(name.hashValue) % palette.count
    return palette[idx]
}

// MARK: - Floating tab bar

/// Floating capsule tab bar with safe-area clearance (same approach as Zeroa 1.1.2).
struct FloatingTabBar: View {
    @Binding var selectedTab: Int
    var profileName: String = "You"
    var profileImage: UIImage? = nil
    var showChannels: Bool = LASKOFeatureFlags.channelsEnabled
    var showEvents: Bool = LASKOFeatureFlags.eventsEnabled
    var showNotifications: Bool = LASKOFeatureFlags.notificationsEnabled
    var notificationBadge: Int = 0

    /// Compact Home + Profile when gated features are off.
    private var tabs: [(icon: String, label: String, index: Int)] {
        var items: [(String, String, Int)] = [("house.fill", "Home", 0)]
        if showChannels { items.append(("person.3.fill", "Channels", 1)) }
        if showEvents { items.append(("calendar", "Events", 2)) }
        if showNotifications { items.append(("bell.fill", "Notifications", 3)) }
        items.append(("person.crop.circle.fill", "Profile", 4))
        return items.map { ($0.0, $0.1, $0.2) }
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(tabs, id: \.index) { tab in
                if tab.index == 4 {
                    profileBarItem(tab.index)
                } else {
                    barItem(tab.icon, tab.label, tab.index, badge: tab.index == 3 ? notificationBadge : 0)
                }
            }
        }
        .padding(6)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.black.opacity(0.06), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.10), radius: 16, y: 6)
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
        .accessibilityIdentifier("lasko.floatingTabBar")
    }

    private func profileBarItem(_ index: Int) -> some View {
        Button {
            selectedTab = index
        } label: {
            LookProfileAvatar(image: profileImage, name: profileName, size: 28)
                .overlay(
                    Circle()
                        .stroke(selectedTab == index ? Look.orange : Color.clear, lineWidth: 2)
                )
                .frame(width: 46, height: 44)
                .background(selectedTab == index ? Look.orange.opacity(0.18) : Color.clear)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Profile")
        .accessibilityIdentifier("bottomNav.profile")
    }

    private func barItem(_ icon: String, _ label: String, _ index: Int, badge: Int = 0) -> some View {
        Button {
            selectedTab = index
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(selectedTab == index ? .white : Look.secondary)
                    .frame(width: 46, height: 44)
                    .background(selectedTab == index ? Look.orange : Color.clear)
                    .clipShape(Capsule())
                if badge > 0 && selectedTab != index {
                    Text("\(min(badge, 9))")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 14, height: 14)
                        .background(Look.down)
                        .clipShape(Circle())
                        .offset(x: -4, y: 4)
                }
            }
            .accessibilityLabel(label)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("bottomNav.\(label.lowercased())")
    }
}
