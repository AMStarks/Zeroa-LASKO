import Foundation

/// Submits support / moderation tickets to the live Telestai ticket API.
/// Endpoint: `POST https://www.telestai.io/api/ticket`
/// Payload: `{ name, email, category, topic, message, source: "app" }`
enum LASKOTicketService {
    enum Topic {
        static let reportContent = "Report content or a user"
        /// Shown as the ticket topic; category uses `privacyDeletion`.
        static let accountDeletion = "Delete Account"
    }

    enum Category {
        static let reportContent = "Report content or a user"
        static let privacyDeletion = "Privacy or data deletion"
        static let other = "Other"
    }

    struct SubmissionResult: Sendable {
        let ok: Bool
        let reference: String?
        let errorMessage: String?
    }

    private static let endpoint = URL(string: "https://www.telestai.io/api/ticket")!
    private static let defaultEmail = "noreply@telestai.io"

    /// Submit a ticket to the live Telestai support form API.
    static func submit(
        name: String,
        email: String,
        topic: String,
        message: String
    ) async -> SubmissionResult {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedMessage = message.trimmingCharacters(in: .whitespacesAndNewlines)

        let category: String
        if topic == Topic.reportContent || topic == Category.reportContent {
            category = Category.reportContent
        } else if topic == Topic.accountDeletion {
            category = Category.privacyDeletion
        } else {
            category = Category.other
        }

        let payload: [String: String] = [
            "name": trimmedName.isEmpty ? "LASKO User" : trimmedName,
            "email": trimmedEmail.isEmpty ? defaultEmail : trimmedEmail,
            "topic": topic,
            "category": category,
            "message": trimmedMessage,
            "source": "app"
        ]

        guard let json = try? JSONSerialization.data(withJSONObject: payload) else {
            return SubmissionResult(ok: false, reference: nil, errorMessage: "Could not encode ticket.")
        }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = json
        request.timeoutInterval = 20

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0

            if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                let ok = (obj["ok"] as? Bool) ?? (200..<300).contains(status)
                let ref = obj["ref"] as? String
                let err = obj["error"] as? String
                if ok {
                    return SubmissionResult(ok: true, reference: ref, errorMessage: nil)
                }
                return SubmissionResult(
                    ok: false,
                    reference: nil,
                    errorMessage: err ?? "Ticket rejected (HTTP \(status))."
                )
            }

            if (200..<300).contains(status) {
                return SubmissionResult(ok: true, reference: nil, errorMessage: nil)
            }
            return SubmissionResult(ok: false, reference: nil, errorMessage: "Ticket failed (HTTP \(status)).")
        } catch {
            return SubmissionResult(ok: false, reference: nil, errorMessage: error.localizedDescription)
        }
    }
}
