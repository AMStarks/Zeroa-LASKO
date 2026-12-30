import Foundation

class AppGroupsService {
    static let shared = AppGroupsService()
    
    // App Group identifier - both apps will use this
    private let appGroupIdentifier = "group.com.tls.zeroa-lasko"
    let sharedDefaults: UserDefaults?
    
    init() {
        sharedDefaults = UserDefaults(suiteName: appGroupIdentifier)
        print("🔧 LASKO: AppGroupsService initialized with group: \(appGroupIdentifier)")
        
        // Debug: Check if App Groups container is accessible
        if let defaults = sharedDefaults {
            print("✅ LASKO: App Groups container accessible")
            // Test write/read
            defaults.set("test_from_lasko", forKey: "test_key_lasko")
            if let testValue = defaults.string(forKey: "test_key_lasko") {
                print("✅ LASKO: App Groups read/write test successful")
                defaults.removeObject(forKey: "test_key_lasko")
            } else {
                print("❌ LASKO: App Groups read/write test failed")
            }
            
            // Debug: List all existing keys
            let allKeys = defaults.dictionaryRepresentation().keys
            print("🔍 LASKO: Existing keys in App Groups: \(Array(allKeys))")
        } else {
            print("❌ LASKO: App Groups container not accessible")
            print("🔍 LASKO: This might be due to:")
            print("  - App Groups not configured in entitlements")
            print("  - Provisioning profile doesn't include App Groups")
            print("  - App Groups identifier mismatch")
        }
    }
    
    // MARK: - Shared Addresses
    func getTLSAddress() -> String? {
        sharedDefaults?.synchronize()
        return sharedDefaults?.string(forKey: "tls_wallet_address")
    }

    // MARK: - LASKO Authentication Request
    
    func storeLASKOAuthRequest(_ request: LASKOAuthRequest) {
        let nonce = UUID().uuidString
        let issuedAt = Date().timeIntervalSince1970
        let requestData = LASKOAuthValidation.makeRequestPayload(
            appName: request.appName,
            appId: request.appId,
            permissions: request.permissions,
            callbackURL: request.callbackURL,
            username: request.username,
            nonce: nonce,
            issuedAt: issuedAt
        )
        
        // Write to App Groups (write full dict first, then nonce/timestamp)
        if let defaults = sharedDefaults {
            defaults.set(requestData, forKey: "lasko_auth_request")
            defaults.synchronize()
            defaults.set(nonce, forKey: "lasko_auth_request_nonce")
            defaults.set(issuedAt, forKey: "lasko_auth_request_timestamp")
            defaults.synchronize()
            print("📤 LASKO: Auth request stored in App Groups for: \(request.appName)")
            
            // Debug: Verify storage
            if let storedData = defaults.dictionary(forKey: "lasko_auth_request") {
                print("✅ LASKO: Auth request verified in App Groups: \(storedData)")
            } else {
                print("❌ LASKO: Auth request not found in App Groups after storage")
            }
        } else {
            print("❌ LASKO: Cannot store auth request - App Groups not accessible")
        }
        
        // No file fallback in headless mode
    }
    
    func getLASKOAuthRequest() -> LASKOAuthRequest? {
        print("🔍 LASKO: Attempting to retrieve LASKO auth request from App Groups...")
        
        // Debug: List all keys in App Groups
        if let defaults = sharedDefaults {
            let allKeys = defaults.dictionaryRepresentation().keys
            print("🔍 LASKO: All keys in App Groups: \(Array(allKeys))")
            
            for key in allKeys {
                if let value = defaults.object(forKey: key) {
                    print("📊 LASKO: Key '\(key)' = \(value)")
                }
            }
        }
        
        // First try App Groups
        if let defaults = sharedDefaults {
            defaults.synchronize()
        }
        if let requestData = sharedDefaults?.dictionary(forKey: "lasko_auth_request") {
            print("📦 LASKO: Found request data in App Groups: \(requestData)")
            guard let request = LASKOAuthValidation.parseRequest(requestData) else {
                if let exp = requestData["expiresAt"] as? Double,
                   Date().timeIntervalSince1970 > exp {
                    print("❌ LASKO: LASKO auth request expired")
                    clearAuthRequest()
                } else {
                    print("❌ LASKO: Invalid LASKO auth request data from App Groups")
                }
                return nil
            }
            print("📥 LASKO: Retrieved LASKO auth request from App Groups: \(request.appName)")
            return request
        }
        
        print("❌ LASKO: No LASKO auth request found in App Groups")
        return nil
    }
    
    // MARK: - LASKO Authentication Response
    
    func storeLASKOAuthResponse(_ session: LASKOAuthSession) {
        let responseData: [String: Any] = [
            "tlsAddress": session.tlsAddress,
            "sessionToken": session.sessionToken,
            "signature": session.signature,
            "timestamp": session.timestamp,
            "expiresAt": session.expiresAt,
            "permissions": session.permissions,
            "responseTimestamp": Date().timeIntervalSince1970
        ]
        
        // Write to App Groups
        if let defaults = sharedDefaults {
            defaults.set(responseData, forKey: "lasko_auth_response")
            defaults.synchronize()
            print("📤 LASKO: Auth response stored in App Groups for: \(session.tlsAddress)")
            
            // Debug: Check all keys in App Groups container after storing
            let allKeys = defaults.dictionaryRepresentation().keys
            print("🔍 LASKO: All keys in App Groups container after storing response: \(allKeys)")
            
            for key in allKeys {
                if let value = defaults.object(forKey: key) {
                    print("📊 LASKO: Key '\(key)' = \(value)")
                }
            }
        } else {
            print("❌ LASKO: Cannot store auth response - App Groups not accessible")
        }
        
        // No file fallback in headless mode
    }
    
    func getLASKOAuthResponse() -> LASKOAuthSession? {
        // First try App Groups
        if let defaults = sharedDefaults { defaults.synchronize() }
        if let responseData = sharedDefaults?.dictionary(forKey: "lasko_auth_response") {
            switch LASKOAuthValidation.parseResponse(responseData) {
            case .success(let session):
                print("📥 LASKO: Retrieved LASKO auth response from App Groups for: \(session.tlsAddress.redactedAddress())")
                return session
            case .failure(.expired):
                print("❌ LASKO: LASKO auth response expired - clearing")
                clearAuthResponse()
                return nil
            case .failure(let error):
                print("❌ LASKO: Invalid LASKO auth response (\(error))")
                return nil
            }
        }
        
        return nil
    }
    
    // MARK: - Cleanup
    
    func clearAuthRequest() {
        sharedDefaults?.removeObject(forKey: "lasko_auth_request")
        sharedDefaults?.removeObject(forKey: "lasko_auth_request_nonce")
        sharedDefaults?.removeObject(forKey: "lasko_auth_request_timestamp")
        sharedDefaults?.synchronize()
        print("🧹 LASKO: Cleared LASKO auth request")
    }
    
    func clearAuthResponse() {
        sharedDefaults?.removeObject(forKey: "lasko_auth_response")
        print("🧹 LASKO: Cleared LASKO auth response")
    }
    
    func clearAll() {
        clearAuthRequest()
        clearAuthResponse()
        print("🧹 LASKO: Cleared all App Groups data")
    }

    /// Clears LASKO session material from the shared App Group without wiping Zeroa wallet keys.
    func clearLASKOSessionData() {
        guard let defaults = sharedDefaults else {
            clearAll()
            return
        }
        let keys = [
            "lasko_auth_request",
            "lasko_auth_request_nonce",
            "lasko_auth_request_timestamp",
            "lasko_auth_response",
            "halo_token_refresh_request",
            "halo_token_for_address"
        ]
        for key in keys {
            defaults.removeObject(forKey: key)
        }
        defaults.synchronize()
        print("🧹 LASKO: Cleared LASKO session keys from App Groups")
    }
    
    // MARK: - File-Based Communication
    
    private func writeToSharedFile(key: String, data: [String: Any]) -> Bool {
        guard let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            print("❌ LASKO: Cannot access documents directory")
            return false
        }
        
        let sharedDirectory = documentsPath.appendingPathComponent("Shared")
        
        // Create shared directory if it doesn't exist
        do {
            try FileManager.default.createDirectory(at: sharedDirectory, withIntermediateDirectories: true)
        } catch {
            print("❌ LASKO: Failed to create shared directory: \(error)")
            return false
        }
        
        let fileURL = sharedDirectory.appendingPathComponent("\(key).json")
        
        do {
            let jsonData = try JSONSerialization.data(withJSONObject: data, options: .prettyPrinted)
            try jsonData.write(to: fileURL)
            print("📁 LASKO: Successfully wrote \(key) to shared file: \(fileURL.path)")
            return true
        } catch {
            print("❌ LASKO: Failed to write \(key) to shared file: \(error)")
            return false
        }
    }
    
    private func readFromSharedFile(key: String) -> [String: Any]? {
        guard let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            print("❌ LASKO: Cannot access documents directory")
            return nil
        }
        
        let sharedDirectory = documentsPath.appendingPathComponent("Shared")
        let fileURL = sharedDirectory.appendingPathComponent("\(key).json")
        
        do {
            let jsonData = try Data(contentsOf: fileURL)
            let data = try JSONSerialization.jsonObject(with: jsonData) as? [String: Any]
            print("📁 LASKO: Successfully read \(key) from shared file: \(fileURL.path)")
            return data
        } catch {
            print("❌ LASKO: Failed to read \(key) from shared file: \(error)")
            return nil
        }
    }
    
    private func parseAuthRequest(_ data: [String: Any]) -> LASKOAuthRequest? {
        guard let appName = data["appName"] as? String,
              let appId = data["appId"] as? String,
              let permissions = data["permissions"] as? [String],
              let callbackURL = data["callbackURL"] as? String else {
            print("❌ LASKO: Invalid auth request data from file")
            return nil
        }
        guard isAllowedCallback(callbackURL) else { return nil }
        let now = Date().timeIntervalSince1970
        if let exp = data["expiresAt"] as? Double, now > exp { clearAuthRequest(); return nil }

        return LASKOAuthRequest(
            appName: appName,
            appId: appId,
            permissions: permissions,
            callbackURL: callbackURL,
            username: data["username"] as? String,
            nonce: data["nonce"] as? String
        )
    }

    private func isAllowedCallback(_ urlString: String) -> Bool {
        LASKOAuthValidation.isAllowedCallback(urlString)
    }
    
    // MARK: - Status Checking
    
    func hasPendingAuthRequest() -> Bool {
        let appGroupsHasRequest = sharedDefaults?.object(forKey: "lasko_auth_request") != nil
        print("🔍 LASKO: Auth request check - App Groups: \(appGroupsHasRequest)")
        return appGroupsHasRequest
    }
    
    func hasAuthResponse() -> Bool {
        let appGroupsHasResponse = sharedDefaults?.object(forKey: "lasko_auth_response") != nil
        print("🔍 LASKO: Auth response check - App Groups: \(appGroupsHasResponse)")
        return appGroupsHasResponse
    }
} 