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
    @State private var showLicenses = false

    private var openLicensesForUITest: Bool {
        ProcessInfo.processInfo.arguments.contains("-UI_TEST_OPEN_LICENSES")
    }
    @State private var showDeleteConfirm = false
    @State private var isDeleting = false
    @State private var deleteError: String?
    @State private var showDeleteError = false

    var body: some View {
        Group {
            if showLicenses {
                LicensesView(onBack: { showLicenses = false })
            } else {
                settingsRoot
            }
        }
        .onAppear {
            if openLicensesForUITest {
                showLicenses = true
            }
        }
    }

    private var settingsRoot: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScreenHeader(title: "Settings", back: { dismiss() })

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Preferences")
                            .font(LaskoFont.subhead(13))
                            .foregroundColor(Look.secondary)

                        LookCard {
                            VStack(spacing: 0) {
                                settingsToggle(title: "Push Notifications", subtitle: "Mentions and replies", isOn: $pushEnabled)
                                Divider().padding(.leading, 16)
                                settingsToggle(title: "Safe Mode", subtitle: "Hide sensitive media by default", isOn: $safeMode)
                                Divider().padding(.leading, 16)
                                settingsToggle(title: "Auto-play Media", subtitle: "Play videos and GIFs automatically", isOn: $autoPlayMedia)
                            }
                        }

                        Text("Safety & Community")
                            .font(LaskoFont.subhead(13))
                            .foregroundColor(Look.secondary)
                            .padding(.top, 4)

                        LookCard {
                            VStack(spacing: 0) {
                                RowButton(
                                    title: "Blocked Users",
                                    icon: "person.slash.fill",
                                    accessibilityId: "settings.blockedUsers"
                                ) { showBlockedUsers = true }
                                Divider().padding(.leading, 52)
                                RowButton(
                                    title: "Community Guidelines",
                                    icon: "shield.checkered",
                                    accessibilityId: "settings.guidelines"
                                ) { showGuidelines = true }
                            }
                        }

                        Text("About")
                            .font(LaskoFont.subhead(13))
                            .foregroundColor(Look.secondary)
                            .padding(.top, 4)

                        LookCard {
                            Button {
                                showLicenses = true
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "doc.text.fill")
                                        .font(.system(size: 18, weight: .medium))
                                        .foregroundColor(Look.orange)
                                        .frame(width: 24)
                                    Text("Licences")
                                        .font(LaskoFont.body(16))
                                        .foregroundColor(Look.ink)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(Look.secondary.opacity(0.5))
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 14)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("settings.licenses")
                        }

                        Text("Account")
                            .font(LaskoFont.subhead(13))
                            .foregroundColor(Look.secondary)
                            .padding(.top, 4)

                        LookCard {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Delete Account")
                                    .font(LaskoFont.button(16))
                                    .foregroundColor(Look.down)
                                Text("Remove local LASKO data and request off-chain deletion for your connected address. On-chain Telestai records cannot be erased.")
                                    .font(LaskoFont.caption(13))
                                    .foregroundColor(Look.secondary)
                                    .fixedSize(horizontal: false, vertical: true)

                                Button(action: { showDeleteConfirm = true }) {
                                    HStack {
                                        if isDeleting {
                                            ProgressView().tint(.white)
                                        }
                                        Text(isDeleting ? "Deleting…" : "Delete Account")
                                            .font(LaskoFont.button(15))
                                    }
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 46)
                                    .background(Look.down.opacity(0.9))
                                    .clipShape(Capsule())
                                }
                                .disabled(isDeleting)
                                .accessibilityIdentifier("settings.deleteAccount")
                            }
                            .padding(16)
                        }

                        Color.clear.frame(height: 40)
                    }
                    .padding(16)
                }
            }
            .background(Look.canvas.ignoresSafeArea())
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

    private func settingsToggle(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(LaskoFont.button(16))
                    .foregroundColor(Look.ink)
                Text(subtitle)
                    .font(LaskoFont.caption(13))
                    .foregroundColor(Look.secondary)
            }
            Spacer()
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(Look.orange)
        }
        .padding(16)
    }
}

struct CommunityGuidelinesView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Community Guidelines", back: { dismiss() })

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("LASKO has zero tolerance for objectionable content and abusive users.")
                        .font(LaskoFont.button(15))
                        .foregroundColor(Look.ink)

                    Text("""
                    • Do not post spam, harassment, hate speech, or illegal content.
                    • Use Report on any post or comment to flag abuse — reported content is hidden for you immediately.
                    • Use Block User to stop seeing someone’s posts and comments.
                    • Manage blocks in Settings → Blocked Users.
                    • Violations may result in removal from the LASKO / Halo network.
                    """)
                        .font(LaskoFont.body(14))
                        .foregroundColor(Look.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 24)
                }
                .padding(20)
            }
        }
        .background(Look.canvas.ignoresSafeArea())
    }
}
