import SwiftUI

/// Ellipsis action menu for posts and comments: Report + Block.
struct ContentModerationMenu: View {
    let post: Post
    var contentKind: String = "Post"

    @EnvironmentObject private var laskoService: LASKOService
    @ObservedObject private var moderation = LASKOModerationStore.shared

    @State private var showReportSheet = false
    @State private var showBlockConfirm = false
    @State private var showBlockResult = false
    @State private var blockResultMessage = ""

    var body: some View {
        Menu {
            Button {
                showReportSheet = true
            } label: {
                Label("Report \(contentKind)", systemImage: "flag")
            }

            Button(role: .destructive) {
                showBlockConfirm = true
            } label: {
                Label("Block User", systemImage: "person.slash")
            }

            Button {
                UIPasteboard.general.string = post.id
            } label: {
                Label("Copy ID", systemImage: "doc.on.doc")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(LASKDesignSystem.Colors.textSecondary)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .sheet(isPresented: $showReportSheet) {
            ReportContentSheet(post: post, contentKind: contentKind)
                .environmentObject(laskoService)
        }
        .alert("Block this user?", isPresented: $showBlockConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Block", role: .destructive) {
                blockUser()
            }
        } message: {
            Text("You will no longer see their posts or comments. You can unblock them later in Settings → Blocked Users.")
        }
        .alert("User blocked", isPresented: $showBlockResult) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(blockResultMessage)
        }
    }

    private func blockUser() {
        let identity = LASKOModerationStore.identity(for: post)
        moderation.blockUser(identity: identity)
        // Also hide this specific piece of content immediately.
        moderation.hidePost(id: post.id)

        blockResultMessage = "You will no longer see posts or comments from this user."
        showBlockResult = true

        // Optional notify — local block already applied.
        let reporter = laskoService.username
        let address = laskoService.currentTLSAddress ?? "unknown"
        Task {
            _ = await LASKOTicketService.submit(
                name: reporter,
                email: "lasko-blocks+\(address.prefix(12))@telestai.org",
                topic: LASKOTicketService.Topic.reportContent,
                message: [
                    "LASKO user block (local + notify)",
                    "Blocked identity: \(identity)",
                    "From content ID: \(post.id)",
                    "Reporter: \(reporter)",
                    "Reporter TLS: \(address)"
                ].joined(separator: "\n")
            )
        }

        NotificationCenter.default.post(
            name: .laskoModerationToast,
            object: nil,
            userInfo: ["message": "User blocked"]
        )
    }
}
