import SwiftUI

struct BlockedUsersView: View {
    @ObservedObject private var moderation = LASKOModerationStore.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color(red: 0.15, green: 0.15, blue: 0.15)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                HStack {
                    Text("Blocked Users")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundColor(.white)
                    Spacer()
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundColor(.white.opacity(0.9))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)

                Text("Blocked accounts are hidden from your feed and comments on this device. Unblock anytime.")
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.7))
                    .padding(.horizontal, 20)

                if moderation.blockedUsersSorted.isEmpty {
                    Spacer()
                    VStack(spacing: 10) {
                        Image(systemName: "person.slash")
                            .font(.system(size: 36))
                            .foregroundColor(.white.opacity(0.4))
                        Text("No blocked users")
                            .foregroundColor(.white.opacity(0.7))
                    }
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(moderation.blockedUsersSorted, id: \.self) { identity in
                                HStack(spacing: 12) {
                                    Image(systemName: "person.fill.xmark")
                                        .foregroundColor(Color(red: 1.0, green: 0.6, blue: 0.0))
                                    Text(shortLabel(identity))
                                        .foregroundColor(.white)
                                        .font(.system(size: 14, weight: .medium))
                                        .lineLimit(1)
                                    Spacer()
                                    Button("Unblock") {
                                        moderation.unblockUser(identity: identity)
                                    }
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(Color(red: 1.0, green: 0.6, blue: 0.0))
                                }
                                .padding(14)
                                .background(Color.white.opacity(0.06))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(Color.white.opacity(0.1), lineWidth: 1)
                                )
                                .cornerRadius(12)
                            }
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 24)
                    }
                }
            }
        }
    }

    private func shortLabel(_ identity: String) -> String {
        if identity.count > 18 {
            return String(identity.prefix(8)) + "…" + String(identity.suffix(6))
        }
        return identity
    }
}
