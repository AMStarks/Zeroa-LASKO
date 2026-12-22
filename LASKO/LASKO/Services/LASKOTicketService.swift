import Foundation

/// Submits support / moderation tickets to the public Telestai ticket API.
/// Live endpoint accepts `{ name, email, category, message }` (and ignores unknown fields).
/// We also send `topic` for forward compatibility with the documented LASKO path.
enum LASKOTicketService {
    enum Topic {
        static let reportContent = "Report content or a user"
        static let accountDeletion = "Account deletion"
        /// Fallback category accepted by the live form when a custom topic is not in the enum.
        static let other = "Other"
    }

    struct SubmissionResult: Sendable {
        let ok: Bool
        let reference: String?
        let errorMessage: String?
    }

    private static let endpoints = [
        URL(string: "https://www.telestai.io/lasko/api/ticket")!,
        URL(string: "https://www.telestai.io/api/ticket")!
    ]

    /// Submit a ticket. Tries the LASKO-scoped path first, then the site-wide `/api/ticket`.
    static func submit(
        name: String,
        email: String,
        topic: String,
        message: String
    ) async -> SubmissionResult {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedMessage = message.trimmingCharacters(in: .whitespacesAndNewlines)

        // Live API validates `category` against a fixed list. Report uses that exact string;
        // account deletion is filed under Other with a clear Account deletion header.
        let category: String
        let bodyMessage: String
        if topic == Topic.reportContent {
            category = Topic.reportContent
            bodyMessage = trimmedMessage
        } else if topic == Topic.accountDeletion {
            category = Topic.other
            bodyMessage = "Account deletion\n\n\(trimmedMessage)"
        } else {
            category = Topic.other
            bodyMessage = "\(topic)\n\n\(trimmedMessage)"
        }

        let payload: [String: String] = [
            "name": trimmedName.isEmpty ? "LASKO User" : trimmedName,
            "email": trimmedEmail.isEmpty ? "support+lasko@telestai.org" : trimmedEmail,
            "topic": topic,
            "category": category,
            "subject": topic,
            "message": bodyMessage
        ]

        guard let json = try? JSONSerialization.data(withJSONObject: payload) else {
            return SubmissionResult(ok: false, reference: nil, errorMessage: "Could not encode ticket.")
        }

        var lastError: String = "Unable to reach ticket service."
        for url in endpoints {
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            request.httpBody = json
            request.timeoutInterval = 20

            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0

                // HTML 404 pages from the Next.js host — try the next endpoint.
                if status == 404 { continue }
                if let mime = (response as? HTTPURLResponse)?.mimeType, mime.contains("html"), status >= 400 {
                    continue
                }

                if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    let ok = (obj["ok"] as? Bool) ?? (200..<300).contains(status)
                    let ref = obj["ref"] as? String
                    let err = obj["error"] as? String
                    if ok {
                        return SubmissionResult(ok: true, reference: ref, errorMessage: nil)
                    }
                    lastError = err ?? "Ticket rejected (HTTP \(status))."
                    // Validation errors won't succeed on the alternate path either.
                    if status == 400 { break }
                    continue
                }

                if (200..<300).contains(status) {
                    return SubmissionResult(ok: true, reference: nil, errorMessage: nil)
                }
                lastError = "Ticket failed (HTTP \(status))."
            } catch {
                lastError = error.localizedDescription
            }
        }

        return SubmissionResult(ok: false, reference: nil, errorMessage: lastError)
    }
}
