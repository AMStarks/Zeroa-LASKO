import SwiftUI

struct CommentsView: View {
    let postId: String
    let sequentialCode: String?
    @EnvironmentObject var laskoService: LASKOService
    @ObservedObject private var moderation = LASKOModerationStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var replyText: String = ""
    @State private var isPosting: Bool = false
    @State private var error: String?
    @State private var replyingToComment: Post? = nil
    @State private var selectedPostID: String? = nil
    @State private var showSuccessMessage: Bool = false
    @State private var expandedComments: Set<String> = [] // Track which comments are expanded
    @State private var commentHistory: [Post] = [] // Track navigation history for promoted comments
    @State private var promotedComment: Post? = nil // Track which comment is promoted to top
    
    private func formatTimestamp(_ date: Date) -> String {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return f.localizedString(for: date, relativeTo: Date())
    }

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Post", back: {
                if promotedComment != nil {
                    if !commentHistory.isEmpty {
                        promotedComment = commentHistory.removeLast()
                    } else {
                        dismiss()
                    }
                } else {
                    dismiss()
                }
            })

            ScrollView {
                LazyVStack(spacing: 12) {
                    // Original post or promoted comment at the top
                    if let promoted = promotedComment, moderation.shouldShow(promoted) {
                        // Show promoted comment as the main post
                        VStack(alignment: .leading, spacing: 12) {
                            // Removed redundant "Back to post" button - navigation bar handles this
                            Spacer()
                            
                            // Promoted comment as main post
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text(laskoService.getDisplayName(for: promoted.author))
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(Look.ink)
                                    Spacer()
                                    Text(formatTimestamp(promoted.timestamp))
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(Look.secondary)
                                }
                                
                                Text(promoted.content)
                                    .font(.system(size: 14, weight: .regular))
                                    .foregroundColor(Look.ink)
                                    .multilineTextAlignment(.leading)
                                
                                // Action buttons for promoted comment (ensure full set of icons)
                                HStack(spacing: 12) {
                                    // Reply
                                    Button(action: {
                                        replyingToComment = promoted
                                    }) {
                                        HStack(spacing: 4) {
                                            Image(systemName: "arrowshape.turn.up.left")
                                                .font(.system(size: 12))
                                            Text("Reply")
                                                .font(.system(size: 12, weight: .medium))
                                        }
                                        .foregroundColor(Look.secondary)
                                    }
                                    .buttonStyle(PlainButtonStyle())

                                    // Broadcast
                                    Button(action: {}) {
                                        HStack(spacing: 4) {
                                            Image(systemName: "megaphone")
                                                .font(.system(size: 12))
                                                .foregroundColor(Look.secondary)
                                            Text("0")
                                                .font(.system(size: 12, weight: .medium))
                                                .foregroundColor(Look.secondary)
                                        }
                                    }
                                    .buttonStyle(PlainButtonStyle())

                                    // Fire
                                    Button(action: {}) {
                                        HStack(spacing: 4) {
                                            Image(systemName: "flame")
                                                .font(.system(size: 12))
                                                .foregroundColor(Look.secondary)
                                            Text("0")
                                                .font(.system(size: 12, weight: .medium))
                                                .foregroundColor(Look.secondary)
                                        }
                                    }
                                    .buttonStyle(PlainButtonStyle())

                                    // TLS
                                    TelestaiRewardActionButton()
                                        .scaleEffect(0.8)

                                    Spacer()

                                    ContentModerationMenu(post: promoted, contentKind: "Comment")
                                        .environmentObject(laskoService)
                                }
                            }
                            .padding(16)
                            .background(Look.wash)
                            .clipShape(RoundedRectangle(cornerRadius: Look.cardRadius, style: .continuous))
                        }
                    } else if let originalPost = laskoService.posts.first(where: { $0.id == postId }),
                              moderation.shouldShow(originalPost) {
                        OriginalPostCard(post: originalPost)
                            .padding(.vertical, 4)
                    }
                    
                    // Success/Error messages
                    if showSuccessMessage {
                        Text("Comment posted successfully!")
                            .foregroundColor(.green)
                            .padding()
                            .onAppear {
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                                    showSuccessMessage = false
                                }
                            }
                    }
                    
                    if let error = error {
                        Text(error)
                            .foregroundColor(.red)
                            .padding()
                    }
                    
                    if let code = sequentialCode, let replies = laskoService.repliesByCode[code], !replies.isEmpty {
                        if let promoted = promotedComment {
                            // Show replies to the promoted comment as top-level comments
                            // Ensure chronological ordering (oldest first like the post view)
                            // Enforce chronological ordering strictly (oldest first)
                            let promotedReplies = moderation.visibleReplies(
                                from: (laskoService.repliesByCode[promoted.id] ?? []).sorted { $0.timestamp < $1.timestamp }
                            )
                            
                            if !promotedReplies.isEmpty {
                                // Add gap between top post and first comment
                                Rectangle()
                                    .fill(Color.clear)
                                    .frame(height: 16)
                                
                                ForEach(Array(promotedReplies.enumerated()), id: \.element.id) { index, reply in
                                    CommentRow(
                                        comment: reply,
                                        all: promotedReplies,
                                        depth: 0, // Always top-level when promoted
                                        postId: postId,
                                        replyingToComment: $replyingToComment,
                                        selectedPostID: $selectedPostID,
                                        expandedComments: $expandedComments,
                                        promotedComment: $promotedComment,
                                        commentHistory: $commentHistory
                                    )
                                    .environmentObject(laskoService)
                                    
                                    // Add spacer gap between comments (except after the last one)
                                    if index < promotedReplies.count - 1 {
                                        Rectangle()
                                            .fill(Color.clear)
                                            .frame(height: 8)
                                    }
                                }
                            } else {
                                Text("No replies to this comment yet.")
                                    .foregroundColor(Look.secondary)
                                    .padding()
                            }
                        } else {
                            // Show original post's top-level comments
                            Text("Thread")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(Look.ink)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 16)
                                .padding(.top, 8)

                            let topLevel = moderation.visibleReplies(from: replies.filter { reply in
                                let parentCode = reply.parentCode ?? ""
                                return parentCode.isEmpty || parentCode == code
                            }.sorted { $0.timestamp < $1.timestamp })
                            
                            if !topLevel.isEmpty {
                                ForEach(Array(topLevel.enumerated()), id: \.element.id) { index, reply in
                                    CommentRow(
                                        comment: reply, 
                                        all: replies, 
                                        depth: 0,
                                        postId: postId,
                                        replyingToComment: $replyingToComment,
                                        selectedPostID: $selectedPostID,
                                        expandedComments: $expandedComments,
                                        promotedComment: $promotedComment,
                                        commentHistory: $commentHistory
                                    )
                                    .environmentObject(laskoService)
                                    
                                    if index < topLevel.count - 1 {
                                        Rectangle()
                                            .fill(Color.clear)
                                            .frame(height: 4)
                                    }
                                }
                            }
                        }
                    } else {
                        Text("No replies yet.")
                            .foregroundColor(Look.secondary)
                            .padding()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Look.canvas)

            // Composer at bottom
            VStack(spacing: 8) {
                if let replyingTo = replyingToComment {
                    HStack {
                        Text("Replying to \(laskoService.getDisplayName(for: replyingTo.author))")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(Look.deep)
                        Spacer()
                        Button("Cancel") {
                            replyingToComment = nil
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Look.secondary)
                    }
                    .padding(.horizontal, 16)
                }
                
                HStack(spacing: 8) {
                    TextField(replyingToComment != nil ? "Write a reply…" : "Reply", text: $replyText)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Look.wash)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    
                    Button(isPosting ? "…" : "Send") {
                        Task { await postReply() }
                    }
                    .disabled(isPosting || replyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Look.orange)
                    .accessibilityIdentifier("thread.send")
                }
                .padding(.horizontal, 16)
            }
            .padding(.vertical, 12)
            .background(Look.canvas)
            .overlay(alignment: .top) {
                Rectangle().fill(Color.black.opacity(0.06)).frame(height: 1)
            }
        }
        .background(Look.canvas.ignoresSafeArea())
        .onAppear {
            if let code = sequentialCode {
                Task { await laskoService.fetchComments(forSequentialCode: code) }
            }
            if let originalPost = laskoService.posts.first(where: { $0.id == postId }) {
                commentHistory = [originalPost]
            }
        }
        .navigationBarHidden(true)
    }

    private func postReply() async {
        guard !isPosting else { return }
        isPosting = true
        defer { isPosting = false }
        
        print("🔍 CommentsView: Starting to post reply")
        print("🔍 CommentsView: Reply text: '\(replyText)'")
        print("🔍 CommentsView: Replying to comment: \(replyingToComment?.id ?? "main post")")
        
        if let replyingTo = replyingToComment {
            // Reply to a specific comment
            print("🔍 CommentsView: Posting reply to comment \(replyingTo.id)")
            let ok = await laskoService.createComment(content: replyText, parentSequentialCode: replyingTo.id)
            if ok { 
                print("✅ CommentsView: Reply posted successfully")
                await laskoService.fetchComments(forSequentialCode: sequentialCode ?? "")
                replyText = ""
                replyingToComment = nil
                error = nil
                showSuccessMessage = true
            } else { 
                print("❌ CommentsView: Failed to post reply")
                error = "Failed to post reply" 
            }
        } else if let code = sequentialCode {
            // Reply to the main post
            print("🔍 CommentsView: Posting reply to main post \(code)")
            let ok = await laskoService.createComment(content: replyText, parentSequentialCode: code)
            if ok { 
                print("✅ CommentsView: Reply posted successfully")
                await laskoService.fetchComments(forSequentialCode: code)
                replyText = ""
                error = nil
                showSuccessMessage = true
            } else { 
                print("❌ CommentsView: Failed to post reply")
                error = "Failed to post reply" 
            }
        }
    }
}

struct OriginalPostCard: View {
    let post: Post
    @EnvironmentObject var laskoService: LASKOService
    @State private var isLiked: Bool = false
    @State private var isAnnounced: Bool = false
    @State private var likesCount: Int = 0
    @State private var broadcastCount: Int = 0
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Post header
            HStack {
                Text(laskoService.getDisplayName(for: post.author))
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Look.ink)
                Spacer()
                Text(formatTimestamp(post.timestamp))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(Look.secondary)
            }
            
            // Post content
            Text(post.content)
                .font(.system(size: 14, weight: .regular))
                .foregroundColor(Look.ink)
                .multilineTextAlignment(.leading)
            
            // Action bar with functionality
            HStack(spacing: 16) {
                // Comment button (non-functional in this view)
                HStack(spacing: 4) {
                    Image(systemName: "message")
                        .font(.system(size: 14))
                        .foregroundColor(Look.secondary)
                    Text("\(post.replies)")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Look.secondary)
                }
                
                // Broadcast button
                Button(action: { 
                    isAnnounced.toggle()
                    if isAnnounced {
                        broadcastCount += 1
                    } else {
                        broadcastCount = max(0, broadcastCount - 1)
                    }
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "megaphone")
                            .font(.system(size: 14))
                            .foregroundColor(isAnnounced ? .green : Look.secondary)
                        Text("\(broadcastCount)")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(isAnnounced ? .green : Look.secondary)
                    }
                }
                .buttonStyle(PlainButtonStyle())
                
                // Fire/like button
                Button(action: {
                    isLiked.toggle()
                    likesCount += isLiked ? 1 : -1
                    Task { await laskoService.likePost(post) }
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: isLiked ? "flame.fill" : "flame")
                            .font(.system(size: 14))
                            .foregroundColor(isLiked ? .red : Look.secondary)
                        Text("\(likesCount)")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(isLiked ? .red : Look.secondary)
                    }
                }
                .buttonStyle(PlainButtonStyle())
                
                // TLS button - using the proper component
                TelestaiRewardActionButton()
                
                Spacer()
                
                ContentModerationMenu(post: post, contentKind: "Post")
                    .environmentObject(laskoService)
            }
        }
        .padding(16)
        .background(Look.wash)
        .clipShape(RoundedRectangle(cornerRadius: Look.cardRadius, style: .continuous))
        .onAppear {
            likesCount = post.likes
        }
    }
    
    private func formatTimestamp(_ date: Date) -> String {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return f.localizedString(for: date, relativeTo: Date())
    }
}

struct CommentRow: View {
    let comment: Post
    let all: [Post]
    let depth: Int
    let postId: String
    @Binding var replyingToComment: Post?
    @Binding var selectedPostID: String?
    @Binding var expandedComments: Set<String>
    @Binding var promotedComment: Post?
    @Binding var commentHistory: [Post]
    @EnvironmentObject var laskoService: LASKOService
    @State private var isLiked: Bool = false
    @State private var isAnnounced: Bool = false
    @State private var likesCount: Int = 0
    @State private var broadcastCount: Int = 0
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                // Vertical connection line for nested comments
                if depth > 0 {
                    Rectangle()
                        .fill(Look.orange.opacity(0.6))
                        .frame(width: 2)
                        .padding(.leading, CGFloat((depth - 1) * 16) + 8)
                        .offset(x: -8)
                }

                VStack(alignment: .leading, spacing: 8) {
                    // Comment header with username and timestamp
                    HStack {
                        Text(laskoService.getDisplayName(for: comment.author))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Look.ink)
                        Spacer()
                        Text(formatTimestamp(comment.timestamp))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(Look.secondary)
                    }
                    
                    // Comment content
                    Text(comment.content)
                        .font(.system(size: 14, weight: .regular))
                        .foregroundColor(Look.ink)
                        .multilineTextAlignment(.leading)
                    
                    // Action buttons with functionality
                    HStack(spacing: 12) {
                        // Reply button
                        Button(action: {
                            replyingToComment = comment
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: "arrowshape.turn.up.left")
                                    .font(.system(size: 12))
                                Text("Reply")
                                    .font(.system(size: 12, weight: .medium))
                            }
                            .foregroundColor(Look.secondary)
                        }
                        .buttonStyle(PlainButtonStyle())
                        
                        // Broadcast button
                        Button(action: { 
                            isAnnounced.toggle()
                            if isAnnounced {
                                broadcastCount += 1
                            } else {
                                broadcastCount = max(0, broadcastCount - 1)
                            }
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: "megaphone")
                                    .font(.system(size: 12))
                                    .foregroundColor(isAnnounced ? .green : Look.secondary)
                                Text("\(broadcastCount)")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(isAnnounced ? .green : Look.secondary)
                            }
                        }
                        .buttonStyle(PlainButtonStyle())
                        
                        // Fire/like button
                        Button(action: {
                            isLiked.toggle()
                            likesCount += isLiked ? 1 : -1
                            Task { await laskoService.likePost(comment) }
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: isLiked ? "flame.fill" : "flame")
                                    .font(.system(size: 12))
                                    .foregroundColor(isLiked ? .red : Look.secondary)
                                Text("\(likesCount)")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(isLiked ? .red : Look.secondary)
                            }
                        }
                        .buttonStyle(PlainButtonStyle())
                        
                        // TLS button - using the proper component
                        TelestaiRewardActionButton()
                            .scaleEffect(0.8) // Make it smaller for comments
                        
                        // See more button for nested comments (only show if there are children and depth < 5)
                        let childrenCount = (laskoService.repliesByCode[comment.id] ?? []).count
                        if childrenCount > 0 && depth < 5 {
                            Button(action: {
                                withAnimation(.easeInOut(duration: 0.3)) {
                                    // Add current promoted comment to history before promoting new one
                                    if let currentPromoted = promotedComment {
                                        commentHistory.append(currentPromoted)
                                    } else {
                                        // We're promoting from the original post, add it to history
                                        if let originalPost = laskoService.posts.first(where: { $0.id == postId }) {
                                            commentHistory.append(originalPost)
                                        }
                                    }
                                    promotedComment = comment
                                }
                            }) {
                                HStack(spacing: 4) {
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 10))
                                    Text("see \(childrenCount) more")
                                        .font(.system(size: 11, weight: .medium))
                                }
                                .foregroundColor(Look.orange)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        
                        Spacer()
                        
                        ContentModerationMenu(post: comment, contentKind: "Comment")
                            .environmentObject(laskoService)
                    }
                }
            }
            .padding(.leading, CGFloat(depth * 16))
            .padding(16)
            .background(Look.wash)

            // No longer showing children inline - they'll be shown when comment is promoted
        }
        .onAppear {
            likesCount = comment.likes
        }
    }
    
    private func formatTimestamp(_ date: Date) -> String {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return f.localizedString(for: date, relativeTo: Date())
    }
    

}
