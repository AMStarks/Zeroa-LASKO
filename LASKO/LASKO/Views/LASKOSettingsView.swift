import SwiftUI

struct LASKOSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var laskoService: LASKOService
    @EnvironmentObject private var authUIState: AuthUIState
    @AppStorage("lasko_push_enabled") private var pushEnabled = true
    @AppStorage("lasko_safe_mode") private var safeMode = true
    @AppStorage("lasko_auto_play_media") private var autoPlayMedia = false

    @State private var showBlockedUsers = false
    @State private var showGuidelines = false
    @State private var showDeleteConfirm = false
    @State private var isDeleting = false
    @State private var deleteError: String?
    @State private var showDeleteError = false

    var body: some View {
        NavigationView {
            ZStack {
                Color(red: 0.15, green: 0.15, blue: 0.15)
                    .ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 20) {
                        // Header
                        HStack {
                            Text("Settings")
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

                        settingsRow(
                            title: "Push Notifications",
                            subtitle: "Mentions and replies",
                            isOn: $pushEnabled
                        )

                        settingsRow(
                            title: "Safe Mode",
                            subtitle: "Hide sensitive media by default",
                            isOn: $safeMode
                        )

                        settingsRow(
                            title: "Auto-play Media",
                            subtitle: "Play videos and GIFs automatically",
                            isOn: $autoPlayMedia
                        )

                        // Safety
                        sectionHeader("Safety & Community")

                        navigationRow(
                            title: "Blocked Users",
                            subtitle: "Manage accounts you have blocked",
                            systemImage: "person.slash.fill"
                        ) {
                            showBlockedUsers = true
                        }

                        navigationRow(
                            title: "Community Guidelines",
                            subtitle: "Zero tolerance for abuse and objectionable content",
                            systemImage: "shield.checkered"
                        ) {
                            showGuidelines = true
                        }

                        // Account / Danger Zone
                        sectionHeader("Account")

                        VStack(alignment: .leading, spacing: 10) {
                            Text("Delete Account")
                                .foregroundColor(.red)
                                .font(.system(size: 16, weight: .semibold))
                            Text("Remove local LASKO data and request off-chain deletion for your connected address. On-chain Telestai records cannot be erased.")
                                .foregroundColor(.white.opacity(0.7))
                                .font(.system(size: 13))
                                .fixedSize(horizontal: false, vertical: true)

                            Button(action: { showDeleteConfirm = true }) {
                                HStack {
                                    if isDeleting {
                                        ProgressView().tint(.white)
                                    }
                                    Text(isDeleting ? "Deleting…" : "Delete Account")
                                        .font(.system(size: 15, weight: .semibold))
                                }
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                                .background(Color.red.opacity(0.85))
                                .cornerRadius(12)
                            }
                            .disabled(isDeleting)
                        }
                        .padding(16)
                        .background(Color.white.opacity(0.06))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(Color.red.opacity(0.35), lineWidth: 1)
                        )
                        .cornerRadius(14)
                        .padding(.horizontal, 20)

                        Spacer(minLength: 24)
                    }
                }
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showBlockedUsers) {
                BlockedUsersView()
            }
            .sheet(isPresented: $showGuidelines) {
                CommunityGuidelinesView()
            }
            .alert("Delete your LASKO account?", isPresented: $showDeleteConfirm) {
                Button("Cancel", role: .cancel) {}
                Button("Delete Account", role: .destructive) {
                    performDeleteAccount()
                }
            } message: {
                Text("""
                This will:
                • Delete all local LASKO data (Zeroa auth session, cached feed data, blocked/reported lists, and preferences) and sign you out immediately.
                • Submit an off-chain account/data deletion request for your connected address.
                • Public on-chain Telestai blockchain records are immutable and cannot be erased; all LASKO off-chain and local data is removed.
                """)
            }
            .alert("Could not finish", isPresented: $showDeleteError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(deleteError ?? "Something went wrong.")
            }
        }
    }

    private func performDeleteAccount() {
        isDeleting = true
        Task {
            let result = await laskoService.deleteAccountAndClearLocalData()
            await MainActor.run {
                isDeleting = false
                if result.localCleared {
                    authUIState.step = .idle
                    dismiss()
                    NotificationCenter.default.post(name: .laskoDidDeleteAccount, object: nil)
                } else {
                    deleteError = result.errorMessage ?? "Failed to clear local data."
                    showDeleteError = true
                }
            }
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(.white.opacity(0.55))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.top, 4)
    }

    private func settingsRow(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .foregroundColor(.white)
                        .font(.system(size: 16, weight: .semibold))
                    Text(subtitle)
                        .foregroundColor(.white.opacity(0.75))
                        .font(.system(size: 13))
                }

                Spacer()

                Toggle("", isOn: isOn)
                    .labelsHidden()
            }
        }
        .padding(16)
        .background(Color.white.opacity(0.06))
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color.white.opacity(0.1), lineWidth: 1)
        )
        .cornerRadius(14)
        .padding(.horizontal, 20)
    }

    private func navigationRow(
        title: String,
        subtitle: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .foregroundColor(Color(red: 1.0, green: 0.6, blue: 0.0))
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 24)

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .foregroundColor(.white)
                        .font(.system(size: 16, weight: .semibold))
                    Text(subtitle)
                        .foregroundColor(.white.opacity(0.75))
                        .font(.system(size: 13))
                        .multilineTextAlignment(.leading)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .foregroundColor(.white.opacity(0.4))
            }
            .padding(16)
            .background(Color.white.opacity(0.06))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Color.white.opacity(0.1), lineWidth: 1)
            )
            .cornerRadius(14)
        }
        .buttonStyle(PlainButtonStyle())
        .padding(.horizontal, 20)
    }
}

struct CommunityGuidelinesView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color(red: 0.15, green: 0.15, blue: 0.15)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Community Guidelines")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundColor(.white)
                    Spacer()
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundColor(.white.opacity(0.9))
                    }
                }

                Text("LASKO has zero tolerance for objectionable content and abusive users.")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)

                Text("""
                • Do not post spam, harassment, hate speech, or illegal content.
                • Use Report on any post or comment to flag abuse — reported content is hidden for you immediately.
                • Use Block User to stop seeing someone’s posts and comments.
                • Manage blocks in Settings → Blocked Users.
                • Violations may result in removal from the LASKO / Halo network.
                """)
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)

                Spacer()
            }
            .padding(20)
        }
    }
}
