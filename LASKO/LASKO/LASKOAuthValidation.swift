import Foundation

/// Pure helpers for LASKO ↔ Zeroa auth request/response validation (unit-testable).
enum LASKOAuthValidation {
    static let allowedCallback = "lasko://auth/callback"
    static let defaultAppId = "com.tls.LASKO"
    static let requestTTLSeconds: TimeInterval = 300
    static let zeroaURLScheme = "zeroa://auth/request"
    static let zeroaAppStoreURL = "https://apps.apple.com/app/id6799855792"

    static func isAllowedCallback(_ urlString: String) -> Bool {
        guard let url = URL(string: urlString) else { return false }
        return url.scheme?.lowercased() == "lasko"
            && url.host?.lowercased() == "auth"
            && url.path == "/callback"
    }

    /// Builds the App Group payload LASKO writes before opening Zeroa.
    static func makeRequestPayload(
        appName: String = "LASKO",
        appId: String,
        permissions: [String] = ["post", "read"],
        callbackURL: String = allowedCallback,
        username: String? = nil,
        nonce: String,
        issuedAt: TimeInterval,
        ttl: TimeInterval = requestTTLSeconds
    ) -> [String: Any] {
        var data: [String: Any] = [
            "appName": appName,
            "appId": appId,
            "permissions": permissions,
            "callbackURL": callbackURL,
            "timestamp": issuedAt,
            "nonce": nonce,
            "expiresAt": issuedAt + ttl
        ]
        if let username { data["username"] = username }
        return data
    }

    static func parseRequest(
        _ data: [String: Any],
        now: TimeInterval = Date().timeIntervalSince1970
    ) -> LASKOAuthRequest? {
        guard let appName = data["appName"] as? String,
              let appId = data["appId"] as? String,
              let permissions = data["permissions"] as? [String],
              let callbackURL = data["callbackURL"] as? String else {
            return nil
        }
        guard isAllowedCallback(callbackURL) else { return nil }
        if let exp = data["expiresAt"] as? Double, now > exp { return nil }
        return LASKOAuthRequest(
            appName: appName,
            appId: appId,
            permissions: permissions,
            callbackURL: callbackURL,
            username: data["username"] as? String,
            nonce: data["nonce"] as? String
        )
    }

    enum ResponseError: Error, Equatable {
        case missingFields
        case expired
        case invalidAddress
        case invalidSignature
        case invalidSessionToken
    }

    static func parseResponse(
        _ data: [String: Any],
        now: Int64 = Int64(Date().timeIntervalSince1970)
    ) -> Result<LASKOAuthSession, ResponseError> {
        guard let tlsAddress = data["tlsAddress"] as? String,
              let sessionToken = data["sessionToken"] as? String,
              let signature = data["signature"] as? String,
              let timestamp = int64(data["timestamp"]),
              let expiresAt = int64(data["expiresAt"]),
              let permissions = data["permissions"] as? [String] else {
            return .failure(.missingFields)
        }
        if now > expiresAt { return .failure(.expired) }
        if !isPlausibleTLSAddress(tlsAddress) { return .failure(.invalidAddress) }
        if signature.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .failure(.invalidSignature)
        }
        if sessionToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .failure(.invalidSessionToken)
        }
        return .success(
            LASKOAuthSession(
                tlsAddress: tlsAddress,
                sessionToken: sessionToken,
                signature: signature,
                timestamp: timestamp,
                expiresAt: expiresAt,
                permissions: permissions
            )
        )
    }

    /// Expected Zeroa signed message format.
    static func authMessage(tlsAddress: String, sessionToken: String) -> String {
        "LASKO_AUTH:\(tlsAddress):\(sessionToken)"
    }

    static func isPlausibleTLSAddress(_ address: String) -> Bool {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        // Telestai transparent addresses typically start with tL / t1; allow demo/screenshot prefixes too.
        guard trimmed.count >= 20 else { return false }
        let lower = trimmed.lowercased()
        return lower.hasPrefix("tl") || lower.hasPrefix("t1") || lower.hasPrefix("tls")
    }

    static func callbackStatus(from url: URL) -> String? {
        guard isAllowedCallback(url.absoluteString.components(separatedBy: "?").first ?? url.absoluteString)
                || (url.scheme?.lowercased() == "lasko"
                    && url.host?.lowercased() == "auth"
                    && url.path.lowercased().contains("callback")) else {
            return nil
        }
        return URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first(where: { $0.name == "status" })?
            .value?
            .lowercased()
    }

    private static func int64(_ value: Any?) -> Int64? {
        if let v = value as? Int64 { return v }
        if let v = value as? Int { return Int64(v) }
        if let v = value as? Double { return Int64(v) }
        if let v = value as? String { return Int64(v) }
        return nil
    }
}
