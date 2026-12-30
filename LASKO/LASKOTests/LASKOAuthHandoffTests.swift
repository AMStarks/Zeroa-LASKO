import XCTest
@testable import LASKO

final class LASKOAuthHandoffTests: XCTestCase {
    func testAllowedCallback() {
        XCTAssertTrue(LASKOAuthValidation.isAllowedCallback("lasko://auth/callback"))
        XCTAssertFalse(LASKOAuthValidation.isAllowedCallback("https://evil.example/callback"))
        XCTAssertFalse(LASKOAuthValidation.isAllowedCallback("lasko://auth/other"))
        XCTAssertFalse(LASKOAuthValidation.isAllowedCallback("zeroa://auth/callback"))
    }

    func testMakeAndParseRequestRoundTrip() {
        let nonce = "nonce-abc"
        let issued: TimeInterval = 1_700_000_000
        let payload = LASKOAuthValidation.makeRequestPayload(
            appId: "com.tls.LASKO",
            nonce: nonce,
            issuedAt: issued
        )
        XCTAssertEqual(payload["callbackURL"] as? String, "lasko://auth/callback")
        XCTAssertEqual(payload["appId"] as? String, "com.tls.LASKO")
        XCTAssertEqual(payload["nonce"] as? String, nonce)
        XCTAssertEqual(payload["expiresAt"] as? TimeInterval, issued + 300)

        let parsed = LASKOAuthValidation.parseRequest(payload, now: issued + 10)
        XCTAssertEqual(parsed?.appId, "com.tls.LASKO")
        XCTAssertEqual(parsed?.nonce, nonce)
        XCTAssertEqual(parsed?.permissions, ["post", "read"])
    }

    func testExpiredRequestRejected() {
        let issued: TimeInterval = 1_700_000_000
        let payload = LASKOAuthValidation.makeRequestPayload(
            appId: "com.tls.LASKO",
            nonce: "n",
            issuedAt: issued
        )
        XCTAssertNil(LASKOAuthValidation.parseRequest(payload, now: issued + 301))
    }

    func testParseValidResponse() {
        let now: Int64 = 1_700_000_000
        let data: [String: Any] = [
            "tlsAddress": "tLsDemoScreenshotAddress0001abcdefgh",
            "sessionToken": "session_abc",
            "signature": "base64sig==",
            "timestamp": now,
            "expiresAt": now + 3600,
            "permissions": ["post", "read"]
        ]
        switch LASKOAuthValidation.parseResponse(data, now: now) {
        case .success(let session):
            XCTAssertEqual(session.sessionToken, "session_abc")
            XCTAssertEqual(
                LASKOAuthValidation.authMessage(tlsAddress: session.tlsAddress, sessionToken: session.sessionToken),
                "LASKO_AUTH:\(session.tlsAddress):session_abc"
            )
        case .failure(let error):
            XCTFail("expected success, got \(error)")
        }
    }

    func testExpiredAndInvalidResponses() {
        let now: Int64 = 1_700_000_000
        let expired: [String: Any] = [
            "tlsAddress": "tLsDemoScreenshotAddress0001abcdefgh",
            "sessionToken": "session_abc",
            "signature": "sig",
            "timestamp": now - 10,
            "expiresAt": now - 1,
            "permissions": ["post"]
        ]
        if case .failure(.expired) = LASKOAuthValidation.parseResponse(expired, now: now) {
            // ok
        } else {
            XCTFail("expected expired")
        }

        let badAddr: [String: Any] = [
            "tlsAddress": "short",
            "sessionToken": "session_abc",
            "signature": "sig",
            "timestamp": now,
            "expiresAt": now + 10,
            "permissions": ["post"]
        ]
        if case .failure(.invalidAddress) = LASKOAuthValidation.parseResponse(badAddr, now: now) {
            // ok
        } else {
            XCTFail("expected invalidAddress")
        }
    }

    func testCallbackStatusParsing() {
        let approved = URL(string: "lasko://auth/callback?status=approved")!
        let declined = URL(string: "lasko://auth/callback?status=declined")!
        XCTAssertEqual(LASKOAuthValidation.callbackStatus(from: approved), "approved")
        XCTAssertEqual(LASKOAuthValidation.callbackStatus(from: declined), "declined")
        XCTAssertNil(LASKOAuthValidation.callbackStatus(from: URL(string: "https://example.com")!))
    }
}
