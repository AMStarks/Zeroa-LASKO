import SwiftUI
import UIKit

@main
struct ZeroaApp: App {
    @StateObject private var authManager = AuthManager()
    @State private var showingLASKOAuth = false
    @State private var laskoAuthRequest: LASKOAuthRequest?
    @StateObject private var authService = LASKOAuthService()
    @State private var laskoCheckTimer: Timer?
    @State private var didNotifyLASKO = false
    /// Remember a deep-link request until the user finishes logging into Zeroa.
    @State private var deferredAuthRequest: LASKOAuthRequest?
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(authManager)
                .onOpenURL { url in
                    handleLASKORequest(url)
                }
                .sheet(isPresented: $showingLASKOAuth, onDismiss: {
                    // Keep deferred request only if still pending in App Groups.
                    if authService.checkForPendingAuthRequest() == nil {
                        deferredAuthRequest = nil
                        laskoAuthRequest = nil
                    }
                }) {
                    if let request = laskoAuthRequest {
                        LASKOAuthRequestView(authRequest: request)
                    }
                }
                .onAppear {
                    Task { await HaloService.shared.ensureToken() }
                    // Flux address seeding skipped while Flux is gated off (ZeroaFeatureFlags).
                    if ZeroaFeatureFlags.isCoinTypeEnabled(.flux),
                       AppGroupsService.shared.getFluxAddress() == nil {
                        AppGroupsService.shared.storeFluxAddress("t1fBrjkEro8DUfQ3c7nPuF96qmz3C3MVDNL")
                    }
                    // Seed TLS address into App Groups if present but missing
                    if AppGroupsService.shared.getTLSAddress() == nil,
                       let tls = WalletService.shared.loadAddress() {
                        AppGroupsService.shared.storeTLSAddress(tls)
                    }
                    // Persist compressed public key once at startup for LASKO reuse
                    if AppGroupsService.shared.sharedDefaults?.string(forKey: "zeroa_pubkey_compressed_hex") == nil,
                       let pubHex = CryptoService.shared.getCompressedPublicKeyHex(keychain: WalletService.shared.keychain) {
                        AppGroupsService.shared.sharedDefaults?.set(pubHex, forKey: "zeroa_pubkey_compressed_hex")
                        AppGroupsService.shared.sharedDefaults?.synchronize()
                    }
                }
                .onChange(of: authManager.isAuthenticated) { isAuthed in
                    print("🔍 Auth state changed: isAuthenticated=\(isAuthed)")
                    guard isAuthed else { return }
                    if let deferred = deferredAuthRequest {
                        presentLASKOApproval(deferred)
                        return
                    }
                    if let pendingRequest = authService.checkForPendingAuthRequest() {
                        presentLASKOApproval(pendingRequest)
                    }
                }
                .onAppear {
                    checkForPendingLASKORequests()
                    startLASKORequestTimer()
                    if let pendingRequest = authService.checkForPendingAuthRequest() {
                        presentLASKOApproval(pendingRequest)
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                    Task { await HaloService.shared.ensureToken() }
                    checkForPendingLASKORequests()
                    startLASKORequestTimer()
                    handleBackgroundHandshakes()
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
                    stopLASKORequestTimer()
                }
        }
    }
    
    private func startLASKORequestTimer() {
        print("⏰ Starting LASKO request timer...")
        stopLASKORequestTimer() // Stop any existing timer
        
        // Add a timer to actively check for LASKO requests and background handshakes (token refresh, post-sign)
        laskoCheckTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            checkForPendingLASKORequests()
            handleBackgroundHandshakes()
        }
        print("✅ LASKO request timer started (checking every 1 second)")
    }
    
    private func stopLASKORequestTimer() {
        print("⏰ Stopping LASKO request timer...")
        laskoCheckTimer?.invalidate()
        laskoCheckTimer = nil
        print("✅ LASKO request timer stopped")
    }
    
    private func checkForPendingLASKORequests() {
        print("🔍 Checking for pending LASKO auth requests...")
        
        // Check for pending auth request (App Groups only)
        if let pendingRequest = authService.checkForPendingAuthRequest() {
            print("📥 Found pending LASKO auth request: \(pendingRequest.appName)")
            print("📋 Request details: \(pendingRequest.permissions)")
            print("🔍 Current auth state: isAuthenticated=\(authManager.isAuthenticated)")
            presentLASKOApproval(pendingRequest)
            return
        }
        
        // Check for completed auth response (App Groups only)
        if let authResponse = authService.getAuthResponseFromZeroa() {
            print("✅ Found completed LASKO auth response")
            print("📋 Response details: \(authResponse.tlsAddress) - \(authResponse.permissions)")
            // Leave response for LASKO to consume; optionally nudge callback once.
            if !didNotifyLASKO {
                didNotifyLASKO = true
                openLASKOCallback(status: "approved")
            }
            return
        }
        
        print("✅ No pending LASKO auth requests")
    }

    /// Show the Approve/Deny sheet once per pending request (Chief expected tick flow).
    private func presentLASKOApproval(_ request: LASKOAuthRequest) {
        if !authManager.isAuthenticated {
            print("❌ Zeroa is not logged in - deferring LASKO approval until login")
            deferredAuthRequest = request
            return
        }
        guard !showingLASKOAuth else { return }
        print("✅ Zeroa is logged in - showing LASKO authentication UI")
        laskoAuthRequest = request
        showingLASKOAuth = true
        deferredAuthRequest = nil
        didNotifyLASKO = false
    }

    private func openLASKOCallback(status: String) {
        let urlString = "lasko://auth/callback?status=\(status)"
        guard let url = URL(string: urlString) else { return }
        DispatchQueue.main.async {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }

    // MARK: - Background handshakes (post-sign + token refresh)
    private func handleBackgroundHandshakes() {
        // Token refresh request from LASKO
        if AppGroupsService.shared.hasTokenRefreshRequest() {
            Task {
                print("🔁 Zeroa: Received halo_token_refresh_request → ensuring token...")
                await HaloService.shared.ensureToken()
                print("✅ Zeroa: Token refresh attempt complete; marking halo_token_refreshed_at and clearing request")
                AppGroupsService.shared.markTokenRefreshed()
                AppGroupsService.shared.clearTokenRefreshRequest()
            }
        }
        // Post-sign request
        if let req = AppGroupsService.shared.getPostSignRequest() {
            guard authManager.isAuthenticated else { return }
            let contentHash = req["contentHashHex"] as? String ?? ""
            let timestampMs = (req["timestamp"] as? Int64) ?? Int64(Date().timeIntervalSince1970 * 1000)
            let userAddress = WalletService.shared.loadAddress() ?? ""
            let bundleId = Bundle.main.bundleIdentifier ?? ""
            let canonical = "LASKO_POST|\(contentHash)|\(timestampMs)|\(userAddress)|\(bundleId)|v1"
            if let sigB64 = CryptoService.shared.signMessageBase64(canonical, keychain: WalletService.shared.keychain),
               let pubHex = CryptoService.shared.getCompressedPublicKeyHex(keychain: WalletService.shared.keychain) {
                AppGroupsService.shared.storePostSignResponse(signatureBase64: sigB64, pubkeyCompressedHex: pubHex, timestampMs: timestampMs)
                AppGroupsService.shared.clearPostSignRequest()
            }
        }
    }
    
    private func handleLASKORequest(_ url: URL) {
        print("🔗 Received URL scheme request: \(url)")
        
        // Custom scheme only: zeroa://auth  (also zeroa://auth/request)
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        guard url.scheme == "zeroa", url.host == "auth" else {
            print("❌ Invalid URL for LASKO request: \(url)")
            return
        }
        
        // Prefer the App Group request LASKO already wrote (nonce + correct appId).
        if let pending = authService.checkForPendingAuthRequest() {
            print("📥 Using pending App Group LASKO request for URL open")
            presentLASKOApproval(pending)
            return
        }
        
        // Extract parameters from URL when no App Group payload exists
        let queryItems = components?.queryItems ?? []
        
        var requestData: [String: String] = [:]
        for item in queryItems {
            requestData[item.name] = item.value
        }
        
        let appName = requestData["app"] ?? "LASKO"
        let appId = requestData["appId"] ?? "com.tls.LASKO"
        let permissions = requestData["permissions"]?.components(separatedBy: ",") ?? ["post", "read"]
        let callbackURL = requestData["callback"] ?? "lasko://auth/callback"
        let username = requestData["username"]
        
        print("📥 Processing LASKO request via URL scheme: \(appName)")
        
        let authRequest = LASKOAuthRequest(
            appName: appName,
            appId: appId,
            permissions: permissions,
            callbackURL: callbackURL,
            username: username,
            nonce: requestData["nonce"]
        )
        
        // Persist so login → approve still works if user wasn't authenticated yet.
        AppGroupsService.shared.storeLASKOAuthRequest(authRequest)
        presentLASKOApproval(authRequest)
    }
}

// MARK: - Authentication Manager
class AuthManager: ObservableObject {
    @Published var isAuthenticated = false
    @Published var isLoading = false
    
    init() {
        checkAuthenticationStatus()
    }
    
    func checkAuthenticationStatus() {
        print("🔍 Checking authentication status...")
        isLoading = true
        
        // Check if user has saved credentials
        if let savedAddress = WalletService.shared.loadAddress() {
            print("📋 Found saved address: \(savedAddress)")
            
            if let savedMnemonic = WalletService.shared.keychain.read(key: "wallet_mnemonic") {
                print("🔑 Found saved mnemonic in keychain")
                
                WalletService.shared.importMnemonic(savedMnemonic) { success, derivedAddress in
                    DispatchQueue.main.async {
                        print("🔍 Mnemonic import result: success=\(success), derivedAddress=\(derivedAddress ?? "nil")")
                        print("🔍 Address comparison: saved=\(savedAddress), derived=\(derivedAddress ?? "nil"), match=\(savedAddress == (derivedAddress ?? ""))")
                        
                        self.isAuthenticated = success && derivedAddress == savedAddress
                        print("✅ Authentication status set to: \(self.isAuthenticated)")
                        self.isLoading = false
                    }
                }
            } else {
                print("❌ No mnemonic found in keychain")
                DispatchQueue.main.async {
                    self.isAuthenticated = false
                    self.isLoading = false
                }
            }
        } else {
            print("❌ No saved address found")
            DispatchQueue.main.async {
                self.isAuthenticated = false
                self.isLoading = false
            }
        }
    }
    
    func signIn(address: String, mnemonic: String, completion: @escaping (Bool, String?) -> Void) {
        isLoading = true
        
        WalletService.shared.importMnemonic(mnemonic) { success, derivedAddress in
            DispatchQueue.main.async {
                if success && derivedAddress == address {
                    self.isAuthenticated = true
                    completion(true, nil)
                } else {
                    completion(false, "Invalid address or mnemonic")
                }
                self.isLoading = false
            }
        }
    }
    
    func signUp(address: String, mnemonic: String, completion: @escaping (Bool, String?) -> Void) {
        isLoading = true
        
        // For sign up, we'll use the provided mnemonic directly
        WalletService.shared.importMnemonic(mnemonic) { success, derivedAddress in
            DispatchQueue.main.async {
                if success && derivedAddress == address {
                    self.isAuthenticated = true
                    completion(true, nil)
                } else {
                    completion(false, "Invalid address or mnemonic")
                }
                self.isLoading = false
            }
        }
    }
    
    func signOut() {
        isAuthenticated = false
        // Clear saved credentials
        WalletService.shared.keychain.delete(key: "wallet_mnemonic")
        UserDefaults.standard.removeObject(forKey: "wallet_address")
    }
}
