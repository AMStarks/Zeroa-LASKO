import SwiftUI

struct BlockedUsersView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var moderation = LASKOModerationStore.shared

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Blocked Users", back: { dismiss() })

            if moderation.blockedUserIds.isEmpty {
                Spacer()
                Text("No blocked users")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(Look.secondary)
                Text("When you block someone from a post’s … menu, they appear here.")
                    .font(.system(size: 14))
                    .foregroundColor(Look.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                    .padding(.top, 8)
                Spacer()
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 10) {
                        ForEach(Array(moderation.blockedUserIds).sorted(), id: \.self) { identity in
                            HStack(spacing: 12) {
                                AvatarView(name: identity, size: 40)
                                Text(identity)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(Look.ink)
                                    .lineLimit(1)
                                Spacer()
                                Button("Unblock") {
                                    moderation.unblockUser(identity: identity)
                                }
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Look.deep)
                            }
                            .padding(14)
                            .background(Look.wash)
                            .clipShape(RoundedRectangle(cornerRadius: Look.cardRadius, style: .continuous))
                        }
                        Color.clear.frame(height: 24)
                    }
                    .padding(16)
                }
            }
        }
        .background(Look.canvas.ignoresSafeArea())
    }
}
