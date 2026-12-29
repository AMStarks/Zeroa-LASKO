import SwiftUI

/// Look UI tokens and components from the Zeroa Look prototype (Aug 2026).
/// Wired into the live app — keep using WalletService / DesignSystem theme where needed.
enum Look {
    static let purple = Color(red: 0.31, green: 0.13, blue: 0.36)
    static let lilac = Color(red: 0.70, green: 0.50, blue: 0.78)
    static let gold = Color(red: 0.72, green: 0.55, blue: 0.22)
    static let ink = Color(red: 0.07, green: 0.07, blue: 0.08)
    static let secondary = Color(red: 0.42, green: 0.42, blue: 0.45)
    static let canvas = Color.white
    static let wash = Color(red: 0.945, green: 0.945, blue: 0.955)
    static let up = Color(red: 0.12, green: 0.62, blue: 0.38)
    static let down = Color(red: 0.82, green: 0.22, blue: 0.24)
    static let warn = Color(red: 0.85, green: 0.45, blue: 0.08)
    static let radius: CGFloat = 20
    static let cardRadius: CGFloat = 18
    static let bubbleRadius: CGFloat = 18
    /// Breathing room below the last scroll row once `FloatingTabBar` is hosted in
    /// `.safeAreaInset` (that inset already reserves the bar’s measured height).
    static let tabBarClearance: CGFloat = 28
}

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
            .background(enabled && !isLoading ? Look.purple : Look.purple.opacity(0.35))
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
                .foregroundColor(Look.purple)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(Look.canvas)
                .overlay(Capsule().stroke(Look.purple, lineWidth: 1.5))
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
                    .background(emphasized ? Look.purple : Look.wash)
                    .clipShape(RoundedRectangle(cornerRadius: Look.radius, style: .continuous))
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Look.ink)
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
                    .foregroundColor(Look.purple)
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
                    .foregroundColor(Look.purple)
                    .frame(minWidth: 56, alignment: .trailing)
            } else if back != nil {
                Color.clear.frame(width: 56, height: 1)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
}

struct FieldLabel: View {
    let title: String
    var body: some View {
        Text(title)
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(Look.secondary)
    }
}

struct LookField: View {
    let placeholder: String
    @Binding var text: String
    var secure: Bool = false

    var body: some View {
        Group {
            if secure {
                SecureField(placeholder, text: $text)
            } else {
                TextField(placeholder, text: $text)
            }
        }
        .font(.system(size: 16))
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Look.wash)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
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
                        .foregroundColor(destructive ? Look.down : Look.lilac)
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
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(accessibilityId ?? title)
    }
}

/// Floating capsule tab bar — Profile / Board / Wallet / Menu.
struct FloatingTabBar: View {
    @Binding var selectedTab: Int
    /// When false, Board still appears but is a non-networking "Coming soon" tab.
    var boardEnabled: Bool = ZeroaFeatureFlags.switchboardEnabled

    var body: some View {
        HStack(spacing: 4) {
            barItem("person.crop.circle.fill", "Profile", 0)
            barItem("bubble.left.and.bubble.right.fill", "Board", 1)
            barItem("wallet.pass.fill", "Wallet", 2)
            barItem("line.3.horizontal", "Menu", 3)
                .accessibilityIdentifier("bottomNav.menu")
        }
        .padding(6)
        .background(.ultraThinMaterial)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.black.opacity(0.06), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.10), radius: 16, y: 6)
        .padding(.horizontal, 22)
        .padding(.bottom, 10)
    }

    private func barItem(_ icon: String, _ label: String, _ index: Int) -> some View {
        Button {
            selectedTab = index
        } label: {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(selectedTab == index ? .white : Look.secondary)
                .frame(width: 52, height: 44)
                .background(selectedTab == index ? Look.purple : Color.clear)
                .clipShape(Capsule())
                .opacity(index == 1 && !boardEnabled && selectedTab != 1 ? 0.55 : 1)
                .accessibilityLabel(label)
        }
        .buttonStyle(.plain)
    }
}

/// Board tab when Switchboard is gated off for App Review.
struct BoardComingSoonView: View {
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Switchboard")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(Look.ink)
                Circle()
                    .fill(Look.secondary.opacity(0.35))
                    .frame(width: 8, height: 8)
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 12)

            Spacer()
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 56, weight: .light))
                .foregroundColor(Look.lilac)
            Text("Coming soon")
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(Look.ink)
                .padding(.top, 12)
            Text("Messaging will return when the Switchboard relay is ready for review.")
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
