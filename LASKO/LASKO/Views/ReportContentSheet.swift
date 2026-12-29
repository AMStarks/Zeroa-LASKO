import SwiftUI

struct ReportContentSheet: View {
    let post: Post
    var contentKind: String = "Post"

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var laskoService: LASKOService
    @ObservedObject private var moderation = LASKOModerationStore.shared

    @State private var selectedReason: ReportReason = .spam
    @State private var details: String = ""
    @State private var isSubmitting = false
    @State private var showResultAlert = false
    @State private var resultTitle = ""
    @State private var resultMessage = ""
    @State private var didHideLocally = false

    enum ReportReason: String, CaseIterable, Identifiable {
        case spam = "Spam"
        case harassment = "Harassment or Abuse"
        case hateSpeech = "Hate Speech"
        case inappropriate = "Inappropriate Content"
        case other = "Other"

        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("LASKO has zero tolerance for objectionable content and abusive users. Reports are reviewed and may lead to removal from the network.")
                        .font(.system(size: 13))
                        .foregroundColor(Look.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Reason")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Look.ink)

                        ForEach(ReportReason.allCases) { reason in
                            Button {
                                selectedReason = reason
                            } label: {
                                HStack {
                                    Image(systemName: selectedReason == reason ? "largecircle.fill.circle" : "circle")
                                        .foregroundColor(Look.orange)
                                    Text(reason.rawValue)
                                        .foregroundColor(Look.ink)
                                    Spacer()
                                }
                                .padding(.vertical, 8)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                    .background(Look.wash)
                    .clipShape(RoundedRectangle(cornerRadius: Look.cardRadius, style: .continuous))

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Details (optional)")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Look.ink)
                        TextEditor(text: $details)
                            .frame(minHeight: 100)
                            .padding(8)
                            .background(Look.wash)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .foregroundColor(Look.ink)
                            .scrollContentBackground(.hidden)
                    }

                    FillButton(title: isSubmitting ? "Submitting…" : "Submit Report", enabled: !isSubmitting, isLoading: isSubmitting) {
                        submitReport()
                    }
                    .accessibilityIdentifier("report.submit")
                }
                .padding(20)
            }
            .background(Look.canvas.ignoresSafeArea())
            .navigationTitle("Report \(contentKind)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(Look.deep)
                }
            }
            .alert(resultTitle, isPresented: $showResultAlert) {
                Button("OK") { dismiss() }
            } message: {
                Text(resultMessage)
            }
        }
    }

    private func submitReport() {
        isSubmitting = true

        if !didHideLocally {
            moderation.hidePost(id: post.id)
            didHideLocally = true
        }

        let authorId = LASKOModerationStore.identity(for: post)
        let reporterName = laskoService.username
        let reporterAddress = laskoService.currentTLSAddress ?? "unknown"
        let notes = details.trimmingCharacters(in: .whitespacesAndNewlines)

        var messageLines = [
            "LASKO content report",
            "Content type: \(contentKind)",
            "Post ID: \(post.id)",
            "Author: \(authorId)",
            "Author display: \(post.author)",
            "Reason: \(selectedReason.rawValue)",
            "Reporter username: \(reporterName)",
            "Reporter TLS address: \(reporterAddress)"
        ]
        if !notes.isEmpty {
            messageLines.append("Notes: \(notes)")
        }
        messageLines.append("Content preview: \(String(post.content.prefix(280)))")

        Task {
            let result = await LASKOTicketService.submit(
                name: reporterName,
                email: "",
                topic: LASKOTicketService.Topic.reportContent,
                message: messageLines.joined(separator: "\n")
            )

            await MainActor.run {
                isSubmitting = false
                if result.ok {
                    resultTitle = "Report submitted"
                    var msg = "Thanks. This \(contentKind.lowercased()) is hidden on your device and our team will review it."
                    if let ref = result.reference {
                        msg += " Reference: \(ref)."
                    }
                    resultMessage = msg
                } else {
                    resultTitle = "Report saved locally"
                    resultMessage = "This \(contentKind.lowercased()) is hidden on your device. We could not reach the report server right now (\(result.errorMessage ?? "network error")), but your hide was kept. You can also email support@telestai.org."
                }
                showResultAlert = true
                NotificationCenter.default.post(
                    name: .laskoModerationToast,
                    object: nil,
                    userInfo: ["message": result.ok ? "Report submitted — content hidden" : "Content hidden locally"]
                )
            }
        }
    }
}
