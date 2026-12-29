import SwiftUI
import Combine
import EventKit
import MapKit
import WebKit

// MARK: - Helper Functions
func formatWithThousandsSeparators(_ integerPart: String) -> String {
    if integerPart.isEmpty {
        return "0"
    }
    
    let reversed = String(integerPart.reversed())
    var result = ""
    for (index, char) in reversed.enumerated() {
        if index > 0 && index % 3 == 0 {
            result += ","
        }
        result += String(char)
    }
    return String(result.reversed())
}

/// Coin amount for list/hero rows. BTC needs more than 2 dp so 0.0425 does not collapse to 0.04.
func formatCoinBalanceDisplay(_ balance: Double, coin: String) -> String {
    let fractionDigits: Int
    switch coin {
    case "Bitcoin":
        fractionDigits = 4
    case "Litecoin":
        fractionDigits = 2
    case "Kaspa", "Telestai", "Flux", "USDT", "USDC":
        fractionDigits = 2
    default:
        fractionDigits = 2
    }
    let format = "%.\(fractionDigits)f"
    let balanceFormatted = String(format: format, balance)
    let parts = balanceFormatted.components(separatedBy: ".")
    let integerPart = parts[0]
    let decimalPart = parts.count > 1 ? parts[1] : String(repeating: "0", count: fractionDigits)
    return "\(formatWithThousandsSeparators(integerPart)).\(decimalPart)"
}

// MARK: - Models
struct Message: Identifiable, Codable {
    let id: String
    let contact: String
    let content: String
    let timestamp: String
    let viewed: Bool
    let priority: Int
}

struct BlockchainStats: Codable {
    let chain: String
    let blockHeight: Int
    let lastBlockHash: String
    let networkHashrate: Double

    enum CodingKeys: String, CodingKey {
        case chain
        case blockHeight = "block_height"
        case lastBlockHash = "last_block_hash"
        case networkHashrate = "network_hashrate"
    }
}

struct CoinGeckoPrice: Codable {
    let telestai: TLSPriceData
}

struct TLSPriceData: Codable {
    let usd: Double
    let usd_24h_change: Double
    let last_updated_at: Int?
}

struct SessionInfo: Identifiable {
    let id = UUID()
    let deviceName: String
    let location: String
    let lastActive: Date
    let isCurrent: Bool
}

struct AnalyticsData {
    let totalTransactions: Int
    let totalVolume: Double
    let averageTransactionSize: Double
    let mostUsedFeatures: [String: Int]
    let dailyActiveMinutes: Int
    let weeklyUsage: [String: Int]
}

// MARK: - Main Content View
struct ContentView: View {
    @State private var address = ""
    @State private var mnemonic = ""
    @State private var isCheckingLogin = false
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var path = NavigationPath()
    // @StateObject private var assistantService = AssistantService.shared // Moved to inactive
    @StateObject private var tlsService = TLSBlockchainService.shared
    // @StateObject private var messagingService = MessagingService.shared // Moved to inactive
    // TinyLlama now uses server-based integration
    
    // Messaging state variables
    // @State private var conversations: [ChatConversation] = [] // Types moved to inactive
    // @State private var currentConversation: ChatConversation? // Types moved to inactive
    @State private var messageText = ""
    @State private var showNewChat = false
    @State private var newContactName = ""
    @State private var newContactAddress = ""
    
    // Sheet state variables
    @State private var showSubscriptionAlert = false
    @State private var showSendSheet = false
    @State private var showReceiveSheet = false
    @State private var showTransactionsSheet = false
    @State private var showMessaging = false
    @State private var showHamburgerMenu = false
    @State private var selectedTab = 0
    @State private var showSignInModal = false
    @StateObject private var themeManager = ThemeManager.shared

    private let walletService = WalletService.shared

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                // Background
                DesignSystem.Colors.background
                    .ignoresSafeArea()
                
                VStack(spacing: DesignSystem.Spacing.xl) {
                    Spacer()
                    
                    // Logo and Branding
                    VStack(spacing: DesignSystem.Spacing.lg) {
                        // Zeroa Banner
                        Image("ZeroaBanner")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(height: 80)
                            .padding(.horizontal, DesignSystem.Spacing.lg)
                        
                        Text("Your digital fingerprint")
                            .font(.custom("AbadiMTProBold", size: 18))
                            .foregroundColor(DesignSystem.Colors.textSecondary)
                    }
                    
                    Spacer()
                    
                    // Login Buttons (Look welcome — Apple/Google IdP left out of 1.1.2; see PR notes)
                    VStack(spacing: 12) {
                        PrimaryButton("Sign In", isLoading: isCheckingLogin) {
                            showSignInModal = true
                        }
                        
                        SecondaryButton(title: "Create New Account") {
                            path.append("create")
                        }

                        Text("Creates a local Zeroa identity. Your keys stay on this device.")
                            .font(.system(size: 12))
                            .foregroundColor(Look.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.top, 4)
                            .padding(.horizontal, 8)
                    }
                    .padding(.horizontal, DesignSystem.Spacing.lg)
                    
                    Spacer()
                }
            }
            .navigationTitle("")
            .navigationBarHidden(true)
            .alert("Error", isPresented: $showError) {
                Button("OK") { }
            } message: {
                Text(errorMessage)
            }
            .navigationDestination(for: String.self) { value in
                switch value {
                case "home":
                    HomeView(path: $path, tlsService: tlsService)
                case "create":
                    CreateAccountView(path: $path)
                case "profile":
                    ProfileView(path: $path)
                case "messaging":
                    if ZeroaFeatureFlags.switchboardEnabled {
                        HybridMessagingView()
                    } else {
                        EmptyView()
                    }
                case "settings":
                    SettingsView(path: $path)
                case "support":
                    SupportView(path: $path)
                case "ai":
                    if ZeroaFeatureFlags.aiFeaturesEnabled {
                        AIFeaturesView(path: $path)
                    } else {
                        EmptyView()
                    }
                case "prioritization", "stats", "userPortal", "ai-companion", "ai-companion-conversation", "ai-companion-settings":
                    EmptyView()
                // case "tinyllama-chat":
                //     TinyLlamaChatView()


                default:
                    EmptyView()
                }
            }
            .onAppear {
                let args = ProcessInfo.processInfo.arguments
                if args.contains("-UI_TEST_WELCOME_ONLY") || args.contains("-RESET_FOR_SCREENSHOTS") {
                    // Stay on welcome for Look UI screenshots — do not auto-login.
                    path = NavigationPath()
                    return
                }
                if ZeroaDemoMode.isEnabled {
                    seedScreenshotWalletIfNeeded()
                } else {
                    checkAutoLogin()
                }
            }
        }
        .sheet(isPresented: $showSubscriptionAlert) {
            SubscriptionView()
        }
        .sheet(isPresented: $showSendSheet) {
            SendTransactionView()
        }
        .sheet(isPresented: $showReceiveSheet) {
            ReceiveTransactionView()
        }
        .sheet(isPresented: $showTransactionsSheet) {
            TransactionHistoryView()
        }
        .sheet(isPresented: $showMessaging) {
            if ZeroaFeatureFlags.switchboardEnabled {
                HybridMessagingView()
            }
        }
        .sheet(isPresented: $showSignInModal) {
            SignInModalView(
                address: $address,
                mnemonic: $mnemonic,
                isCheckingLogin: $isCheckingLogin,
                showError: $showError,
                errorMessage: $errorMessage,
                path: $path
            )
        }
        // .sheet(item: $currentConversation) { conversation in // Types moved to inactive
        //     ChatView(
        //         conversation: Binding(
        //             get: { conversation },
        //             set: { newValue in
        //                 if let index = conversations.firstIndex(where: { $0.id == conversation.id }) {
        //                     conversations[index] = newValue
        //                 }
        //             }
        //         ),
        //         messageText: $messageText
        //     )
        // }
    }

    private func handleSignIn() {
        guard !isCheckingLogin else { return }
        isCheckingLogin = true
        
        if address.isEmpty || mnemonic.isEmpty {
            errorMessage = "Both address and mnemonic are required"
            showError = true
            isCheckingLogin = false
            return
        }
        
        walletService.importMnemonic(mnemonic) { success, derivedAddress in
            if success, derivedAddress == address {
                path.append("home")
            } else {
                errorMessage = "Invalid address or mnemonic"
                showError = true
            }
            isCheckingLogin = false
        }
    }

    private func checkAutoLogin() {
        guard !isCheckingLogin else { return }
        isCheckingLogin = true
        
        if let savedAddress = walletService.loadAddress(),
           let savedMnemonic = walletService.keychain.read(key: "wallet_mnemonic") {
            walletService.importMnemonic(savedMnemonic) { success, derivedAddress in
                if success, derivedAddress == savedAddress {
                    path.append("home")
                }
                isCheckingLogin = false
            }
        } else {
            isCheckingLogin = false
        }
    }

    private func seedScreenshotWalletIfNeeded() {
        ZeroaDemoMode.prepareForLaunch()

        if walletService.loadAddress() != nil {
            AppGroupsService.shared.storeTLSAddress(walletService.loadAddress() ?? ZeroaDemoMode.demoTLSAddress)
            if path.isEmpty {
                path.append("home")
            }
            return
        }

        // Deterministic demo mnemonic for App Store screenshots / App Review demo mode.
        let mnemonic = "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about"
        walletService.importMnemonic(mnemonic) { success, _ in
            let address = success
                ? (walletService.loadAddress() ?? ZeroaDemoMode.demoTLSAddress)
                : ZeroaDemoMode.demoTLSAddress
            AppGroupsService.shared.storeTLSAddress(address)
            if path.isEmpty {
                path.append("home")
            }
        }
    }
    
    // Companion task listener moved to HomeView where handleAction is defined
}

// MARK: - Create Account View
struct CreateAccountView: View {
    @Binding var path: NavigationPath
    @State private var mnemonic = ""
    @State private var hasWrittenDown = false
    @State private var showMnemonic = false  // Hide mnemonic by default
    @State private var showConfirm = false
    @State private var isCreating = false
    @StateObject private var themeManager = ThemeManager.shared
    private let walletService = WalletService.shared

    var body: some View {
        ZStack {
            DesignSystem.Colors.background
                .ignoresSafeArea()
            
            VStack(spacing: DesignSystem.Spacing.xl) {
                // Header
                VStack(spacing: DesignSystem.Spacing.md) {
                    Text("Create Account")
                        .font(DesignSystem.Typography.titleMedium)
                        .foregroundColor(DesignSystem.Colors.text)
                    
                    Text("Write down your recovery phrase")
                        .font(DesignSystem.Typography.bodyMedium)
                        .foregroundColor(DesignSystem.Colors.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, DesignSystem.Spacing.xxl)
                
                Spacer()
                
                // Mnemonic Display
                CardView {
                    VStack(spacing: DesignSystem.Spacing.md) {
                        HStack {
                            Text(showMnemonic ? mnemonic : String(repeating: "•", count: 32))
                                .font(DesignSystem.Typography.bodyMedium)
                                .foregroundColor(DesignSystem.Colors.text)
                                .multilineTextAlignment(.leading)
                                .accessibilityIdentifier("createAccount.mnemonic")
                            
                            Spacer()
                            
                            VStack(spacing: DesignSystem.Spacing.sm) {
                                Button(action: { showMnemonic.toggle() }) {
                                    Image(systemName: showMnemonic ? "eye.slash" : "eye")
                                        .foregroundColor(DesignSystem.Colors.secondary)
                                        .font(.system(size: 20))
                                }
                                .accessibilityIdentifier("createAccount.revealPhrase")
                                
                                Button(action: {
                                    UIPasteboard.general.string = mnemonic
                                }) {
                                    Image(systemName: "doc.on.doc")
                                        .foregroundColor(DesignSystem.Colors.secondary)
                                        .font(.system(size: 20))
                                }
                            }
                        }
                        
                        Text("Write down these words in order • Copy to clipboard")
                            .font(DesignSystem.Typography.caption)
                            .foregroundColor(DesignSystem.Colors.textSecondary)
                    }
                }
                .padding(.horizontal, DesignSystem.Spacing.lg)
                
                // Confirmation Toggle
                Toggle("I have written down my recovery phrase securely", isOn: $hasWrittenDown)
                    .font(DesignSystem.Typography.bodyMedium)
                    .foregroundColor(DesignSystem.Colors.text)
                    .tint(Look.purple)
                    .padding(.horizontal, DesignSystem.Spacing.lg)
                
                // Action Buttons
                VStack(spacing: DesignSystem.Spacing.md) {
                    PrimaryButton("Create Account", isLoading: isCreating) {
                        showConfirm = true
                    }
                    .disabled(!hasWrittenDown)
                    
                    SecondaryButton(title: "Back to Login") {
                        path = NavigationPath()
                    }
                }
                .padding(.horizontal, DesignSystem.Spacing.lg)
                
                Spacer()
            }
        }
        .navigationBarHidden(true)
        .alert("Confirm Account Creation", isPresented: $showConfirm) {
            Button("Create Account") {
                createAccount()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Are you sure you want to create this account? Make sure you've written down your recovery phrase.")
        }
        .onAppear {
            mnemonic = walletService.generateMnemonic()
        }
    }
    
    private func createAccount() {
        isCreating = true
        walletService.importMnemonic(mnemonic) { success, derivedAddress in
            DispatchQueue.main.async {
            isCreating = false
            if success {
                    print("✅ Account created successfully with address: \(derivedAddress ?? "unknown")")
                    // Navigate to home screen
                    path.append("home")
                } else {
                    print("❌ Failed to create account")
                    // Could add error handling here if needed
                }
            }
        }
    }
}

// MARK: - Sign In Modal View
struct SignInModalView: View {
    @Binding var address: String
    @Binding var mnemonic: String
    @Binding var isCheckingLogin: Bool
    @Binding var showError: Bool
    @Binding var errorMessage: String
    @Binding var path: NavigationPath
    @Environment(\.dismiss) private var dismiss
    @StateObject private var themeManager = ThemeManager.shared
    
    private let walletService = WalletService.shared
    
    var body: some View {
        NavigationView {
            ZStack {
                DesignSystem.Colors.background
                    .ignoresSafeArea()
                
                VStack(spacing: DesignSystem.Spacing.xl) {
                    // Header
                    HStack {
                        Button("Cancel") {
                            dismiss()
                        }
                        .foregroundColor(DesignSystem.Colors.secondary)
                        
                        Spacer()
                        
                        Text("Sign In")
                            .font(DesignSystem.Typography.titleMedium)
                            .foregroundColor(DesignSystem.Colors.text)
                        
                        Spacer()
                    }
                    .padding(.horizontal, DesignSystem.Spacing.lg)
                    .padding(.top, DesignSystem.Spacing.lg)
                    
                    Spacer()
                    
                    // Form
                    VStack(spacing: DesignSystem.Spacing.lg) {
                        VStack(alignment: .leading, spacing: DesignSystem.Spacing.sm) {
                            Text("Enter your wallet address")
                                .font(DesignSystem.Typography.bodyMedium)
                                .foregroundColor(DesignSystem.Colors.text)
                            InputField("", text: $address)
                        }
                        
                        VStack(alignment: .leading, spacing: DesignSystem.Spacing.sm) {
                            Text("Enter your seed phrase")
                                .font(DesignSystem.Typography.bodyMedium)
                                .foregroundColor(DesignSystem.Colors.text)
                            InputField("", text: $mnemonic, isSecure: true)
                        }
                        
                        PrimaryButton("Sign In", isLoading: isCheckingLogin) {
                            handleSignIn()
                        }
                        .disabled(address.isEmpty || mnemonic.isEmpty)
                    }
                    .padding(.horizontal, DesignSystem.Spacing.lg)
                    
                    Spacer()
                }
            }
            .navigationBarHidden(true)
            .alert("Error", isPresented: $showError) {
                Button("OK") { }
            } message: {
                Text(errorMessage)
            }
        }
    }
    
    private func handleSignIn() {
        guard !isCheckingLogin else { return }
        isCheckingLogin = true
        
        if address.isEmpty || mnemonic.isEmpty {
            errorMessage = "Both address and seed phrase are required"
            showError = true
            isCheckingLogin = false
            return
        }
        
        walletService.importMnemonic(mnemonic) { success, derivedAddress in
            if success, derivedAddress == address {
                dismiss()
                path.append("home")
            } else {
                errorMessage = "Invalid address or seed phrase"
                showError = true
            }
            isCheckingLogin = false
        }
    }
}

// MARK: - Home View
struct HomeView: View {
    @Binding var path: NavigationPath
    // @ObservedObject var assistantService: AssistantService // Moved to inactive
    @ObservedObject var tlsService: TLSBlockchainService
    // Command input removed - functionality preserved for future use
    @State private var isSubscribed = false
    @State private var isInitializing = false
    @State private var showSubscriptionAlert = false
    @State private var showLogoutAlert = false
    @State private var chain: String?
    @State private var blockHeight: Int?
    @State private var lastBlockHash: String?
    @State private var networkHashrate: Double?
    @State private var showAlert = false
    @State private var alertMessage = ""
    // @State private var prioritizedMessages: [ChatMessage] = [] // Types moved to inactive
    // Coin Selection and Data (1.1.2: Telestai only via ZeroaFeatureFlags.enabledCoinNames)
    @State private var selectedCoin: String = "Telestai"
    @State private var availableCoins = ZeroaFeatureFlags.enabledCoinNames
    @State private var showFilter = false
    @State private var filteredCoins: [String] = ZeroaFeatureFlags.enabledCoinNames
    @State private var enabledCoins: [String: Bool] = Dictionary(
        uniqueKeysWithValues: ZeroaFeatureFlags.enabledCoinNames.map { ($0, true) }
    )
    @State private var coinBalance: Double = 0.0
    @State private var coinPrice: Double = 0.0
    @State private var coinPriceChange: Double = 0.0
    @State private var isLoadingPrice = false
    @State private var priceHistory: [Double] = []
    @State private var isLoadingHistory = false
    
    // Separate price history for each coin
    @State private var tlsPriceHistory: [Double] = []
    @State private var bitcoinPriceHistory: [Double] = []
    @State private var usdtPriceHistory: [Double] = []
    @State private var usdcPriceHistory: [Double] = []
    @State private var litecoinPriceHistory: [Double] = []
    @State private var fluxPriceHistory: [Double] = []
    @State private var kaspaPriceHistory: [Double] = []

    /// Flux balance must not share `coinBalance` (that field tracks the selected coin).
    @State private var fluxBalance: Double = 0.0
    
    // Legacy TLS variables for backward compatibility
    @State private var tlsBalance: Double = 0.0
    @State private var tlsPrice: Double = 0.0
    @State private var tlsPriceChange: Double = 0.0
    
    // Personal Information
    @State private var profilePicture: UIImage?
    @State private var displayName = ""
    @State private var userBio = ""
    @State private var userLocation = ""
    @State private var socialLinks: [String: String] = [:]
    
    // Security & Session
    @State private var biometricEnabled = true
    @State private var activeSessions: [SessionInfo] = []
    @State private var showSessionManagement = false
    
    // Preferences
    @State private var selectedLanguage = "English"
    @State private var selectedCurrency = "USD"
    @State private var selectedTheme = "Native"
    @State private var availableLanguages = ["English", "Spanish", "French", "German", "Chinese"]
    @State private var availableCurrencies = ["USD", "EUR", "GBP", "JPY", "CAD", "AUD"]
    @State private var availableThemes = ["Native", "Light", "Dark"]
    
    // Analytics
    @State private var showAnalytics = false
    @State private var analyticsData: AnalyticsData?
    
    // Bug Reporting
    @State private var showBugReport = false
    @State private var bugDescription = ""
    @State private var bugCategory = "General"
    @State private var bugCategories = ["General", "Wallet", "Send or Receive", "Display", "Performance", "Security"]
    
    // Transaction Actions
    @State private var showSendSheet = false
    @State private var showReceiveSheet = false
    @State private var showTransactionsSheet = false
    
    // Bottom Navigation — Look tabs: 0 Profile, 1 Board, 2 Wallet, 3 Menu
    @State private var selectedTab = 2
    @State private var showMessaging = false
    @State private var showHamburgerMenu = false
    
    // BitChat Messaging
    // @State private var conversations: [ChatConversation] = [] // Types moved to inactive
    // @State private var currentConversation: ChatConversation? // Types moved to inactive
    @State private var messageText = ""
    @State private var showNewChat = false
    @State private var newContactName = ""
    @State private var newContactAddress = ""
    
    @StateObject private var themeManager = ThemeManager.shared
    // Focus state removed - functionality preserved for future use
    private let walletService = WalletService.shared
    private let networkService = NetworkService.shared

    // Place the following functions at the top level of HomeView, after property declarations and before the body property:
    private func loadCoinData() {
        Task {
            await loadCoinDataAsync()
        }
    }

    private func loadCoinDataAsync() async {
        // 1.1.2: never fetch or display coins outside ZeroaFeatureFlags.enabledCoinNames
        let coin = ZeroaFeatureFlags.isCoinNameEnabled(selectedCoin) ? selectedCoin : "Telestai"
        if coin != selectedCoin {
            await MainActor.run { selectedCoin = coin }
        }

        if ZeroaDemoMode.isEnabled {
            await MainActor.run { applyDemoMarketData(for: coin) }
            return
        }

        switch coin {
        case "Telestai":
            await loadTLSData()
            await MainActor.run {
                self.coinBalance = self.tlsBalance
                self.coinPrice = self.tlsPrice
                self.coinPriceChange = self.tlsPriceChange
                self.priceHistory = self.tlsPriceHistory
            }
        default:
            // Other coin loaders intentionally not called while gated off.
            await loadTLSData()
            await MainActor.run {
                self.coinBalance = self.tlsBalance
                self.coinPrice = self.tlsPrice
                self.coinPriceChange = self.tlsPriceChange
                self.priceHistory = self.tlsPriceHistory
            }
        }
    }

    private func loadBitcoinData() async {
        // Load Bitcoin balance and price
        if walletService.loadAddress() != nil {
            // For now, use mock balance - can be expanded with real Bitcoin service
            await MainActor.run {
                self.coinBalance = 0.0
            }
            
            // Load real price data from CoinGecko
            await loadBitcoinPrice()
            
            // Load price history for chart
            await loadBitcoinPriceHistory()
        }
    }

    private func loadBitcoinPrice() async {
        // Rate limiting: Add delay between API calls
        try? await Task.sleep(nanoseconds: 1_000_000_000) // 1 second delay
        
        // Check cache first
        if let cachedPrice = UserDefaults.standard.object(forKey: "cached_bitcoin_price") as? Double,
           let cachedChange = UserDefaults.standard.object(forKey: "cached_bitcoin_change") as? Double,
           let cacheTime = UserDefaults.standard.object(forKey: "cached_bitcoin_time") as? Date {
            
            // Use cache if less than 5 minutes old
            if Date().timeIntervalSince(cacheTime) < 300 {
                await MainActor.run {
                    self.coinPrice = cachedPrice
                    self.coinPriceChange = cachedChange
                    print("✅ Using cached Bitcoin price: $\(cachedPrice) (24h change: \(cachedChange)%)")
                }
                return
            }
        }
        
        // CoinGecko API endpoint for Bitcoin price
        let urlString = "https://api.coingecko.com/api/v3/simple/price?ids=bitcoin&vs_currencies=usd&include_24hr_change=true"
        
        guard let url = URL(string: urlString) else {
            print("❌ Invalid Bitcoin CoinGecko URL")
            return
        }
        
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let bitcoin = json["bitcoin"] as? [String: Any],
                   let usd = bitcoin["usd"] as? Double,
                   let usdChange = bitcoin["usd_24h_change"] as? Double {
                    
                    await MainActor.run {
                        self.coinPrice = usd
                        self.coinPriceChange = usdChange
                        print("✅ Bitcoin price loaded: $\(usd) (24h change: \(usdChange)%)")
                        
                        // Cache the successful response
                        UserDefaults.standard.set(usd, forKey: "cached_bitcoin_price")
                        UserDefaults.standard.set(usdChange, forKey: "cached_bitcoin_change")
                        UserDefaults.standard.set(Date(), forKey: "cached_bitcoin_time")
                    }
                } else {
                    print("❌ Failed to parse Bitcoin CoinGecko response")
                    // Fallback to mock data
                    await MainActor.run {
                        self.coinPrice = 45000.0
                        self.coinPriceChange = 2.1
                    }
                }
            } else if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 429 {
                print("⚠️ Bitcoin CoinGecko API rate limited (429). Using cached data if available.")
                // Try to use cached data even if expired
                if let cachedPrice = UserDefaults.standard.object(forKey: "cached_bitcoin_price") as? Double,
                   let cachedChange = UserDefaults.standard.object(forKey: "cached_bitcoin_change") as? Double {
                    await MainActor.run {
                        self.coinPrice = cachedPrice
                        self.coinPriceChange = cachedChange
                        print("✅ Using expired cached Bitcoin price due to rate limit: $\(cachedPrice)")
                    }
                } else {
                    // Fallback to mock data
                    await MainActor.run {
                        self.coinPrice = 45000.0
                        self.coinPriceChange = 2.1
                    }
                }
            } else {
                print("❌ Bitcoin CoinGecko API error: \(response)")
                // Fallback to mock data
                await MainActor.run {
                    self.coinPrice = 45000.0
                    self.coinPriceChange = 2.1
                }
            }
        } catch {
            print("❌ Bitcoin CoinGecko network error: \(error)")
            // Fallback to mock data
            await MainActor.run {
                self.coinPrice = 45000.0
                self.coinPriceChange = 2.1
            }
        }
    }
    
    private func loadBitcoinPriceHistory() async {
        // Rate limiting: Add delay between API calls
        try? await Task.sleep(nanoseconds: 1_000_000_000) // 1 second delay
        
        // Check cache first
        if let cachedHistory = UserDefaults.standard.object(forKey: "cached_bitcoin_history") as? [Double],
           let cacheTime = UserDefaults.standard.object(forKey: "cached_bitcoin_history_time") as? Date {
            
            // Use cache if less than 10 minutes old
            if Date().timeIntervalSince(cacheTime) < 600 {
                await MainActor.run {
                    self.bitcoinPriceHistory = cachedHistory
                    print("✅ Using cached Bitcoin history: \(cachedHistory.count) data points")
                }
                return
            }
        }
        
        // CoinGecko API endpoint for 7-day price history
        let urlString = "https://api.coingecko.com/api/v3/coins/bitcoin/market_chart?vs_currency=usd&days=7"
        
        guard let url = URL(string: urlString) else {
            print("❌ Invalid Bitcoin CoinGecko history URL")
            return
        }
        
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let prices = json["prices"] as? [[Any]] {
                    
                    // Extract price values from [[timestamp, price]] format
                    let priceHistory = prices.compactMap { priceData -> Double? in
                        guard priceData.count >= 2,
                              let price = priceData[1] as? Double else { return nil }
                        return price
                    }
                    
                    // Ensure we have enough data points and they're reasonable
                    if priceHistory.count >= 5 && priceHistory.allSatisfy({ $0 > 0 }) {
                        await MainActor.run {
                            self.bitcoinPriceHistory = priceHistory
                            print("✅ Bitcoin price history loaded: \(priceHistory.count) data points")
                            print("📊 Bitcoin price range: $\(priceHistory.min() ?? 0) - $\(priceHistory.max() ?? 0)")
                            
                            // Cache the successful response
                            UserDefaults.standard.set(priceHistory, forKey: "cached_bitcoin_history")
                            UserDefaults.standard.set(Date(), forKey: "cached_bitcoin_history_time")
                        }
                    } else {
                        print("❌ Invalid Bitcoin price history data: \(priceHistory)")
                        // Fallback to mock data
                        await MainActor.run {
                            self.bitcoinPriceHistory = [44000, 44500, 44800, 44700, 44900, 45100, 45000]
                        }
                    }
                } else {
                    print("❌ Failed to parse Bitcoin CoinGecko history response")
                    // Fallback to mock data
                    await MainActor.run {
                        self.bitcoinPriceHistory = [44000, 44500, 44800, 44700, 44900, 45100, 45000]
                    }
                }
            } else if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 429 {
                print("⚠️ Bitcoin CoinGecko history API rate limited (429). Using cached data if available.")
                // Try to use cached data even if expired
                if let cachedHistory = UserDefaults.standard.object(forKey: "cached_bitcoin_history") as? [Double] {
                    await MainActor.run {
                        self.bitcoinPriceHistory = cachedHistory
                        print("✅ Using expired cached Bitcoin history due to rate limit: \(cachedHistory.count) data points")
                    }
                } else {
                    // Fallback to mock data
                    await MainActor.run {
                        self.bitcoinPriceHistory = [44000, 44500, 44800, 44700, 44900, 45100, 45000]
                    }
                }
            } else {
                print("❌ Bitcoin CoinGecko history API error: \(response)")
                // Fallback to mock data
                await MainActor.run {
                    self.bitcoinPriceHistory = [44000, 44500, 44800, 44700, 44900, 45100, 45000]
                }
            }
        } catch {
            print("❌ Bitcoin CoinGecko history network error: \(error)")
                                    // Fallback to mock data
                        await MainActor.run {
                            self.bitcoinPriceHistory = [44000, 44500, 44800, 44700, 44900, 45100, 45000]
                        }
        }
    }
    
    private func loadLitecoinData() async {
        // Load Litecoin balance and price
        if walletService.loadAddress() != nil {
            // For now, use mock balance - can be expanded with real Litecoin service
            await MainActor.run {
                self.coinBalance = 0.0
            }
            
            // Load real price data from CoinGecko
            await loadLitecoinPrice()
            
            // Load price history for chart
            await loadLitecoinPriceHistory()
        }
    }
    
    private func loadLitecoinPrice() async {
        // Rate limiting: Add delay between API calls
        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 second delay
        
        // Check cache first
        if let cachedPrice = UserDefaults.standard.object(forKey: "cached_litecoin_price") as? Double,
           let cachedChange = UserDefaults.standard.object(forKey: "cached_litecoin_change") as? Double,
           let cacheTime = UserDefaults.standard.object(forKey: "cached_litecoin_time") as? Date {
            
            // Use cache if less than 5 minutes old
            if Date().timeIntervalSince(cacheTime) < 300 {
                await MainActor.run {
                    self.coinPrice = cachedPrice
                    self.coinPriceChange = cachedChange
                    print("✅ Using cached Litecoin price: $\(cachedPrice) (24h change: \(cachedChange)%)")
                }
                return
            }
        }
        
        // CoinGecko API endpoint for Litecoin price
        let urlString = "https://api.coingecko.com/api/v3/simple/price?ids=litecoin&vs_currencies=usd&include_24hr_change=true"
        
        guard let url = URL(string: urlString) else {
            print("❌ Invalid Litecoin CoinGecko URL")
            return
        }
        
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let litecoin = json["litecoin"] as? [String: Any],
                   let usd = litecoin["usd"] as? Double,
                   let usdChange = litecoin["usd_24h_change"] as? Double {
                    
                    await MainActor.run {
                        self.coinPrice = usd
                        self.coinPriceChange = usdChange
                        print("✅ Litecoin price loaded: $\(usd) (24h change: \(usdChange)%)")
                        
                        // Cache the successful response
                        UserDefaults.standard.set(usd, forKey: "cached_litecoin_price")
                        UserDefaults.standard.set(usdChange, forKey: "cached_litecoin_change")
                        UserDefaults.standard.set(Date(), forKey: "cached_litecoin_time")
                    }
                } else {
                    print("❌ Failed to parse Litecoin CoinGecko response")
                    // Fallback to mock data
                    await MainActor.run {
                        self.coinPrice = 85.0
                        self.coinPriceChange = -1.2
                    }
                }
            } else if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 429 {
                print("⚠️ Litecoin CoinGecko API rate limited (429). Using cached data if available.")
                // Try to use cached data even if expired
                if let cachedPrice = UserDefaults.standard.object(forKey: "cached_litecoin_price") as? Double,
                   let cachedChange = UserDefaults.standard.object(forKey: "cached_litecoin_change") as? Double {
                    await MainActor.run {
                        self.coinPrice = cachedPrice
                        self.coinPriceChange = cachedChange
                        print("✅ Using expired cached Litecoin price due to rate limit: $\(cachedPrice)")
                    }
                } else {
                    // Fallback to mock data
                    await MainActor.run {
                        self.coinPrice = 85.0
                        self.coinPriceChange = -1.2
                    }
                }
            } else {
                print("❌ Litecoin CoinGecko API error: \(response)")
                // Fallback to mock data
                await MainActor.run {
                    self.coinPrice = 85.0
                    self.coinPriceChange = -1.2
                }
            }
        } catch {
            print("❌ Litecoin CoinGecko network error: \(error)")
            // Fallback to mock data
            await MainActor.run {
                self.coinPrice = 85.0
                self.coinPriceChange = -1.2
            }
        }
    }
    
    private func loadLitecoinPriceHistory() async {
        // Rate limiting: Add delay between API calls
        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 second delay
        
        // Check cache first
        if let cachedHistory = UserDefaults.standard.object(forKey: "cached_litecoin_history") as? [Double],
           let cacheTime = UserDefaults.standard.object(forKey: "cached_litecoin_history_time") as? Date {
            
            // Use cache if less than 10 minutes old
            if Date().timeIntervalSince(cacheTime) < 600 {
                await MainActor.run {
                    self.litecoinPriceHistory = cachedHistory
                    print("✅ Using cached Litecoin history: \(cachedHistory.count) data points")
                }
                return
            }
        }
        
        // CoinGecko API endpoint for 7-day price history
        let urlString = "https://api.coingecko.com/api/v3/coins/litecoin/market_chart?vs_currency=usd&days=7"
        
        guard let url = URL(string: urlString) else {
            print("❌ Invalid Litecoin CoinGecko history URL")
            return
        }
        
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let prices = json["prices"] as? [[Any]] {
                    
                    // Extract price values from [[timestamp, price]] format
                    let priceHistory = prices.compactMap { priceData -> Double? in
                        guard priceData.count >= 2,
                              let price = priceData[1] as? Double else { return nil }
                        return price
                    }
                    
                    // Ensure we have enough data points and they're reasonable
                    if priceHistory.count >= 5 && priceHistory.allSatisfy({ $0 > 0 }) {
                        await MainActor.run {
                            self.litecoinPriceHistory = priceHistory
                            print("✅ Litecoin price history loaded: \(priceHistory.count) data points")
                            print("📊 Litecoin price range: $\(priceHistory.min() ?? 0) - $\(priceHistory.max() ?? 0)")
                            
                            // Cache the successful response
                            UserDefaults.standard.set(priceHistory, forKey: "cached_litecoin_history")
                            UserDefaults.standard.set(Date(), forKey: "cached_litecoin_history_time")
                        }
                    } else {
                        print("❌ Invalid Litecoin price history data: \(priceHistory)")
                        // Fallback to mock data
                        await MainActor.run {
                            self.litecoinPriceHistory = [86, 85.5, 85.2, 85.8, 85.1, 84.8, 85]
                        }
                    }
                } else {
                    print("❌ Failed to parse Litecoin CoinGecko history response")
                    // Fallback to mock data
                    await MainActor.run {
                        self.litecoinPriceHistory = [86, 85.5, 85.2, 85.8, 85.1, 84.8, 85]
                    }
                }
            } else if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 429 {
                print("⚠️ Litecoin CoinGecko history API rate limited (429). Using cached data if available.")
                // Try to use cached data even if expired
                if let cachedHistory = UserDefaults.standard.object(forKey: "cached_litecoin_history") as? [Double] {
                    await MainActor.run {
                        self.litecoinPriceHistory = cachedHistory
                        print("✅ Using expired cached Litecoin history due to rate limit: \(cachedHistory.count) data points")
                    }
                } else {
                    // Fallback to mock data
                    await MainActor.run {
                        self.litecoinPriceHistory = [86, 85.5, 85.2, 85.8, 85.1, 84.8, 85]
                    }
                }
            } else {
                print("❌ Litecoin CoinGecko history API error: \(response)")
                // Fallback to mock data
                await MainActor.run {
                    self.litecoinPriceHistory = [86, 85.5, 85.2, 85.8, 85.1, 84.8, 85]
                }
            }
        } catch {
            print("❌ Litecoin CoinGecko history network error: \(error)")
            // Fallback to mock data
            await MainActor.run {
                self.priceHistory = [86, 85.5, 85.2, 85.8, 85.1, 84.8, 85]
            }
        }
    }
    
    private func loadFluxData() async {
        if ZeroaDemoMode.isEnabled {
            await MainActor.run { applyDemoMarketData(for: "Flux") }
            return
        }
        // Load Flux balance (App Groups address) and price
        let fluxAddr = AppGroupsService.shared.getFluxAddress()
        if let addr = fluxAddr, !addr.isEmpty {
            let fluxService = FluxService()
            let bal = await fluxService.getBalance(address: addr)
            await MainActor.run {
                self.fluxBalance = bal.total
                self.coinBalance = bal.total
            }
        } else {
            await MainActor.run {
                self.fluxBalance = 0.0
                self.coinBalance = 0.0
            }
        }
        // Load real price data from CoinGecko
        await loadFluxPrice()
        // Load price history for chart
        await loadFluxPriceHistory()
    }
    
    private func loadFluxPrice() async {
        // Rate limiting: Add delay between API calls
        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 second delay
        
        // Check cache first
        if let cachedPrice = UserDefaults.standard.object(forKey: "cached_flux_price") as? Double,
           let cachedChange = UserDefaults.standard.object(forKey: "cached_flux_change") as? Double,
           let cacheTime = UserDefaults.standard.object(forKey: "cached_flux_time") as? Date {
            
            // Use cache if less than 5 minutes old
            if Date().timeIntervalSince(cacheTime) < 300 {
                await MainActor.run {
                    self.coinPrice = cachedPrice
                    self.coinPriceChange = cachedChange
                    print("✅ Using cached Flux price: $\(cachedPrice) (24h change: \(cachedChange)%)")
                }
                return
            }
        }
        
        // CoinGecko API endpoint for Flux price (using zelcash ID)
        let urlString = "https://api.coingecko.com/api/v3/simple/price?ids=zelcash&vs_currencies=usd&include_24hr_change=true"
        
        guard let url = URL(string: urlString) else {
            print("❌ Invalid Flux CoinGecko URL")
            return
        }
        
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let zelcash = json["zelcash"] as? [String: Any],
                   let usd = zelcash["usd"] as? Double,
                   let usdChange = zelcash["usd_24h_change"] as? Double {
                    
        await MainActor.run {
                        self.coinPrice = usd
                        self.coinPriceChange = usdChange
                        print("✅ Flux price loaded: $\(usd) (24h change: \(usdChange)%)")
                        
                        // Cache the successful response
                        UserDefaults.standard.set(usd, forKey: "cached_flux_price")
                        UserDefaults.standard.set(usdChange, forKey: "cached_flux_change")
                        UserDefaults.standard.set(Date(), forKey: "cached_flux_time")
                    }
            } else {
                    print("❌ Failed to parse Flux CoinGecko response")
                    // Fallback to mock data
                    await MainActor.run {
                        self.coinPrice = 0.65
                        self.coinPriceChange = 5.3
                    }
                }
            } else if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 429 {
                print("⚠️ Flux CoinGecko API rate limited (429). Using cached data if available.")
                // Try to use cached data even if expired
                if let cachedPrice = UserDefaults.standard.object(forKey: "cached_flux_price") as? Double,
                   let cachedChange = UserDefaults.standard.object(forKey: "cached_flux_change") as? Double {
                    await MainActor.run {
                        self.coinPrice = cachedPrice
                        self.coinPriceChange = cachedChange
                        print("✅ Using expired cached Flux price due to rate limit: $\(cachedPrice)")
                    }
                } else {
                    // Fallback to mock data
                    await MainActor.run {
                        self.coinPrice = 0.65
                        self.coinPriceChange = 5.3
                    }
                }
            } else {
                print("❌ Flux CoinGecko API error: \(response)")
                // Fallback to mock data
                await MainActor.run {
                    self.coinPrice = 0.65
                    self.coinPriceChange = 5.3
                }
            }
        } catch {
            print("❌ Flux CoinGecko network error: \(error)")
            // Fallback to mock data
            await MainActor.run {
                self.coinPrice = 0.65
                self.coinPriceChange = 5.3
            }
        }
    }
    
    private func loadFluxPriceHistory() async {
        // Rate limiting: Add delay between API calls
        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 second delay
        
        // Check cache first
        if let cachedHistory = UserDefaults.standard.object(forKey: "cached_flux_history") as? [Double],
           let cacheTime = UserDefaults.standard.object(forKey: "cached_flux_history_time") as? Date {
            
            // Use cache if less than 10 minutes old
            if Date().timeIntervalSince(cacheTime) < 600 {
                await MainActor.run {
                    self.fluxPriceHistory = cachedHistory
                    print("✅ Using cached Flux history: \(cachedHistory.count) data points")
                }
                return
            }
        }
        
        // CoinGecko API endpoint for 7-day price history
        let urlString = "https://api.coingecko.com/api/v3/coins/zelcash/market_chart?vs_currency=usd&days=7"
        
        guard let url = URL(string: urlString) else {
            print("❌ Invalid Flux CoinGecko history URL")
            return
        }
        
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let prices = json["prices"] as? [[Any]] {
                    
                    // Extract price values from [[timestamp, price]] format
                    let priceHistory = prices.compactMap { priceData -> Double? in
                        guard priceData.count >= 2,
                              let price = priceData[1] as? Double else { return nil }
                        return price
                    }
                    
                    // Ensure we have enough data points and they're reasonable
                    if priceHistory.count >= 5 && priceHistory.allSatisfy({ $0 > 0 }) {
                        await MainActor.run {
                            self.fluxPriceHistory = priceHistory
                            print("✅ Flux price history loaded: \(priceHistory.count) data points")
                            print("📊 Flux price range: $\(priceHistory.min() ?? 0) - $\(priceHistory.max() ?? 0)")
                            
                            // Cache the successful response
                            UserDefaults.standard.set(priceHistory, forKey: "cached_flux_history")
                            UserDefaults.standard.set(Date(), forKey: "cached_flux_history_time")
                        }
                    } else {
                        print("❌ Invalid Flux price history data: \(priceHistory)")
                        // Fallback to mock data
                        await MainActor.run {
                            self.fluxPriceHistory = [0.62, 0.63, 0.64, 0.63, 0.65, 0.66, 0.65]
                        }
                    }
                } else {
                    print("❌ Failed to parse Flux CoinGecko history response")
                    // Fallback to mock data
                    await MainActor.run {
                        self.fluxPriceHistory = [0.62, 0.63, 0.64, 0.63, 0.65, 0.66, 0.65]
                    }
                }
            } else if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 429 {
                print("⚠️ Flux CoinGecko history API rate limited (429). Using cached data if available.")
                // Try to use cached data even if expired
                if let cachedHistory = UserDefaults.standard.object(forKey: "cached_flux_history") as? [Double] {
                    await MainActor.run {
                        self.fluxPriceHistory = cachedHistory
                        print("✅ Using expired cached Flux history due to rate limit: \(cachedHistory.count) data points")
                    }
                } else {
                    // Fallback to mock data
                    await MainActor.run {
                        self.fluxPriceHistory = [0.62, 0.63, 0.64, 0.63, 0.65, 0.66, 0.65]
                    }
                }
            } else {
                print("❌ Flux CoinGecko history API error: \(response)")
                // Fallback to mock data
                await MainActor.run {
                    self.fluxPriceHistory = [0.62, 0.63, 0.64, 0.63, 0.65, 0.66, 0.65]
                }
            }
        } catch {
            print("❌ Flux CoinGecko history network error: \(error)")
            // Fallback to mock data
            await MainActor.run {
                self.priceHistory = [0.62, 0.63, 0.64, 0.63, 0.65, 0.66, 0.65]
            }
        }
    }
    
    private func loadKaspaData() async {
        // Load Kaspa balance and price
        if walletService.loadAddress() != nil {
            // For now, use mock balance - can be expanded with real Kaspa service
            await MainActor.run {
                self.coinBalance = 0.0
            }
            
            // Load real price data from CoinGecko
            await loadKaspaPrice()
            
            // Load price history for chart
            await loadKaspaPriceHistory()
        }
    }
    
    private func loadKaspaPrice() async {
        // Rate limiting: Add delay between API calls
        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 second delay
        
        // Check cache first
        if let cachedPrice = UserDefaults.standard.object(forKey: "cached_kaspa_price") as? Double,
           let cachedChange = UserDefaults.standard.object(forKey: "cached_kaspa_change") as? Double,
           let cacheTime = UserDefaults.standard.object(forKey: "cached_kaspa_time") as? Date {
            
            // Use cache if less than 5 minutes old
            if Date().timeIntervalSince(cacheTime) < 300 {
                await MainActor.run {
                    self.coinPrice = cachedPrice
                    self.coinPriceChange = cachedChange
                    print("✅ Using cached Kaspa price: $\(cachedPrice) (24h change: \(cachedChange)%)")
            }
            return
            }
        }
        
        // CoinGecko API endpoint for Kaspa price
        let urlString = "https://api.coingecko.com/api/v3/simple/price?ids=kaspa&vs_currencies=usd&include_24hr_change=true"
        
        guard let url = URL(string: urlString) else {
            print("❌ Invalid Kaspa CoinGecko URL")
            return
        }
        
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let kaspa = json["kaspa"] as? [String: Any],
                   let usd = kaspa["usd"] as? Double,
                   let usdChange = kaspa["usd_24h_change"] as? Double {
                    
                    await MainActor.run {
                        self.coinPrice = usd
                        self.coinPriceChange = usdChange
                        print("✅ Kaspa price loaded: $\(usd) (24h change: \(usdChange)%)")
                        
                        // Cache the successful response
                        UserDefaults.standard.set(usd, forKey: "cached_kaspa_price")
                        UserDefaults.standard.set(usdChange, forKey: "cached_kaspa_change")
                        UserDefaults.standard.set(Date(), forKey: "cached_kaspa_time")
                    }
                } else {
                    print("❌ Failed to parse Kaspa CoinGecko response")
                    // Fallback to mock data
                    await MainActor.run {
                        self.coinPrice = 0.12
                        self.coinPriceChange = 8.7
                    }
                }
            } else if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 429 {
                print("⚠️ Kaspa CoinGecko API rate limited (429). Using cached data if available.")
                // Try to use cached data even if expired
                if let cachedPrice = UserDefaults.standard.object(forKey: "cached_kaspa_price") as? Double,
                   let cachedChange = UserDefaults.standard.object(forKey: "cached_kaspa_change") as? Double {
                    await MainActor.run {
                        self.coinPrice = cachedPrice
                        self.coinPriceChange = cachedChange
                        print("✅ Using expired cached Kaspa price due to rate limit: $\(cachedPrice)")
                    }
                } else {
                    // Fallback to mock data
                    await MainActor.run {
                        self.coinPrice = 0.12
                        self.coinPriceChange = 8.7
                    }
                }
            } else {
                print("❌ Kaspa CoinGecko API error: \(response)")
                // Fallback to mock data
                await MainActor.run {
                    self.coinPrice = 0.12
                    self.coinPriceChange = 8.7
                }
            }
        } catch {
            print("❌ Kaspa CoinGecko network error: \(error)")
            // Fallback to mock data
            await MainActor.run {
                self.coinPrice = 0.12
                self.coinPriceChange = 8.7
            }
        }
    }
    
    private func loadKaspaPriceHistory() async {
        // Rate limiting: Add delay between API calls
        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 second delay
        
        // Check cache first
        if let cachedHistory = UserDefaults.standard.object(forKey: "cached_kaspa_history") as? [Double],
           let cacheTime = UserDefaults.standard.object(forKey: "cached_kaspa_history_time") as? Date {
            
            // Use cache if less than 10 minutes old
            if Date().timeIntervalSince(cacheTime) < 600 {
                await MainActor.run {
                    self.kaspaPriceHistory = cachedHistory
                    print("✅ Using cached Kaspa history: \(cachedHistory.count) data points")
                }
                return
            }
        }
        
        // CoinGecko API endpoint for 7-day price history
        let urlString = "https://api.coingecko.com/api/v3/coins/kaspa/market_chart?vs_currency=usd&days=7"
        
        guard let url = URL(string: urlString) else {
            print("❌ Invalid Kaspa CoinGecko history URL")
            return
        }
        
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let prices = json["prices"] as? [[Any]] {
                    
                    // Extract price values from [[timestamp, price]] format
                    let priceHistory = prices.compactMap { priceData -> Double? in
                        guard priceData.count >= 2,
                              let price = priceData[1] as? Double else { return nil }
                        return price
                    }
                    
                    // Ensure we have enough data points and they're reasonable
                    if priceHistory.count >= 5 && priceHistory.allSatisfy({ $0 > 0 }) {
                        await MainActor.run {
                            self.kaspaPriceHistory = priceHistory
                            print("✅ Kaspa price history loaded: \(priceHistory.count) data points")
                            print("📊 Kaspa price range: $\(priceHistory.min() ?? 0) - $\(priceHistory.max() ?? 0)")
                            
                            // Cache the successful response
                            UserDefaults.standard.set(priceHistory, forKey: "cached_kaspa_history")
                            UserDefaults.standard.set(Date(), forKey: "cached_kaspa_history_time")
                        }
                    } else {
                        print("❌ Invalid Kaspa price history data: \(priceHistory)")
                        // Fallback to mock data
                        await MainActor.run {
                            self.kaspaPriceHistory = [0.11, 0.112, 0.115, 0.114, 0.116, 0.118, 0.12]
                        }
                    }
                } else {
                    print("❌ Failed to parse Kaspa CoinGecko history response")
                    // Fallback to mock data
                    await MainActor.run {
                        self.kaspaPriceHistory = [0.11, 0.112, 0.115, 0.114, 0.116, 0.118, 0.12]
                    }
                }
            } else if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 429 {
                print("⚠️ Kaspa CoinGecko history API rate limited (429). Using cached data if available.")
                // Try to use cached data even if expired
                if let cachedHistory = UserDefaults.standard.object(forKey: "cached_kaspa_history") as? [Double] {
                    await MainActor.run {
                        self.kaspaPriceHistory = cachedHistory
                        print("✅ Using expired cached Kaspa history due to rate limit: \(cachedHistory.count) data points")
                    }
                } else {
                    // Fallback to mock data
                    await MainActor.run {
                        self.kaspaPriceHistory = [0.11, 0.112, 0.115, 0.114, 0.116, 0.118, 0.12]
                    }
                }
            } else {
                print("❌ Kaspa CoinGecko history API error: \(response)")
                // Fallback to mock data
                await MainActor.run {
                    self.kaspaPriceHistory = [0.11, 0.112, 0.115, 0.114, 0.116, 0.118, 0.12]
                }
            }
        } catch {
            print("❌ Kaspa CoinGecko history network error: \(error)")
            // Fallback to mock data
            await MainActor.run {
                self.priceHistory = [0.11, 0.112, 0.115, 0.114, 0.116, 0.118, 0.12]
            }
        }
    }
    
    // MARK: - USDT Functions
    private func loadUSDTData() async {
        // Load USDT balance and price
        if walletService.loadAddress() != nil {
            await MainActor.run {
                self.coinBalance = 0.0
            }
            
            // Load real price data from CoinGecko
            await loadUSDTPrice()
            
            // Load price history for chart
            await loadUSDTPriceHistory()
        }
    }
    
    private func loadUSDTPrice() async {
        // Rate limiting: Add delay between API calls
        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 second delay
        
        // Check cache first
        if let cachedPrice = UserDefaults.standard.object(forKey: "cached_usdt_price") as? Double,
           let cachedChange = UserDefaults.standard.object(forKey: "cached_usdt_change") as? Double,
           let cacheTime = UserDefaults.standard.object(forKey: "cached_usdt_time") as? Date {
            
            // Use cache if less than 5 minutes old
            if Date().timeIntervalSince(cacheTime) < 300 {
                await MainActor.run {
                    self.coinPrice = cachedPrice
                    self.coinPriceChange = cachedChange
                    print("✅ Using cached USDT price: $\(cachedPrice) (24h change: \(cachedChange)%)")
                }
                return
            }
        }
        
        // CoinGecko API endpoint for USDT price
        let urlString = "https://api.coingecko.com/api/v3/simple/price?ids=tether&vs_currencies=usd&include_24hr_change=true"
        
        guard let url = URL(string: urlString) else {
            print("❌ Invalid USDT CoinGecko URL")
            return
        }
        
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let tether = json["tether"] as? [String: Any],
                   let usd = tether["usd"] as? Double,
                   let usdChange = tether["usd_24h_change"] as? Double {
                    
                    await MainActor.run {
                        self.coinPrice = usd
                        self.coinPriceChange = usdChange
                        print("✅ USDT price loaded: $\(usd) (24h change: \(usdChange)%)")
                        
                        // Cache the successful response
                        UserDefaults.standard.set(usd, forKey: "cached_usdt_price")
                        UserDefaults.standard.set(usdChange, forKey: "cached_usdt_change")
                        UserDefaults.standard.set(Date(), forKey: "cached_usdt_time")
                    }
                } else {
                    print("❌ Failed to parse USDT CoinGecko response")
                    // Fallback to mock data
                    await MainActor.run {
                        self.coinPrice = 1.0
                        self.coinPriceChange = 0.01
                    }
                }
            } else {
                print("❌ USDT CoinGecko API error: \(response)")
                // Fallback to mock data
                await MainActor.run {
                    self.coinPrice = 1.0
                    self.coinPriceChange = 0.01
                }
            }
        } catch {
            print("❌ USDT CoinGecko network error: \(error)")
            // Fallback to mock data
            await MainActor.run {
                self.coinPrice = 1.0
                self.coinPriceChange = 0.01
            }
        }
    }
    
    private func loadUSDTPriceHistory() async {
        // Rate limiting: Add delay between API calls
        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 second delay
        
        // Check cache first
        if let cachedHistory = UserDefaults.standard.object(forKey: "cached_usdt_history") as? [Double],
           let cacheTime = UserDefaults.standard.object(forKey: "cached_usdt_history_time") as? Date {
            
            // Use cache if less than 10 minutes old
            if Date().timeIntervalSince(cacheTime) < 600 {
                await MainActor.run {
                    self.usdtPriceHistory = cachedHistory
                    print("✅ Using cached USDT history: \(cachedHistory.count) data points")
                }
                return
            }
        }
        
        // CoinGecko API endpoint for 7-day price history
        let urlString = "https://api.coingecko.com/api/v3/coins/tether/market_chart?vs_currency=usd&days=7"
        
        guard let url = URL(string: urlString) else {
            print("❌ Invalid USDT CoinGecko history URL")
            return
        }
        
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let prices = json["prices"] as? [[Any]] {
                    
                    // Extract price values from [[timestamp, price]] format
                    let priceHistory = prices.compactMap { priceData -> Double? in
                        guard priceData.count >= 2,
                              let price = priceData[1] as? Double else { return nil }
                        return price
                    }
                    
                    // Ensure we have enough data points and they're reasonable
                    if priceHistory.count >= 5 && priceHistory.allSatisfy({ $0 > 0 }) {
                        await MainActor.run {
                            self.usdtPriceHistory = priceHistory
                            print("✅ USDT price history loaded: \(priceHistory.count) data points")
                            print("📊 USDT price range: $\(priceHistory.min() ?? 0) - $\(priceHistory.max() ?? 0)")
                            
                            // Cache the successful response
                            UserDefaults.standard.set(priceHistory, forKey: "cached_usdt_history")
                            UserDefaults.standard.set(Date(), forKey: "cached_usdt_history_time")
                        }
        } else {
                        print("❌ Invalid USDT price history data: \(priceHistory)")
                        // Fallback to mock data
                        await MainActor.run {
                            self.usdtPriceHistory = [0.999, 1.001, 0.998, 1.002, 0.999, 1.001, 1.0]
                        }
                    }
                } else {
                    print("❌ Failed to parse USDT CoinGecko history response")
                    // Fallback to mock data
                    await MainActor.run {
                        self.usdtPriceHistory = [0.999, 1.001, 0.998, 1.002, 0.999, 1.001, 1.0]
                    }
                }
            } else {
                print("❌ USDT CoinGecko history API error: \(response)")
                // Fallback to mock data
                await MainActor.run {
                    self.usdtPriceHistory = [0.999, 1.001, 0.998, 1.002, 0.999, 1.001, 1.0]
                }
            }
        } catch {
            print("❌ USDT CoinGecko history network error: \(error)")
            // Fallback to mock data
            await MainActor.run {
                self.usdtPriceHistory = [0.999, 1.001, 0.998, 1.002, 0.999, 1.001, 1.0]
            }
        }
    }
    
    // MARK: - USDC Functions
    private func loadUSDCData() async {
        // Load USDC balance and price
        if walletService.loadAddress() != nil {
            await MainActor.run {
                self.coinBalance = 0.0
            }
            
            // Load real price data from CoinGecko
            await loadUSDCPrice()
            
            // Load price history for chart
            await loadUSDCPriceHistory()
        }
    }
    
    private func loadUSDCPrice() async {
        // Rate limiting: Add delay between API calls
        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 second delay
        
        // Check cache first
        if let cachedPrice = UserDefaults.standard.object(forKey: "cached_usdc_price") as? Double,
           let cachedChange = UserDefaults.standard.object(forKey: "cached_usdc_change") as? Double,
           let cacheTime = UserDefaults.standard.object(forKey: "cached_usdc_time") as? Date {
            
            // Use cache if less than 5 minutes old
            if Date().timeIntervalSince(cacheTime) < 300 {
                await MainActor.run {
                    self.coinPrice = cachedPrice
                    self.coinPriceChange = cachedChange
                    print("✅ Using cached USDC price: $\(cachedPrice) (24h change: \(cachedChange)%)")
                }
                return
            }
        }
        
        // CoinGecko API endpoint for USDC price
        let urlString = "https://api.coingecko.com/api/v3/simple/price?ids=usd-coin&vs_currencies=usd&include_24hr_change=true"
        
        guard let url = URL(string: urlString) else {
            print("❌ Invalid USDC CoinGecko URL")
            return
        }
        
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let usdCoin = json["usd-coin"] as? [String: Any],
                   let usd = usdCoin["usd"] as? Double,
                   let usdChange = usdCoin["usd_24h_change"] as? Double {
                    
                    await MainActor.run {
                        self.coinPrice = usd
                        self.coinPriceChange = usdChange
                        print("✅ USDC price loaded: $\(usd) (24h change: \(usdChange)%)")
                        
                        // Cache the successful response
                        UserDefaults.standard.set(usd, forKey: "cached_usdc_price")
                        UserDefaults.standard.set(usdChange, forKey: "cached_usdc_change")
                        UserDefaults.standard.set(Date(), forKey: "cached_usdc_time")
                    }
            } else {
                    print("❌ Failed to parse USDC CoinGecko response")
                    // Fallback to mock data
                    await MainActor.run {
                        self.coinPrice = 1.0
                        self.coinPriceChange = 0.01
                    }
                }
            } else {
                print("❌ USDC CoinGecko API error: \(response)")
                // Fallback to mock data
                await MainActor.run {
                    self.coinPrice = 1.0
                    self.coinPriceChange = 0.01
                }
            }
        } catch {
            print("❌ USDC CoinGecko network error: \(error)")
            // Fallback to mock data
            await MainActor.run {
                self.coinPrice = 1.0
                self.coinPriceChange = 0.01
            }
        }
    }
    
    private func loadUSDCPriceHistory() async {
        // Rate limiting: Add delay between API calls
        try? await Task.sleep(nanoseconds: 500_000_000) // 0.5 second delay
        
        // Check cache first
        if let cachedHistory = UserDefaults.standard.object(forKey: "cached_usdc_history") as? [Double],
           let cacheTime = UserDefaults.standard.object(forKey: "cached_usdc_history_time") as? Date {
            
            // Use cache if less than 10 minutes old
            if Date().timeIntervalSince(cacheTime) < 600 {
                await MainActor.run {
                    self.usdcPriceHistory = cachedHistory
                    print("✅ Using cached USDC history: \(cachedHistory.count) data points")
                }
            return
            }
        }
        
        // CoinGecko API endpoint for 7-day price history
        let urlString = "https://api.coingecko.com/api/v3/coins/usd-coin/market_chart?vs_currency=usd&days=7"
        
        guard let url = URL(string: urlString) else {
            print("❌ Invalid USDC CoinGecko history URL")
            return
        }
        
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            
            if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let prices = json["prices"] as? [[Any]] {
                    
                    // Extract price values from [[timestamp, price]] format
                    let priceHistory = prices.compactMap { priceData -> Double? in
                        guard priceData.count >= 2,
                              let price = priceData[1] as? Double else { return nil }
                        return price
                    }
                    
                    // Ensure we have enough data points and they're reasonable
                    if priceHistory.count >= 5 && priceHistory.allSatisfy({ $0 > 0 }) {
                        await MainActor.run {
                            self.usdcPriceHistory = priceHistory
                            print("✅ USDC price history loaded: \(priceHistory.count) data points")
                            print("📊 USDC price range: $\(priceHistory.min() ?? 0) - $\(priceHistory.max() ?? 0)")
                            
                            // Cache the successful response
                            UserDefaults.standard.set(priceHistory, forKey: "cached_usdc_history")
                            UserDefaults.standard.set(Date(), forKey: "cached_usdc_history_time")
                        }
                    } else {
                        print("❌ Invalid USDC price history data: \(priceHistory)")
                        // Fallback to mock data
                        await MainActor.run {
                            self.usdcPriceHistory = [0.999, 1.001, 0.998, 1.002, 0.999, 1.001, 1.0]
                        }
                    }
                } else {
                    print("❌ Failed to parse USDC CoinGecko history response")
                    // Fallback to mock data
                    await MainActor.run {
                        self.usdcPriceHistory = [0.999, 1.001, 0.998, 1.002, 0.999, 1.001, 1.0]
                    }
                }
            } else {
                print("❌ USDC CoinGecko history API error: \(response)")
                // Fallback to mock data
                await MainActor.run {
                    self.usdcPriceHistory = [0.999, 1.001, 0.998, 1.002, 0.999, 1.001, 1.0]
                }
            }
        } catch {
            print("❌ USDC CoinGecko history network error: \(error)")
            // Fallback to mock data
            await MainActor.run {
                self.usdcPriceHistory = [0.999, 1.001, 0.998, 1.002, 0.999, 1.001, 1.0]
            }
        }
    }
    
    // MARK: - Helper Functions for Coin Data
    private func getCoinBalance(for coin: String) -> Double {
        if ZeroaDemoMode.isEnabled {
            return ZeroaDemoMode.balance(for: coin)
        }
        switch coin {
        case "Telestai":
            return tlsBalance
        case "Flux":
            return fluxBalance
        default:
            return 0.0
        }
    }
    
    private func getCoinPrice(for coin: String) -> Double {
        if ZeroaDemoMode.isEnabled {
            return ZeroaDemoMode.priceUSD(for: coin)
        }
        switch coin {
        case "Telestai":
            return tlsPrice
        case "Bitcoin", "USDT", "USDC", "Litecoin", "Flux", "Kaspa":
            // Selected-coin price lives in `coinPrice` after that coin's loader runs.
            return selectedCoin == coin ? coinPrice : 0.0
        default:
            return 0.0
        }
    }
    
    private func getCoinPriceChange(for coin: String) -> Double {
        if ZeroaDemoMode.isEnabled {
            return ZeroaDemoMode.change24h(for: coin)
        }
        switch coin {
        case "Telestai":
            return tlsPriceChange
        case "Bitcoin":
            return 2.1 // Mock change
        case "USDT":
            return 0.01 // Mock change
        case "USDC":
            return 0.01 // Mock change
        case "Litecoin":
            return -1.5 // Mock change
        case "Flux":
            return 5.2 // Mock change
        case "Kaspa":
            return 8.7 // Mock change
        default:
            return 0.0
        }
    }

    private func applyDemoMarketData(for coin: String) {
        let balance = ZeroaDemoMode.balance(for: coin)
        let price = ZeroaDemoMode.priceUSD(for: coin)
        let change = ZeroaDemoMode.change24h(for: coin)
        let history = ZeroaDemoMode.history(for: coin)

        coinBalance = balance
        coinPrice = price
        coinPriceChange = change
        priceHistory = history
        isLoadingPrice = false
        isLoadingHistory = false

        switch coin {
        case "Telestai":
            tlsBalance = balance
            tlsPrice = price
            tlsPriceChange = change
            tlsPriceHistory = history
        case "Bitcoin":
            bitcoinPriceHistory = history
        case "Litecoin":
            litecoinPriceHistory = history
        case "Flux":
            fluxBalance = balance
            fluxPriceHistory = history
        case "Kaspa":
            kaspaPriceHistory = history
        case "USDT":
            usdtPriceHistory = history
        case "USDC":
            usdcPriceHistory = history
        default:
            break
        }
    }
    
    // MARK: - LASKO Integration Test
    private func testLASKOIntegration() {
        // Create a test LASKO authentication request via App Groups
        let testRequest = LASKOAuthRequest(
            appName: "LASKO",
            appId: "123",
            permissions: ["post", "read"],
            callbackURL: "lasko://auth/callback",
            username: "LASKO User",
            nonce: nil
        )
        
        // Store the request in App Groups
        AppGroupsService.shared.storeLASKOAuthRequest(testRequest)
        
        print("✅ Test LASKO auth request stored in App Groups")
        
        // Show alert that the test request was created
        alertMessage = "Test LASKO auth request created. Check the authentication UI."
        showAlert = true
    }
    
    // MARK: - App Groups Debug
    private func debugAppGroups() {
        print("🔍 DEBUG: Checking App Groups for LASKO auth request...")
        
        // Test App Groups access
        let appGroupsService = AppGroupsService.shared
        
        // List all keys in App Groups
        if let allKeys = appGroupsService.sharedDefaults?.dictionaryRepresentation().keys {
            print("🔍 DEBUG: All keys in App Groups: \(Array(allKeys))")
        } else {
            print("❌ DEBUG: Cannot access App Groups container")
        }
        
        // Try to get the LASKO auth request
        if let request = appGroupsService.getLASKOAuthRequest() {
            print("✅ DEBUG: Found LASKO auth request: \(request.appName)")
            print("📋 DEBUG: Request permissions: \(request.permissions)")
            alertMessage = "Found LASKO auth request: \(request.appName)"
        } else {
            print("❌ DEBUG: No LASKO auth request found")
            alertMessage = "No LASKO auth request found in App Groups"
        }
        
        // Check if there's a pending request
        let hasPending = appGroupsService.hasPendingAuthRequest()
        print("🔍 DEBUG: Has pending auth request: \(hasPending)")
        
        showAlert = true
    }

    var body: some View {
        Group {
            switch selectedTab {
            case 0:
                ProfileView(path: $path, embeddedInTabs: true)
            case 1:
                if ZeroaFeatureFlags.switchboardEnabled {
                    HybridMessagingView()
                } else {
                    BoardComingSoonView()
                }
            case 3:
                MenuTabView(path: $path, showLogoutAlert: $showLogoutAlert)
            default:
                walletTabContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Look.canvas.ignoresSafeArea())
        // Host the bar in safeAreaInset so every tab's ScrollView gets real bottom inset.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FloatingTabBar(selectedTab: $selectedTab)
        }
        .alert("Success", isPresented: $showAlert) {
            Button("OK") { }
        } message: {
            Text(alertMessage)
        }
        .alert("Logout", isPresented: $showLogoutAlert) {
            Button("Logout", role: .destructive) {
                logout()
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Are you sure you want to logout?")
        }
        .sheet(isPresented: $showHamburgerMenu) {
            HamburgerMenuView(showHamburgerMenu: $showHamburgerMenu, path: $path, showLogoutAlert: $showLogoutAlert)
        }
        .sheet(isPresented: $showSendSheet) {
            SendTransactionView()
        }
        .sheet(isPresented: $showReceiveSheet) {
            ReceiveTransactionView()
        }
        .sheet(isPresented: $showTransactionsSheet) {
            TransactionHistoryView()
        }
        .sheet(isPresented: $showFilter) {
            FilterView(enabledCoins: $enabledCoins, onDismiss: {
                updateFilteredCoins()
            })
        }
        .onAppear {
            initialize()
            setupCompanionTaskListener()
            updateFilteredCoins()
            if selectedTab != 0 && selectedTab != 1 && selectedTab != 3 {
                selectedTab = 2
            }
        }
        .navigationBarHidden(true)
    }

    /// Look-styled wallet home (balance, actions, assets).
    private var walletTabContent: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Wallet")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(Look.ink)
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 18)

                if selectedCoin != "" {
                    LookCard {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(selectedCoin)
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundColor(Look.secondary)
                                Spacer()
                                if isLoadingPrice {
                                    ProgressView().scaleEffect(0.8)
                                }
                            }

                            let selectedCurrency = UserDefaults.standard.string(forKey: "user_currency") ?? "USD"
                            let currencySymbol = getCurrencySymbol(for: selectedCurrency)

                            if coinPrice > 0 {
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    let totalValue = coinBalance * coinPrice
                                    let formattedValue = String(format: "%.2f", totalValue)
                                    let parts = formattedValue.components(separatedBy: ".")
                                    let integerPart = parts[0]
                                    let decimalPart = parts.count > 1 ? parts[1] : "00"
                                    Text("\(currencySymbol)\(formatWithThousandsSeparators(integerPart)).\(decimalPart)")
                                        .font(.system(size: 34, weight: .bold))
                                        .foregroundColor(Look.ink)
                                    if coinPriceChange != 0 {
                                        Image(systemName: coinPriceChange >= 0 ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill")
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundColor(coinPriceChange >= 0 ? Look.up : Look.down)
                                    }
                                }
                            }

                            Text("\(formatCoinBalanceDisplay(coinBalance, coin: selectedCoin)) \(selectedCoin)")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundColor(Look.ink)

                            if !priceHistory.isEmpty {
                                LineChartView(
                                    data: priceHistory,
                                    width: UIScreen.main.bounds.width - 80,
                                    height: 44,
                                    isPositive: coinPriceChange >= 0
                                )
                                .padding(.vertical, 8)
                            }

                            Text("7-Day Price Trend")
                                .font(.system(size: 12))
                                .foregroundColor(Look.secondary)

                            if coinPrice > 0 {
                                Text("$\(String(format: "%.5f", coinPrice)) per \(selectedCoin)")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(Look.gold)
                            }
                        }
                        .padding(16)
                    }
                    .padding(.horizontal, 16)
                }

                HStack(spacing: 12) {
                    SquircleButton(title: "Send", systemImage: "arrow.up") {
                        showSendSheet = true
                    }
                    SquircleButton(title: "Receive", systemImage: "arrow.down") {
                        showReceiveSheet = true
                    }
                    SquircleButton(title: "History", systemImage: "clock.arrow.circlepath", emphasized: true) {
                        showTransactionsSheet = true
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 22)
                .padding(.bottom, 22)

                HStack {
                    Text("Assets")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(Look.ink)
                    Spacer()
                    if ZeroaFeatureFlags.enabledCoinNames.count > 1 {
                        CircleIconButton(systemImage: "line.3.horizontal.decrease") {
                            showFilter = true
                        }
                    }
                }
                .padding(.horizontal, 20)

                LazyVStack(spacing: 0) {
                    ForEach(filteredCoins, id: \.self) { coin in
                        CoinRowView(
                            coin: coin,
                            isSelected: selectedCoin == coin,
                            balance: getCoinBalance(for: coin),
                            price: getCoinPrice(for: coin),
                            priceChange: getCoinPriceChange(for: coin),
                            onTap: {
                                selectedCoin = coin
                                Task { await loadCoinDataAsync() }
                            }
                        )
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, Look.tabBarClearance)
            }
        }
        .background(Look.canvas.ignoresSafeArea())
    }
    
    private func handleCommand(userInput: String = "") {
        // Command handling preserved for future use with AI companion
        // This function can be called from the AI companion interface
        
        // Create enhanced prompt with context
        let enhancedPrompt = """
        You are an AI assistant for a blockchain app. The user has a balance of \(String(format: "%.6f", tlsBalance)) TLS.
        
        User request: \(userInput)
        
        Respond with a JSON object containing:
        - "action": The action to perform (e.g., "add meeting", "open maps", "check balance", "send payment")
        - "parameters": A dictionary of parameters needed for the action
        - "response": A natural language response to the user
        
        Available actions:
        - "add meeting": Schedule a calendar event (requires "title", "start", "end")
        - "open maps": Navigate to a location (requires "location")
        - "open safari": Open a website (requires "url")
        - "open messages": Send a text message (requires "contact", "message")
        - "open phone": Make a phone call (requires "contact")
        - "open mail": Send an email (requires "to", "subject")
        - "open camera": Take a photo
        - "open photos": Open photo gallery
        - "open settings": Open device settings
        - "open notes": Create a note (requires "title", "content")
        - "prioritize messages": Analyze and prioritize messages
        - "tell main stats": Show blockchain statistics
        - "sign message": Sign a message with wallet (requires "message")
        - "check balance": Check current TLS balance
        - "send payment": Send TLS payment (requires "to", "amount")
        
        Use UTC timezone and assume today is 2025-07-15. Return ONLY the JSON object, no additional text or explanation.
        """
        
        print("Sending enhanced AI request: \(enhancedPrompt)")
        NetworkService.shared.getGrokResponse(input: enhancedPrompt) { result in
            print("Enhanced AI result: \(result)")
            switch result {
            case .success(let response):
                print("🤖 AI Response: \(response)")
                // Try to extract JSON from the response (it might contain extra text)
                let cleanResponse = self.extractJSONFromResponse(response)
                do {
                    if let data = cleanResponse.data(using: .utf8),
                       let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let action = json["action"] as? String {
                        print("✅ Parsed action: \(action), json: \(json)")
                        let parameters = json["parameters"] as? [String: Any] ?? [:]
                        print("📋 Parameters: \(parameters)")
                        
                        DispatchQueue.main.async {
                            if let responseText = json["response"] as? String {
                                self.alertMessage = responseText
                                self.showAlert = true
                            }
                            self.handleAction(action: action, parameters: parameters)
                        }
                    } else {
                        print("❌ Failed to parse JSON response")
                        print("📄 Raw response: \(response)")
                        DispatchQueue.main.async {
                            self.alertMessage = "I received a response but couldn't parse it properly."
                            self.showAlert = true
                        }
                    }
                } catch {
                    print("❌ JSON parsing error: \(error)")
                    DispatchQueue.main.async {
                        self.alertMessage = "I received a response but couldn't parse it properly."
                        self.showAlert = true
                    }
                }
            case .failure(let error):
                print("AI request failed: \(error)")
                DispatchQueue.main.async {
                    if let consentError = error as? AIConsentError {
                        self.alertMessage = consentError.localizedDescription
                    } else {
                        self.alertMessage = "I'm sorry, I couldn't process that request. Please try again."
                    }
                    self.showAlert = true
                }
            }
        }
    }
    
    private func updateFilteredCoins() {
        availableCoins = ZeroaFeatureFlags.enabledCoinNames
        filteredCoins = availableCoins.filter { coin in
            ZeroaFeatureFlags.isCoinNameEnabled(coin) && (enabledCoins[coin] ?? true)
        }
        if !ZeroaFeatureFlags.isCoinNameEnabled(selectedCoin) {
            selectedCoin = ZeroaFeatureFlags.enabledCoinNames.first ?? "Telestai"
        }
    }
    
    private func extractJSONFromResponse(_ response: String) -> String {
        // Try to extract JSON from the response (AI might add extra text)
        if let startIndex = response.firstIndex(of: "{"),
           let endIndex = response.lastIndex(of: "}") {
            let jsonStart = response.index(startIndex, offsetBy: 0)
            let jsonEnd = response.index(endIndex, offsetBy: 1)
            return String(response[jsonStart..<jsonEnd])
        }
        return response
    }
    
    private func handleAction(action: String, parameters: [String: Any]) {
        print("🔧 Handling action: \(action) with parameters: \(parameters)")
        
        switch action {
        case "add meeting", "schedule meeting":
            print("📅 Scheduling meeting with parameters: \(parameters)")
            
            // Handle missing parameters with defaults
            let title = parameters["title"] as? String ?? "Meeting"
            let start = parameters["start"] as? String
            let end = parameters["end"] as? String
            
            if let startString = start,
               let startDate = ISO8601DateFormatter().date(from: startString) {
                // If we have a start time, calculate end time (1 hour later if not provided)
                let endDate: Date
                if let endString = end,
                   let parsedEndDate = ISO8601DateFormatter().date(from: endString) {
                    endDate = parsedEndDate
                } else {
                    // Default to 1 hour duration
                    endDate = startDate.addingTimeInterval(3600)
                }
                
                print("✅ Valid meeting parameters, adding to calendar")
                addToCalendar(title: title, start: startDate, end: endDate)
            } else {
                print("❌ Invalid meeting parameters - missing start time")
                alertMessage = "Please specify a meeting time"
                showAlert = true
            }
            
        case "open maps", "navigate to":
            // Handle both single location and start/end locations
            if let location = parameters["location"] as? String {
                openMaps(location: location)
            } else if let startLocation = parameters["start_location"] as? String,
                      let endLocation = parameters["end_location"] as? String {
                // For navigation between two points, use the destination
                openMaps(location: "\(startLocation) to \(endLocation)")
            } else if let endLocation = parameters["end_location"] as? String {
                // If only end location is provided, use that
                openMaps(location: endLocation)
            } else {
                alertMessage = "Please specify a location"
                showAlert = true
            }
            
        case "open safari", "open website", "browse":
            if let url = parameters["url"] as? String {
                openURL(url: url)
            }
            
        case "open messages", "send message", "text":
            if let contact = parameters["contact"] as? String,
               let message = parameters["message"] as? String {
                openMessages(contact: contact, message: message)
            } else {
                alertMessage = "Please specify a contact and message"
                showAlert = true
            }
            
        case "open phone", "call":
            if let contact = parameters["contact"] as? String {
                openPhone(contact: contact)
            } else {
                alertMessage = "Please specify a contact to call"
                showAlert = true
            }
            
        case "open mail", "send email":
            if let to = parameters["to"] as? String {
                let subject = parameters["subject"] as? String ?? "Message from PAAI"
                openMail(to: to, subject: subject)
            } else {
                alertMessage = "Please specify an email address"
                showAlert = true
            }
            
        case "open camera", "take photo":
            openCamera()
            
        case "open photos":
            openPhotos()
            
        case "open settings":
            openSettings()
            
        case "open notes":
            if let title = parameters["title"] as? String,
               let content = parameters["content"] as? String {
                openNotes(title: title, content: content)
            }
            
        case "prioritize messages":
            path.append("prioritization")
            
        case "tell main stats":
            path.append("stats")
            
        case "sign message":
            if let message = parameters["message"] as? String,
               let signature = walletService.signMessage(message) {
                let result = "Message signed successfully: \(signature)"
                alertMessage = result
                showAlert = true
            } else {
                alertMessage = "Failed to sign message"
                showAlert = true
            }
            
        case "check balance":
            Task {
                await tlsService.refreshBalance()
                await MainActor.run {
                    let balance = tlsService.formatBalance(tlsService.currentBalance)
                    alertMessage = "Balance: \(balance)"
                    showAlert = true
                }
            }
            
        case "send payment":
            if let toAddress = parameters["to"] as? String,
               let amountString = parameters["amount"] as? String,
               let amount = Double(amountString) {
                Task {
                    let response = await tlsService.sendPayment(toAddress: toAddress, amount: amount)
                    await MainActor.run {
                        if response.success {
                            alertMessage = "Payment successful! TXID: \(response.txid ?? "Unknown")"
                        } else {
                            alertMessage = "Payment failed: \(response.error ?? "Unknown error")"
                        }
                        showAlert = true
                    }
                }
            }
            
        default:
            print("❌ Unknown action: \(action)")
        }
    }
    
    private func initialize() {
        isInitializing = true
        Task {
            await loadCoinDataAsync()
            isInitializing = false
        }
    }
    
    private func getCurrencySymbol(for currency: String) -> String {
        switch currency {
        case "USD": return "$"
        case "EUR": return "€"
        case "GBP": return "£"
        case "JPY": return "¥"
        case "CAD": return "C$"
        case "AUD": return "A$"
        default: return "$"
        }
    }
    
    private func loadTLSData() async {
        if ZeroaDemoMode.isEnabled {
            await MainActor.run { applyDemoMarketData(for: "Telestai") }
            return
        }

        // Load balance from blockchain
        if let address = walletService.loadAddress(),
           let addressInfo = await tlsService.getAddressInfo(address: address) {
            tlsBalance = addressInfo.balance
        } else {
            tlsBalance = 0.0
        }
        
        // Load real price data from CoinGecko
        await loadCoinGeckoPrice()
        
        // Load price history for chart
        await loadPriceHistory()
        
        isLoadingPrice = false
        isLoadingHistory = false
    }
    
    private func loadCoinGeckoPrice() async {
        isLoadingPrice = true
        
        // Check rate limit first
        if let rateLimitUntil = UserDefaults.standard.object(forKey: "rate_limit_until") as? Date,
           Date() < rateLimitUntil {
            print("⚠️ Rate limit active until \(rateLimitUntil)")
            // Use cached data if available, otherwise fallback
            if let cachedPrice = UserDefaults.standard.object(forKey: "cached_tls_price") as? Double,
               let cachedChange = UserDefaults.standard.object(forKey: "cached_tls_change") as? Double {
                await MainActor.run {
                    self.tlsPrice = cachedPrice
                    self.tlsPriceChange = cachedChange
                    print("✅ Using cached price during rate limit: $\(cachedPrice)")
                }
            } else {
                await MainActor.run {
                    self.tlsPrice = 0.85
                    self.tlsPriceChange = 2.35
                }
            }
            isLoadingPrice = false
            return
        }
        
        // Check cache first
        if let cachedPrice = UserDefaults.standard.object(forKey: "cached_tls_price") as? Double,
           let cachedChange = UserDefaults.standard.object(forKey: "cached_tls_change") as? Double,
           let cacheTime = UserDefaults.standard.object(forKey: "cached_tls_time") as? Date {
            
            // Use cache if less than 5 minutes old
            if Date().timeIntervalSince(cacheTime) < 300 {
                await MainActor.run {
                    self.tlsPrice = cachedPrice
                    self.tlsPriceChange = cachedChange
                    print("✅ Using cached price: $\(cachedPrice) (24h change: \(cachedChange)%)")
                }
                isLoadingPrice = false
                return
            }
        }
        
        // Try to get Telestai price from multiple sources
        await loadTelestaiPriceFromSources()
        isLoadingPrice = false
    }
    
    private func loadTelestaiPriceFromSources() async {
        // Try multiple price sources for Telestai
        let sources = [
            "https://api.coingecko.com/api/v3/simple/price?ids=telestai&vs_currencies=usd&include_24hr_change=true",
            "https://api.coinpaprika.com/v1/tickers/tls-telestai",
            "https://api.coincap.io/v2/assets/telestai"
        ]
        
        for (index, urlString) in sources.enumerated() {
            guard let url = URL(string: urlString) else { continue }
            
            do {
                let (data, response) = try await URLSession.shared.data(from: url)
                
                if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                    // Try to parse the response based on the source
                    if let price = await parseTelestaiPrice(from: data, source: index) {
                        await MainActor.run {
                            self.tlsPrice = price.price
                            self.tlsPriceChange = price.change
                            print("✅ Telestai price loaded from source \(index + 1): $\(price.price) (24h change: \(price.change)%)")
                            
                            // Cache the successful response
                            UserDefaults.standard.set(price.price, forKey: "cached_tls_price")
                            UserDefaults.standard.set(price.change, forKey: "cached_tls_change")
                            UserDefaults.standard.set(Date(), forKey: "cached_tls_time")
                        }
                        return
                    }
                }
            } catch {
                print("❌ Failed to load Telestai price from source \(index + 1): \(error)")
            }
        }
        
        // If all sources fail, use realistic mock data based on market conditions
        print("ℹ️ All Telestai price sources failed - using realistic mock data")
        let mockPrice = Double.random(in: 0.75...0.95)
        let mockChange = Double.random(in: -5.0...8.0)
        
        await MainActor.run {
            self.tlsPrice = mockPrice
            self.tlsPriceChange = mockChange
            print("✅ Using realistic mock Telestai price: $\(mockPrice) (24h change: \(mockChange)%)")
            
            // Cache the mock data
            UserDefaults.standard.set(mockPrice, forKey: "cached_tls_price")
            UserDefaults.standard.set(mockChange, forKey: "cached_tls_change")
            UserDefaults.standard.set(Date(), forKey: "cached_tls_time")
        }
    }
    
    private func parseTelestaiPrice(from data: Data, source: Int) async -> (price: Double, change: Double)? {
        do {
            switch source {
            case 0: // CoinGecko
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let telestai = json["telestai"] as? [String: Any],
                   let usd = telestai["usd"] as? Double,
                   let usdChange = telestai["usd_24h_change"] as? Double {
                    return (usd, usdChange)
                }
            case 1: // Coinpaprika
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let quotes = json["quotes"] as? [String: Any],
                   let usd = quotes["USD"] as? [String: Any],
                   let price = usd["price"] as? Double,
                   let change = usd["change_24h"] as? Double {
                    return (price, change)
                }
            case 2: // CoinCap
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let data = json["data"] as? [String: Any],
                   let priceUsd = data["priceUsd"] as? String,
                   let changePercent24Hr = data["changePercent24Hr"] as? String,
                   let price = Double(priceUsd),
                   let change = Double(changePercent24Hr) {
                    return (price, change)
                }
            default:
                break
            }
        } catch {
            print("❌ Failed to parse Telestai price from source \(source): \(error)")
        }
        return nil
    }
    
    private func loadPriceHistory() async {
        isLoadingHistory = true
        
        // Check cache first
        if let cachedHistory = UserDefaults.standard.object(forKey: "cached_tls_history") as? [Double],
           let cacheTime = UserDefaults.standard.object(forKey: "cached_tls_history_time") as? Date {
            
            // Use cache if less than 10 minutes old
            if Date().timeIntervalSince(cacheTime) < 600 {
                await MainActor.run {
                    self.tlsPriceHistory = cachedHistory
                    print("✅ Using cached TLS history: \(cachedHistory.count) data points")
                }
                isLoadingHistory = false
                return
            }
        }
        
        // Try to get Telestai price history from multiple sources
        await loadTelestaiPriceHistoryFromSources()
        isLoadingHistory = false
    }
    
    private func loadTelestaiPriceHistoryFromSources() async {
        // Try multiple price history sources for Telestai
        let sources = [
            "https://api.coingecko.com/api/v3/coins/telestai/market_chart?vs_currency=usd&days=7",
            "https://api.coinpaprika.com/v1/coins/tls-telestai/ohlcv/historical?days=7",
            "https://api.coincap.io/v2/assets/telestai/history?interval=d1&start=\(Int(Date().timeIntervalSince1970 - 7*24*60*60)*1000)&end=\(Int(Date().timeIntervalSince1970)*1000)"
        ]
        
        for (index, urlString) in sources.enumerated() {
            guard let url = URL(string: urlString) else { continue }
            
            do {
                let (data, response) = try await URLSession.shared.data(from: url)
                
                if let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 {
                    // Try to parse the response based on the source
                    if let history = await parseTelestaiPriceHistory(from: data, source: index) {
                        await MainActor.run {
                            self.tlsPriceHistory = history
                            print("✅ Telestai price history loaded from source \(index + 1): \(history.count) data points")
                            
                            // Cache the successful response
                            UserDefaults.standard.set(history, forKey: "cached_tls_history")
                            UserDefaults.standard.set(Date(), forKey: "cached_tls_history_time")
                        }
                        return
                    }
                }
            } catch {
                print("❌ Failed to load Telestai price history from source \(index + 1): \(error)")
            }
        }
        
        // If all sources fail, generate realistic mock history
        print("ℹ️ All Telestai price history sources failed - using realistic mock data")
        let mockHistory = generateRealisticTelestaiHistory()
        
        await MainActor.run {
            self.tlsPriceHistory = mockHistory
            print("✅ Using realistic mock Telestai history: \(mockHistory.count) data points")
            
            // Cache the mock data
            UserDefaults.standard.set(mockHistory, forKey: "cached_tls_history")
            UserDefaults.standard.set(Date(), forKey: "cached_tls_history_time")
        }
    }
    
    private func parseTelestaiPriceHistory(from data: Data, source: Int) async -> [Double]? {
        do {
            switch source {
            case 0: // CoinGecko
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let prices = json["prices"] as? [[Any]] {
                    return prices.compactMap { priceData -> Double? in
                        guard priceData.count >= 2,
                              let price = priceData[1] as? Double else { return nil }
                        return price
                    }
                }
            case 1: // Coinpaprika
                if let json = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
                    return json.compactMap { candle -> Double? in
                        guard let close = candle["close"] as? Double else { return nil }
                        return close
                    }
                }
            case 2: // CoinCap
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let data = json["data"] as? [[String: Any]] {
                    return data.compactMap { point -> Double? in
                        guard let priceUsd = point["priceUsd"] as? String,
                              let price = Double(priceUsd) else { return nil }
                        return price
                    }
                }
            default:
                break
            }
        } catch {
            print("❌ Failed to parse Telestai price history from source \(source): \(error)")
        }
        return nil
    }
    
    private func generateRealisticTelestaiHistory() -> [Double] {
        // Generate realistic 7-day price history for Telestai
        let basePrice = Double.random(in: 0.75...0.95)
        var history: [Double] = []
        
        for day in 0..<7 {
            let volatility = Double.random(in: -0.05...0.08) // 5% daily volatility
            let trend = Double.random(in: -0.02...0.03) // Slight trend
            let price = basePrice * (1 + Double(day) * trend + volatility)
            history.append(max(0.1, price)) // Ensure price doesn't go negative
        }
        
        return history
    }
    
    private func logout() {
        _ = walletService.keychain.delete(key: "wallet_mnemonic")
        path.removeLast(path.count)
    }
    
    // MARK: - Action Helper Functions
    private func addToCalendar(title: String, start: Date, end: Date) {
        let eventStore = EKEventStore()
        
        // Request calendar access
        eventStore.requestFullAccessToEvents { granted, error in
            DispatchQueue.main.async {
            if granted {
                let event = EKEvent(eventStore: eventStore)
                event.title = title
                event.startDate = start
                event.endDate = end
                event.calendar = eventStore.defaultCalendarForNewEvents
                
                do {
                    try eventStore.save(event, span: .thisEvent)
                        print("✅ Event saved to calendar: \(title)")
                        self.alertMessage = "Meeting scheduled: \(title)"
                        self.showAlert = true
                } catch {
                        print("❌ Failed to save event: \(error)")
                        self.alertMessage = "Failed to schedule meeting"
                        self.showAlert = true
                    }
                } else {
                    print("❌ Calendar access denied")
                    self.alertMessage = "Calendar access required to schedule meetings"
                    self.showAlert = true
                }
            }
        }
    }

    private func openMaps(location: String) {
        let encodedLocation = location.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? location
        if let url = URL(string: "maps://?q=\(encodedLocation)") {
            UIApplication.shared.open(url)
            print("🗺️ Opening maps for: \(location)")
        }
    }

    private func openURL(url: String) {
        var urlString = url
        if !urlString.hasPrefix("http://") && !urlString.hasPrefix("https://") {
            urlString = "https://" + urlString
        }
        
        if let url = URL(string: urlString) {
        UIApplication.shared.open(url)
            print("🌐 Opening URL: \(urlString)")
        }
    }
    
    private func openMessages(contact: String, message: String) {
        let encodedMessage = message.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? message
        if let url = URL(string: "sms:\(contact)&body=\(encodedMessage)") {
            UIApplication.shared.open(url)
            print("💬 Opening messages for: \(contact)")
        }
    }
    
    private func openPhone(contact: String) {
        if let url = URL(string: "tel:\(contact)") {
            UIApplication.shared.open(url)
            print("📞 Opening phone for: \(contact)")
        }
    }
    
    private func openMail(to: String, subject: String) {
        let encodedSubject = subject.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? subject
        if let url = URL(string: "mailto:\(to)?subject=\(encodedSubject)") {
            UIApplication.shared.open(url)
            print("📧 Opening mail for: \(to)")
        }
    }
    
    private func openCamera() {
        // This would typically open the camera app
        print("📷 Camera functionality would open camera app")
        alertMessage = "Camera functionality would open camera app"
        showAlert = true
    }
    
    private func openPhotos() {
        // This would typically open the photos app
        print("🖼️ Photos functionality would open photos app")
        alertMessage = "Photos functionality would open photos app"
        showAlert = true
    }
    
    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
            print("⚙️ Opening settings")
        }
    }
    
    private func openNotes(title: String, content: String) {
        // This would typically open the notes app
        print("📝 Notes functionality would create note: \(title)")
        alertMessage = "Notes functionality would create note: \(title)"
        showAlert = true
    }
    
    private func loadAndPrioritizeMessages() {
        // Mock implementation for message prioritization
        print("📋 Loading and prioritizing messages")
        alertMessage = "Message prioritization feature coming soon"
        showAlert = true
    }
    
    private func fetchBlockchainInfo() {
        // Mock implementation for blockchain stats
        print("📊 Fetching blockchain information")
        alertMessage = "Blockchain statistics feature coming soon"
        showAlert = true
    }
    
    /// Sets up listener for companion task execution requests
    private func setupCompanionTaskListener() {
        NotificationCenter.default.addObserver(
            forName: NSNotification.Name("ExecuteCompanionTask"),
            object: nil,
            queue: .main
        ) { notification in
            if let userInfo = notification.userInfo,
               let action = userInfo["action"] as? String,
               let parameters = userInfo["parameters"] as? [String: Any] {
                self.handleAction(action: action, parameters: parameters)
            }
        }
    }
}

struct LineChartView: View {
    let data: [Double]
    let width: CGFloat
    let height: CGFloat
    let isPositive: Bool
    
    private var isPriceIncreasing: Bool {
        guard data.count >= 2 else { return false }
        return data.last! >= data.first!
    }
    
    var body: some View {
        GeometryReader { geometry in
            Path { path in
                guard data.count > 1 else { 
                    print("⚠️ LineChartView: Not enough data points (\(data.count))")
                    return 
                }
                
                // Validate data
                guard data.allSatisfy({ $0 > 0 }) else {
                    print("⚠️ LineChartView: Invalid data points found: \(data)")
                    return
                }
                
                let stepX = width / CGFloat(data.count - 1)
                let maxValue = data.max() ?? 1
                let minValue = data.min() ?? 0
                let range = maxValue - minValue
                
                print("📊 LineChartView: Drawing chart with \(data.count) points, range: \(minValue)-\(maxValue)")
                
                for (index, value) in data.enumerated() {
                    let x = CGFloat(index) * stepX
                    let normalizedValue = range > 0 ? (value - minValue) / range : 0.5
                    let y = height * (1 - normalizedValue)
                    
                    if index == 0 {
                        path.move(to: CGPoint(x: x, y: y))
                    } else {
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                }
            }
            .stroke(isPositive ? Look.purple : Look.down, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
        }
        .frame(width: width, height: height)
        .onAppear {
            print("📈 LineChartView appeared with \(data.count) data points")
        }
    }
}

// MARK: - Coin Icon Functions (Static)
struct CoinIconHelper {
    static func getCoinIcon(for coin: String) -> Image {
        // First try to use asset catalog images for coins that have them
        if isCustomImage(for: coin) {
            let iconName = getAssetCatalogName(for: coin)
            return Image(iconName)
        }
        
        // Fallback to SF Symbols for coins without custom images
        switch coin {
        case "Telestai":
            return Image(systemName: "network")
        case "Bitcoin":
            return Image(systemName: "bitcoinsign.circle.fill")
        case "USDT":
            return Image(systemName: "dollarsign.circle.fill")
        case "USDC":
            return Image(systemName: "dollarsign.circle")
        case "Litecoin":
            return Image(systemName: "l.square.fill")
        case "Flux":
            return Image(systemName: "bolt.circle.fill")
        case "Kaspa":
            return Image(systemName: "k.square.fill")
        default:
            return Image(systemName: "circle.fill")
        }
    }
    
    static func getCoinIconBackground(for coin: String) -> Color {
        switch coin {
        case "Telestai":
            return Color(hex: "#4f225b").opacity(0.2)
        case "Bitcoin":
            return Color.orange.opacity(0.2)
        case "USDT":
            return Color.green.opacity(0.2)
        case "USDC":
            return Color.blue.opacity(0.2)
        case "Litecoin":
            return Color.gray.opacity(0.2)
        case "Flux":
            return Color.purple.opacity(0.2)
        case "Kaspa":
            return Color.red.opacity(0.2)
        default:
            return DesignSystem.Colors.secondary.opacity(0.2)
        }
    }
    
    static func getCoinIconColor(for coin: String) -> Color {
        switch coin {
        case "Telestai":
            return Color(hex: "#4f225b")
        case "Bitcoin":
            return .orange
        case "USDT":
            return .green
        case "USDC":
            return .blue
        case "Litecoin":
            return .gray
        case "Flux":
            return .purple
        case "Kaspa":
            return .red
        default:
            return DesignSystem.Colors.secondary
        }
    }
    
    static func isCustomImage(for coin: String) -> Bool {
        // Check if coin has a custom image in asset catalog
        switch coin {
        case "Flux", "Kaspa", "Litecoin", "Telestai", "Bitcoin", "USDT", "USDC":
            return true
        default:
            return false
        }
    }
    
    static func getAssetCatalogName(for coin: String) -> String {
        // Map coin names to their asset catalog image names
        switch coin {
        case "Telestai":
            return "TLSIcon"
        case "Bitcoin":
            return "BitcoinIcon"
        case "USDT":
            return "USDTIcon"
        case "USDC":
            return "USDCIcon"
        case "Litecoin":
            return "LitecoinIcon"
        case "Flux":
            return "FluxIcon"
        case "Kaspa":
            return "KaspaIcon"
        default:
            return coin.lowercased() + "Icon"
        }
    }
}

// MARK: - Coin Row View (Trust Wallet Style)
struct CoinRowView: View {
    let coin: String
    let isSelected: Bool
    let balance: Double
    let price: Double
    let priceChange: Double
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: DesignSystem.Spacing.md) {
                // Coin Icon/Logo
                ZStack {
                    Circle()
                        .fill(CoinIconHelper.getCoinIconBackground(for: coin))
                        .frame(width: 24, height: 24)
                    
                    if CoinIconHelper.isCustomImage(for: coin) {
                        // Use custom image from asset catalog
                        CoinIconHelper.getCoinIcon(for: coin)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 20, height: 20)
                    } else {
                        // Use SF Symbol with styling
                        CoinIconHelper.getCoinIcon(for: coin)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(CoinIconHelper.getCoinIconColor(for: coin))
                    }
                }
                
                // Coin Info
                VStack(alignment: .leading, spacing: 2) {
                    Text(coin)
                        .font(DesignSystem.Typography.bodyMedium)
                        .fontWeight(.semibold)
                        .foregroundColor(DesignSystem.Colors.text)
                    
                    Text("\(formatCoinBalanceDisplay(balance, coin: coin)) \(coin)")
                        .font(DesignSystem.Typography.bodySmall)
                        .foregroundColor(DesignSystem.Colors.textSecondary)
                }
                
                Spacer()
                
                // Price Info
                VStack(alignment: .trailing, spacing: 2) {
                    let totalValue = balance * price
                    
                    // Format with thousands separators and 2 decimal places
                    let formattedValue = String(format: "%.2f", totalValue)
                    let parts = formattedValue.components(separatedBy: ".")
                    let integerPart = parts[0]
                    let decimalPart = parts.count > 1 ? parts[1] : "00"
                    
                    let thousandsFormatted = formatWithThousandsSeparators(integerPart)
                    
                    Text("$\(thousandsFormatted).\(decimalPart)")
                        .font(DesignSystem.Typography.bodyMedium)
                        .fontWeight(.semibold)
                        .foregroundColor(DesignSystem.Colors.text)
                    
                    if priceChange != 0 {
                        HStack(spacing: 4) {
                            Image(systemName: priceChange >= 0 ? "arrow.up.right" : "arrow.down.right")
                                .font(.system(size: 10))
                                .foregroundColor(priceChange >= 0 ? .green : .red)
                            
                            Text("\(String(format: "%.1f", abs(priceChange)))%")
                                .font(DesignSystem.Typography.bodySmall)
                                .foregroundColor(priceChange >= 0 ? .green : .red)
                        }
                    }
                }
                
                // Selection Indicator
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundColor(Look.purple)
                }
            }
            .padding(.horizontal, DesignSystem.Spacing.md)
            .padding(.vertical, DesignSystem.Spacing.sm)
            .background(Color.clear)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

/// Legacy wrapper — Look uses FloatingTabBar. Kept for any remaining call sites.
struct BottomNavigationView: View {
    @Binding var selectedTab: Int
    @Binding var showMessaging: Bool
    @Binding var showHamburgerMenu: Bool
    @Binding var path: NavigationPath
    @ObservedObject var themeManager: ThemeManager = .shared

    var body: some View {
        FloatingTabBar(selectedTab: $selectedTab)
    }
}

/// Look Menu tab (Settings, Support, optional AI).
struct MenuTabView: View {
    @Binding var path: NavigationPath
    @Binding var showLogoutAlert: Bool
    @State private var showDeleteAccount = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Menu")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundColor(Look.ink)
                Spacer()
                Button("Logout") { showLogoutAlert = true }
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(Look.purple)
                    .accessibilityIdentifier("menu.logout")
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 12)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 10) {
                    LookCard {
                        VStack(spacing: 0) {
                            if ZeroaFeatureFlags.aiFeaturesEnabled {
                                RowButton(title: "AI Features", icon: "brain.head.profile") {
                                    path.append("ai")
                                }
                            }
                            RowButton(title: "Settings", icon: "gearshape") {
                                path.append("settings")
                            }
                            RowButton(title: "Support & Help", icon: "questionmark.circle") {
                                path.append("support")
                            }
                        }
                    }
                    .padding(.horizontal, 16)

                    LookCard {
                        RowButton(
                            title: "Delete Account",
                            icon: "trash",
                            destructive: true,
                            accessibilityId: "menu.deleteAccountShortcut"
                        ) {
                            showDeleteAccount = true
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)

                    Text("Also available under Menu → Settings → Delete Account.")
                        .font(.system(size: 12))
                        .foregroundColor(Look.secondary)
                        .padding(.horizontal, 24)
                        .padding(.top, 4)
                        .padding(.bottom, Look.tabBarClearance)
                }
                .padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Look.canvas.ignoresSafeArea())
        .sheet(isPresented: $showDeleteAccount) {
            DeleteAccountView {
                path = NavigationPath()
            }
        }
    }
}

struct HamburgerMenuView: View {
    @Binding var showHamburgerMenu: Bool
    @Binding var path: NavigationPath
    @Binding var showLogoutAlert: Bool

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Menu", trailing: "Close", trailingAction: {
                showHamburgerMenu = false
            })
            MenuTabView(path: $path, showLogoutAlert: $showLogoutAlert)
        }
        .background(Look.canvas.ignoresSafeArea())
    }
}

struct MenuButton: View {
    let title: String
    let icon: String
    let action: () -> Void

    var body: some View {
        RowButton(title: title, icon: icon, action: action)
    }
}



// MARK: - Profile View
struct ProfileView: View {
    @Binding var path: NavigationPath
    /// When true, shown as a Look tab (no back chevron; title “Digital Fingerprint”).
    var embeddedInTabs: Bool = false
    @State private var showAlert = false
    @State private var alertMessage = ""
    @State private var isStreaming = false
    @State private var voiceEnabled = false // Disabled by default
    @State private var autoRespond = false
    @State private var profileImage: UIImage?
    @State private var showImagePicker = false
    @State private var displayName = ""
    @State private var userBio = ""
    @State private var userLocation = ""
    @State private var biometricEnabled = true
    @State private var showSessionManagement = false
    @State private var showAnalytics = false
    @State private var selectedLanguage = "English"
    @State private var selectedCurrency = "USD"
    @State private var selectedTheme = "Native"
    @State private var availableLanguages = ["English", "Spanish", "French", "German", "Chinese"]
    @State private var availableCurrencies = ["USD", "EUR", "GBP", "JPY", "CAD", "AUD"]
    @State private var availableThemes = ["Native", "Light", "Dark"]
    @State private var analyticsData: AnalyticsData?
    @State private var activeSessions: [SessionInfo] = []
    @State private var showEditPersonalInfo = false
    @State private var showDeleteAccount = false
    @State private var showLanguagePicker = false
    @State private var showCurrencyPicker = false
    @State private var showThemePicker = false
    @State private var showLogoutConfirm = false
    @StateObject private var localizationManager = LocalizationManager.shared
    @StateObject private var themeManager = ThemeManager.shared
    private let walletService = WalletService.shared
    
    var body: some View {
        VStack(spacing: 0) {
            HStack {
                if !embeddedInTabs {
                    Button(action: {
                        if !path.isEmpty { path.removeLast() }
                    }) {
                        Image(systemName: "chevron.left")
                            .foregroundColor(Look.ink)
                            .font(.system(size: 18, weight: .semibold))
                            .padding(10)
                            .background(Look.wash)
                            .clipShape(Circle())
                    }
                }
                Text(embeddedInTabs ? "Digital Fingerprint" : "Profile")
                    .font(.system(size: embeddedInTabs ? 28 : 22, weight: .bold))
                    .foregroundColor(Look.ink)
                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 8)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    VStack(spacing: 8) {
                        ZStack {
                            Circle()
                                .fill(Look.up)
                                .frame(width: 120, height: 120)
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 72))
                                .foregroundColor(.white)
                        }
                        Text("Active")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(Look.up)
                    }
                    .padding(.top, 8)

                    LookCard {
                        VStack(spacing: 12) {
                            Text(LocalizedString.localized("personal_information"))
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(Look.ink)

                            Button(action: { showImagePicker = true }) {
                                if let profileImage = profileImage {
                                    Image(uiImage: profileImage)
                                        .resizable()
                                        .aspectRatio(contentMode: .fill)
                                        .frame(width: 88, height: 88)
                                        .clipShape(Circle())
                                        .overlay(Circle().stroke(Look.lilac, lineWidth: 2))
                                } else {
                                    Image(systemName: "person.circle.fill")
                                        .font(.system(size: 88))
                                        .foregroundColor(Look.lilac)
                                }
                            }

                            Text(LocalizedString.localized("tap_to_upload_photo"))
                                .font(.system(size: 13))
                                .foregroundColor(Look.secondary)

                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(LocalizedString.localized("display_name"))
                                        .font(.system(size: 12))
                                        .foregroundColor(Look.secondary)
                                    Text(displayName.isEmpty ? LocalizedString.localized("not_set") : displayName)
                                        .font(.system(size: 16, weight: .medium))
                                        .foregroundColor(Look.ink)
                                }
                                Spacer()
                                CircleIconButton(systemImage: "pencil") {
                                    showEditPersonalInfo = true
                                }
                            }

                            if !userBio.isEmpty || !userLocation.isEmpty {
                                VStack(alignment: .leading, spacing: 8) {
                                    if !userBio.isEmpty {
                                        Text(userBio)
                                            .font(.system(size: 14))
                                            .foregroundColor(Look.secondary)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    if !userLocation.isEmpty {
                                        Text(userLocation)
                                            .font(.system(size: 13))
                                            .foregroundColor(Look.secondary)
                                    }
                                }
                            }
                        }
                        .padding(16)
                    }
                    .padding(.horizontal, 16)

                    LookCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Wallet Information")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(Look.ink)

                            Button(action: {
                                if let address = walletService.loadAddress() {
                                    UIPasteboard.general.string = address
                                    alertMessage = "Address copied to clipboard!"
                                    showAlert = true
                                }
                            }) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("TLS Address")
                                        .font(.system(size: 12))
                                        .foregroundColor(Look.secondary)
                                    Text(formatAddress(walletService.loadAddress() ?? ""))
                                        .font(.system(size: 16, weight: .medium, design: .monospaced))
                                        .foregroundColor(Look.ink)
                                    Text("Tap to copy")
                                        .font(.system(size: 12))
                                        .foregroundColor(Look.lilac)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(16)
                    }
                    .padding(.horizontal, 16)

                    LookCard {
                        RowButton(title: "View Usage Analytics", icon: "chart.xyaxis.line") {
                            showAnalytics = true
                        }
                    }
                    .padding(.horizontal, 16)

                    LookCard {
                        RowButton(title: "Delete Account", icon: "trash", destructive: true) {
                            showDeleteAccount = true
                        }
                        .accessibilityIdentifier("profile.deleteAccount")
                    }
                    .padding(.horizontal, 16)

                    Button("Log Out") { showLogoutConfirm = true }
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(Look.down)
                        .padding(.bottom, embeddedInTabs ? Look.tabBarClearance : 24)
                }
            }
        }
        .background(Look.canvas.ignoresSafeArea())
        .navigationBarHidden(true)
        .alert("Log Out", isPresented: $showLogoutConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Log Out", role: .destructive) { logout() }
        } message: {
            Text("Are you sure you want to logout?")
        }
        .alert("Success", isPresented: $showAlert) {
            Button("OK") { }
        } message: {
            Text(alertMessage)
        }
        .sheet(isPresented: $showImagePicker) {
            ImagePicker(selectedImage: $profileImage)
        }
        .sheet(isPresented: $showSessionManagement) {
            SessionManagementView(sessions: $activeSessions)
        }
        .sheet(isPresented: $showAnalytics) {
            AnalyticsView(analyticsData: $analyticsData)
        }
        .sheet(isPresented: $showEditPersonalInfo, onDismiss: saveProfile) {
            EditPersonalInfoView(displayName: $displayName, userBio: $userBio, userLocation: $userLocation)
        }
        .sheet(isPresented: $showDeleteAccount) {
            DeleteAccountView {
                path = NavigationPath()
            }
        }
        .sheet(isPresented: $showLanguagePicker) {
            PreferencePickerView(title: "Language", selection: $selectedLanguage, options: availableLanguages, onSelectionChanged: { newLanguage in
                saveLanguage(newLanguage)
            })
        }
        .sheet(isPresented: $showCurrencyPicker) {
            PreferencePickerView(title: "Currency", selection: $selectedCurrency, options: availableCurrencies, onSelectionChanged: { newCurrency in
                saveCurrency(newCurrency)
            })
        }
        .sheet(isPresented: $showThemePicker) {
            PreferencePickerView(title: "Theme", selection: $selectedTheme, options: availableThemes, onSelectionChanged: { newTheme in
                saveTheme(newTheme)
            })
        }
        .onAppear {
            loadSettings()
        }
    }
    
    private func formatAddress(_ address: String) -> String {
        if address.count > 20 {
            let start = String(address.prefix(10))
            let end = String(address.suffix(10))
            return "\(start)...\(end)"
        }
        return address
    }
    
    private func logout() {
        _ = walletService.keychain.delete(key: "wallet_mnemonic")
        path.removeLast(path.count)
    }
    
    private func testConnection() {
        alertMessage = "Connection test completed successfully!"
        showAlert = true
    }
    
    private func loadSettings() {
        selectedLanguage = UserDefaults.standard.string(forKey: "user_language") ?? "English"
        selectedCurrency = UserDefaults.standard.string(forKey: "user_currency") ?? "USD"
        selectedTheme = UserDefaults.standard.string(forKey: "user_theme") ?? "Native"
        displayName = UserDefaults.standard.string(forKey: "user_display_name") ?? ""
        userBio = UserDefaults.standard.string(forKey: "user_bio") ?? ""
        userLocation = UserDefaults.standard.string(forKey: "user_location") ?? ""
        LocalizationManager.shared.currentLanguage = selectedLanguage
        DesignSystem.updateTheme(selectedTheme)
    }

    private func saveProfile() {
        UserDefaults.standard.set(displayName, forKey: "user_display_name")
        UserDefaults.standard.set(userBio, forKey: "user_bio")
        UserDefaults.standard.set(userLocation, forKey: "user_location")
    }
    
    private func saveLanguage(_ language: String) {
        selectedLanguage = language
        UserDefaults.standard.set(language, forKey: "user_language")
        applyLanguageSettings(language)
    }
    
    private func saveCurrency(_ currency: String) {
        selectedCurrency = currency
        UserDefaults.standard.set(currency, forKey: "user_currency")
        applyCurrencySettings(currency)
    }
    
    private func saveTheme(_ theme: String) {
        selectedTheme = theme
        UserDefaults.standard.set(theme, forKey: "user_theme")
        applyThemeSettings(theme)
    }
    
    private func applyLanguageSettings(_ language: String) {
        // Apply language changes throughout the app
        LocalizationManager.shared.currentLanguage = language
    }
    
    private func applyCurrencySettings(_ currency: String) {
        // Apply currency changes throughout the app
        // Currency changes can be implemented here when needed
    }
    
    private func applyThemeSettings(_ theme: String) {
        // Apply theme changes throughout the app
        DesignSystem.updateTheme(theme)
    }
}

struct MessagesView: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                DesignSystem.Colors.background
                    .ignoresSafeArea()
                
                VStack(spacing: DesignSystem.Spacing.lg) {
                    Text("Messages")
                            .font(DesignSystem.Typography.titleMedium)
                            .foregroundColor(DesignSystem.Colors.text)
                        
                    Text("Messages view coming soon...")
                        .font(DesignSystem.Typography.bodyMedium)
                        .foregroundColor(DesignSystem.Colors.textSecondary)
                }
                .padding(DesignSystem.Spacing.xl)
            }
            .navigationBarHidden(true)
        }
    }
}

struct TransactionsView: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                DesignSystem.Colors.background
                    .ignoresSafeArea()
                
                VStack(spacing: DesignSystem.Spacing.lg) {
                    Text("Transaction History")
                        .font(DesignSystem.Typography.titleMedium)
                        .foregroundColor(DesignSystem.Colors.text)
                    
                    Text("Transaction history coming soon...")
                        .font(DesignSystem.Typography.bodyMedium)
                        .foregroundColor(DesignSystem.Colors.textSecondary)
                }
                .padding(DesignSystem.Spacing.xl)
            }
            .navigationBarHidden(true)
        }
    }
}

struct SendView: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                DesignSystem.Colors.background
                    .ignoresSafeArea()
                
                VStack(spacing: DesignSystem.Spacing.lg) {
                    Text("Send TLS")
                        .font(DesignSystem.Typography.titleMedium)
                        .foregroundColor(DesignSystem.Colors.text)
                    
                    Text("Send functionality coming soon...")
                        .font(DesignSystem.Typography.bodyMedium)
                        .foregroundColor(DesignSystem.Colors.textSecondary)
                }
                .padding(DesignSystem.Spacing.xl)
            }
            .navigationBarHidden(true)
        }
    }
}

struct ReceiveView: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                DesignSystem.Colors.background
                    .ignoresSafeArea()
                
                VStack(spacing: DesignSystem.Spacing.lg) {
                    Text("Receive TLS")
                        .font(DesignSystem.Typography.titleMedium)
                        .foregroundColor(DesignSystem.Colors.text)
                    
                    Text("Receive functionality coming soon...")
                        .font(DesignSystem.Typography.bodyMedium)
                        .foregroundColor(DesignSystem.Colors.textSecondary)
                }
                .padding(DesignSystem.Spacing.xl)
            }
            .navigationBarHidden(true)
        }
    }
}

struct StatsView: View {
    @Binding var path: NavigationPath
    
    var body: some View {
        ZStack {
            DesignSystem.Colors.background
                .ignoresSafeArea()
            
            VStack(spacing: DesignSystem.Spacing.lg) {
                // Header
                HStack {
                    Spacer()
                    
                    Text("Network Stats")
                        .font(DesignSystem.Typography.titleMedium)
                        .foregroundColor(DesignSystem.Colors.text)
                    
                    Spacer()
                }
                .padding(.horizontal, DesignSystem.Spacing.lg)
                .padding(.top, DesignSystem.Spacing.lg)
                
                Spacer()
                
                VStack(spacing: DesignSystem.Spacing.lg) {
                    Image(systemName: "chart.bar.fill")
                        .font(.system(size: 60))
                        .foregroundColor(DesignSystem.Colors.secondary)
                    
                    Text("Coming Soon")
                        .font(DesignSystem.Typography.titleLarge)
                        .foregroundColor(DesignSystem.Colors.text)
                    
                    Text("Network statistics and analytics will be available in a future update.")
                            .font(DesignSystem.Typography.bodyMedium)
                            .foregroundColor(DesignSystem.Colors.textSecondary)
                            .multilineTextAlignment(.center)
                        .padding(.horizontal, DesignSystem.Spacing.lg)
                }
                
                Spacer()
            }
        }
    }
}

struct AIFeaturesView: View {
    @Binding var path: NavigationPath
    @ObservedObject private var aiConsent = AIConsentManager.shared
    @State private var showConsentSheet = false
    
    var body: some View {
        ZStack {
            DesignSystem.Colors.background
                .ignoresSafeArea()
            
            VStack(spacing: DesignSystem.Spacing.lg) {
                HStack {
                    Button(action: {
                        if !path.isEmpty { path.removeLast() }
                    }) {
                        Image(systemName: "chevron.left")
                            .foregroundColor(DesignSystem.Colors.text)
                            .font(.system(size: 20))
                            .padding(DesignSystem.Spacing.sm)
                            .background(DesignSystem.Colors.surface)
                            .clipShape(Circle())
                    }
                    
                    Spacer()
                    
                    Text("AI Features")
                        .font(DesignSystem.Typography.titleMedium)
                        .foregroundColor(DesignSystem.Colors.text)
                    
                    Spacer()
                    
                    Circle()
                        .fill(Color.clear)
                        .frame(width: 44, height: 44)
                }
                .padding(.horizontal, DesignSystem.Spacing.lg)
                .padding(.top, DesignSystem.Spacing.lg)
                
                if aiConsent.needsConsentPrompt {
                    AIConsentView(
                        onAllow: { aiConsent.allow() },
                        onNotNow: { aiConsent.decline() }
                    )
                } else if !aiConsent.canUseAI {
                    VStack(spacing: DesignSystem.Spacing.lg) {
                        AIConsentRequiredBanner {
                            showConsentSheet = true
                        }
                        .padding(.horizontal, DesignSystem.Spacing.lg)
                        Spacer()
                    }
                } else {
                    Spacer()
                    
                    VStack(spacing: DesignSystem.Spacing.lg) {
                        Image(systemName: "brain.head.profile.fill")
                            .font(.system(size: 60))
                            .foregroundColor(DesignSystem.Colors.secondary)
                        
                        Text("Nova AI Companion")
                            .font(DesignSystem.Typography.titleLarge)
                            .foregroundColor(DesignSystem.Colors.text)
                        
                        Text("You’re sharing AI prompts with xAI to power assistant responses. Change this anytime in Settings. Deeper companion chat UI is still rolling out.")
                            .font(DesignSystem.Typography.bodyMedium)
                            .foregroundColor(DesignSystem.Colors.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, DesignSystem.Spacing.lg)
                    }
                    
                    Spacer()
                }
            }
        }
        .sheet(isPresented: $showConsentSheet) {
            AIConsentView(
                onAllow: {
                    aiConsent.allow()
                    showConsentSheet = false
                },
                onNotNow: {
                    aiConsent.decline()
                    showConsentSheet = false
                }
            )
        }
        .onAppear {
            if aiConsent.needsConsentPrompt {
                showConsentSheet = false
            }
        }
    }
}

struct SupportView: View {
    @Binding var path: NavigationPath
    @State private var showBugReport = false
    @State private var bugDescription = ""
    @State private var bugCategory = "General"
    @State private var bugCategories = ["General", "Wallet", "Send or Receive", "Display", "Performance", "Security"]
    
    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Support & Help", back: {
                if !path.isEmpty { path.removeLast() }
            })

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    LookCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Frequently Asked Questions")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(Look.ink)
                            supportFAQ(
                                "How do I create a new account?",
                                "Tap Create New Account on the login screen. Write down your recovery phrase securely."
                            )
                            supportFAQ(
                                "How do I delete my account?",
                                "Open Menu → Settings → Delete Account (or use Delete Account on the Menu tab). Your posts remain as deleted user with your TLS address. On-chain funds are not affected. Back up your recovery phrase first."
                            )
                            supportFAQ(
                                "How do I change my theme?",
                                "Go to Menu → Settings → Preferences → Theme."
                            )
                        }
                        .padding(16)
                    }

                    LookCard {
                        VStack(spacing: 0) {
                            Text("Get Help")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(Look.ink)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 16)
                                .padding(.top, 16)
                            RowButton(title: "Report a Bug", icon: "exclamationmark.triangle.fill") {
                                showBugReport = true
                            }
                            RowButton(title: "Speak with Team", icon: "message.circle.fill") {
                                if let url = URL(string: "https://discord.gg/VmFXfHnZE5") {
                                    UIApplication.shared.open(url)
                                }
                            }
                            RowButton(title: "Email Support", icon: "envelope") {
                                if let url = URL(string: "mailto:support@telestai.com") {
                                    UIApplication.shared.open(url)
                                }
                            }
                            RowButton(title: "Documentation", icon: "doc.text") {
                                if let url = URL(string: "https://docs.telestai.com") {
                                    UIApplication.shared.open(url)
                                }
                            }
                            RowButton(title: "Support page", icon: "safari") {
                                if let url = URL(string: "https://halo.telestai.io/support") {
                                    UIApplication.shared.open(url)
                                }
                            }
                        }
                    }
                }
                .padding(16)
            }
        }
        .background(Look.canvas.ignoresSafeArea())
        .navigationBarHidden(true)
        .sheet(isPresented: $showBugReport) {
            BugReportView(bugDescription: $bugDescription, bugCategory: $bugCategory, bugCategories: bugCategories)
        }
    }

    private func supportFAQ(_ question: String, _ answer: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(question)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(Look.ink)
            Text(answer)
                .font(.system(size: 13))
                .foregroundColor(Look.secondary)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Look.canvas)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct SettingsView: View {
    @Binding var path: NavigationPath
    @State private var selectedTheme = "Light"
    @State private var availableThemes = ["Light", "Dark"]
    @State private var showThemePicker = false
    @State private var showDeleteAccount = false
    @StateObject private var themeManager = ThemeManager.shared
    
    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Settings", back: {
                if !path.isEmpty { path.removeLast() }
            })

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    if ZeroaFeatureFlags.aiFeaturesEnabled {
                        AISettingsConsentCard()
                            .padding(.horizontal, 16)
                    }

                    settingsSection("Account") {
                        RowButton(
                            title: "Delete Account",
                            icon: "trash",
                            destructive: true,
                            accessibilityId: "settings.deleteAccount"
                        ) {
                            showDeleteAccount = true
                        }
                    }

                    settingsSection(LocalizedString.localized("preferences")) {
                        RowButton(title: LocalizedString.localized("theme"), value: selectedTheme) {
                            showThemePicker = true
                        }
                    }
                }
                .padding(.bottom, 24)
            }
        }
        .background(Look.canvas.ignoresSafeArea())
        .navigationBarHidden(true)
        .sheet(isPresented: $showDeleteAccount) {
            DeleteAccountView {
                path = NavigationPath()
            }
        }
        .sheet(isPresented: $showThemePicker) {
            PreferencePickerView(
                title: "Theme",
                selection: $selectedTheme,
                options: availableThemes,
                onSelectionChanged: { theme in
                    themeManager.currentTheme = theme
                }
            )
        }
        .onAppear {
            selectedTheme = UserDefaults.standard.string(forKey: "user_theme") ?? "Light"
        }
    }

    private func settingsSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .tracking(0.8)
                .foregroundColor(Look.secondary)
                .padding(.horizontal, 24)
            LookCard {
                VStack(alignment: .leading, spacing: 0) {
                    content()
                }
                .padding(.vertical, 4)
            }
            .padding(.horizontal, 16)
        }
        .padding(.top, 12)
    }
}

// MARK: - Supporting Views for Profile
struct SessionManagementView: View {
    @Binding var sessions: [SessionInfo]
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                DesignSystem.Colors.background
                    .ignoresSafeArea()
                
                VStack(spacing: DesignSystem.Spacing.lg) {
                    HStack {
                        Button("Close") {
                            dismiss()
                        }
                        .foregroundColor(DesignSystem.Colors.secondary)
                        
                        Spacer()
                        
                        Text("Active Sessions")
                            .font(DesignSystem.Typography.titleMedium)
                            .foregroundColor(DesignSystem.Colors.text)
                        
                        Spacer()
                    }
                    .padding(.horizontal, DesignSystem.Spacing.lg)
                    .padding(.top, DesignSystem.Spacing.lg)
                    
                    if sessions.isEmpty {
                        CardView {
                            VStack(alignment: .leading, spacing: DesignSystem.Spacing.sm) {
                                Text(UIDevice.current.model)
                                    .font(DesignSystem.Typography.bodyMedium)
                                    .foregroundColor(DesignSystem.Colors.text)
                                Text("This is the only signed-in device Zeroa can see.")
                                    .font(DesignSystem.Typography.caption)
                                    .foregroundColor(DesignSystem.Colors.textSecondary)
                            }
                        }
                        .padding(.horizontal, DesignSystem.Spacing.lg)
                    } else {
                        ScrollView {
                            LazyVStack(spacing: DesignSystem.Spacing.md) {
                                ForEach(sessions) { session in
                                    CardView {
                                        VStack(alignment: .leading, spacing: DesignSystem.Spacing.sm) {
                                            HStack {
                                                Image(systemName: "iphone")
                                                    .foregroundColor(DesignSystem.Colors.secondary)
                                                Text(session.deviceName)
                                                    .font(DesignSystem.Typography.bodyMedium)
                                                    .foregroundColor(DesignSystem.Colors.text)
                                                Spacer()
                                                if session.isCurrent {
                                                    Text("Current")
                                                        .font(DesignSystem.Typography.caption)
                                                        .foregroundColor(DesignSystem.Colors.success)
                                                        .padding(.horizontal, DesignSystem.Spacing.sm)
                                                        .padding(.vertical, 2)
                                                        .background(DesignSystem.Colors.success.opacity(0.2))
                                                        .clipShape(RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.small))
                                                } else {
                                                    Text(session.lastActive, style: .relative)
                                                        .font(DesignSystem.Typography.caption)
                                                        .foregroundColor(DesignSystem.Colors.textSecondary)
                                                }
                                            }
                                            
                                            Text("Location: \(session.location)")
                                                .font(DesignSystem.Typography.caption)
                                                .foregroundColor(DesignSystem.Colors.textSecondary)
                                        }
                                    }
                                    .padding(.horizontal, DesignSystem.Spacing.lg)
                                }
                            }
                        }
                    }
                    
                    Spacer()
                }
            }
            .navigationBarHidden(true)
        }
    }
}

struct AnalyticsView: View {
    @Binding var analyticsData: AnalyticsData?
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                DesignSystem.Colors.background
                    .ignoresSafeArea()
                
                VStack(spacing: DesignSystem.Spacing.lg) {
                    HStack {
                        Button("Close") {
                            dismiss()
                        }
                        .foregroundColor(DesignSystem.Colors.secondary)
                        
                        Spacer()
                        
                        Text("Usage Analytics")
                            .font(DesignSystem.Typography.titleMedium)
                            .foregroundColor(DesignSystem.Colors.text)
                        
                        Spacer()
                    }
                    .padding(.horizontal, DesignSystem.Spacing.lg)
                    .padding(.top, DesignSystem.Spacing.lg)
                    
                    ScrollView {
                        VStack(spacing: DesignSystem.Spacing.lg) {
                            if let data = analyticsData {
                                // Transaction Stats
                                CardView {
                                    VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
                                        Text("Transaction Statistics")
                        .font(DesignSystem.Typography.headline)
                        .foregroundColor(DesignSystem.Colors.text)
                    
                    VStack(spacing: DesignSystem.Spacing.sm) {
                                            HStack {
                                                Text("Total Transactions")
                                                    .font(DesignSystem.Typography.bodyMedium)
                                                    .foregroundColor(DesignSystem.Colors.text)
                                                Spacer()
                                                Text("\(data.totalTransactions)")
                                                    .font(DesignSystem.Typography.bodyMedium)
                                                    .foregroundColor(DesignSystem.Colors.secondary)
                                            }
                                            
                                            HStack {
                                                Text("Total Volume")
                                                    .font(DesignSystem.Typography.bodyMedium)
                                                    .foregroundColor(DesignSystem.Colors.text)
                                                Spacer()
                                                Text("\(String(format: "%.2f", data.totalVolume)) TLS")
                                                    .font(DesignSystem.Typography.bodyMedium)
                                                    .foregroundColor(DesignSystem.Colors.secondary)
                                            }
                                            
                                            HStack {
                                                Text("Average Transaction")
                                                    .font(DesignSystem.Typography.bodyMedium)
                                                    .foregroundColor(DesignSystem.Colors.text)
                                                Spacer()
                                                Text("\(String(format: "%.2f", data.averageTransactionSize)) TLS")
                                                    .font(DesignSystem.Typography.bodyMedium)
                                                    .foregroundColor(DesignSystem.Colors.secondary)
                                            }
                                        }
                                    }
                                }
                                .padding(.horizontal, DesignSystem.Spacing.lg)
                                
                                // Usage Stats
                                CardView {
                                    VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
                                        Text("Usage Statistics")
                                            .font(DesignSystem.Typography.headline)
                                            .foregroundColor(DesignSystem.Colors.text)
                                        
                                        VStack(spacing: DesignSystem.Spacing.sm) {
                                            HStack {
                                                Text("Daily Active Minutes")
                                                    .font(DesignSystem.Typography.bodyMedium)
                                                    .foregroundColor(DesignSystem.Colors.text)
                                                Spacer()
                                                Text("\(data.dailyActiveMinutes)")
                                                    .font(DesignSystem.Typography.bodyMedium)
                                                    .foregroundColor(DesignSystem.Colors.secondary)
                                            }
                                            
                                            HStack {
                                                Text("Most Used Feature")
                                                    .font(DesignSystem.Typography.bodyMedium)
                                                    .foregroundColor(DesignSystem.Colors.text)
                                                Spacer()
                                                Text(data.mostUsedFeatures.first?.key ?? "N/A")
                                                    .font(DesignSystem.Typography.bodyMedium)
                                                    .foregroundColor(DesignSystem.Colors.secondary)
                                            }
                                        }
                                    }
                                }
                                .padding(.horizontal, DesignSystem.Spacing.lg)
                            } else {
                                CardView {
                                    VStack(spacing: DesignSystem.Spacing.md) {
                                        Image(systemName: "chart.bar.fill")
                                            .font(.system(size: 40))
                                            .foregroundColor(DesignSystem.Colors.secondary)
                                        
                                        Text("No Analytics Data")
                                            .font(DesignSystem.Typography.headline)
                                            .foregroundColor(DesignSystem.Colors.text)
                                        
                                        Text("Analytics data will appear here as you use the app")
                                            .font(DesignSystem.Typography.bodyMedium)
                                            .foregroundColor(DesignSystem.Colors.textSecondary)
                                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.horizontal, DesignSystem.Spacing.lg)
                            }
                        }
                        .padding(.vertical, DesignSystem.Spacing.lg)
                    }
                }
            }
            .navigationBarHidden(true)
        }
    }
}

struct BugReportView: View {
    @Binding var bugDescription: String
    @Binding var bugCategory: String
    let bugCategories: [String]
    @Environment(\.dismiss) private var dismiss
    @State private var showSuccessAlert = false
    
    var body: some View {
        NavigationView {
            ZStack {
                DesignSystem.Colors.background
                    .ignoresSafeArea()
                
                VStack(spacing: DesignSystem.Spacing.lg) {
                    HStack {
                        Button("Cancel") {
                            dismiss()
                        }
                        .foregroundColor(DesignSystem.Colors.secondary)
                
                Spacer()
                        
                        Text("Report Bug")
                            .font(DesignSystem.Typography.titleMedium)
                            .foregroundColor(DesignSystem.Colors.text)
                        
                        Spacer()
                        
                        Button("Submit") {
                            submitBugReport()
                        }
                        .foregroundColor(DesignSystem.Colors.secondary)
                        .disabled(bugDescription.isEmpty)
                    }
                    .padding(.horizontal, DesignSystem.Spacing.lg)
                    .padding(.top, DesignSystem.Spacing.lg)
                    
                    ScrollView {
                        VStack(spacing: DesignSystem.Spacing.lg) {
                            // Category Selection
                            CardView {
                                VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
                                    Text("Bug Category")
                                        .font(DesignSystem.Typography.headline)
                                        .foregroundColor(DesignSystem.Colors.text)
                                    
                                    Picker("Category", selection: $bugCategory) {
                                        ForEach(bugCategories, id: \.self) { category in
                                            Text(category).tag(category)
                                        }
                                    }
                                    .pickerStyle(MenuPickerStyle())
                                }
                            }
                            .padding(.horizontal, DesignSystem.Spacing.lg)
                            
                            // Bug Description
                            CardView {
                                VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
                                    Text("Bug Description")
                                        .font(DesignSystem.Typography.headline)
                                        .foregroundColor(DesignSystem.Colors.text)
                                    
                                    TextField("Describe the issue in detail...", text: $bugDescription, axis: .vertical)
                                        .textFieldStyle(RoundedBorderTextFieldStyle())
                                        .lineLimit(5...10)
                                        .font(DesignSystem.Typography.bodyMedium)
                                }
                            }
                            .padding(.horizontal, DesignSystem.Spacing.lg)
                            
                            // Additional Info
                            CardView {
                                VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
                                    Text("Additional Information")
                                        .font(DesignSystem.Typography.headline)
                                        .foregroundColor(DesignSystem.Colors.text)
                                    
                                    VStack(alignment: .leading, spacing: DesignSystem.Spacing.sm) {
                                        Text("• Please include steps to reproduce the issue")
                                            .font(DesignSystem.Typography.caption)
                                            .foregroundColor(DesignSystem.Colors.textSecondary)
                                        
                                        Text("• Describe what you expected to happen")
                                            .font(DesignSystem.Typography.caption)
                                            .foregroundColor(DesignSystem.Colors.textSecondary)
                                        
                                        Text("• Include any error messages you saw")
                                            .font(DesignSystem.Typography.caption)
                                            .foregroundColor(DesignSystem.Colors.textSecondary)
                                    }
                                }
                            }
                            .padding(.horizontal, DesignSystem.Spacing.lg)
                        }
                        .padding(.vertical, DesignSystem.Spacing.lg)
                    }
            }
        }
        .navigationBarHidden(true)
            .alert("Bug Report Submitted", isPresented: $showSuccessAlert) {
                Button("OK") {
                    dismiss()
                }
        } message: {
                Text("Thank you for your feedback. We'll review your report and get back to you soon.")
            }
        }
    }
    
    private func submitBugReport() {
        let subject = "Zeroa bug report (\(bugCategory))"
        let body = bugDescription
        let allowed = CharacterSet.urlQueryAllowed
        let encodedSubject = subject.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
        let encodedBody = body.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
        if let url = URL(string: "mailto:support@telestai.com?subject=\(encodedSubject)&body=\(encodedBody)") {
            UIApplication.shared.open(url)
        }
        dismiss()
    }
}

struct EditPersonalInfoView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var displayName: String
    @Binding var userBio: String
    @Binding var userLocation: String
    
    var body: some View {
        NavigationView {
            ZStack {
                DesignSystem.Colors.background
                    .ignoresSafeArea()
                
                VStack(spacing: DesignSystem.Spacing.lg) {
                    HStack {
                        Button("Cancel") {
                            dismiss()
                        }
                        .foregroundColor(DesignSystem.Colors.secondary)
                        
                        Spacer()
                        
                        Text("Edit Personal Info")
                            .font(DesignSystem.Typography.titleMedium)
                            .foregroundColor(DesignSystem.Colors.text)
                        
                        Spacer()
                        
                        Button("Save") {
                            dismiss()
                        }
                        .foregroundColor(DesignSystem.Colors.secondary)
                    }
                    .padding(.horizontal, DesignSystem.Spacing.lg)
                    .padding(.top, DesignSystem.Spacing.lg)
                    
                    ScrollView {
                        VStack(spacing: DesignSystem.Spacing.lg) {
                            CardView {
                                VStack(alignment: .leading, spacing: DesignSystem.Spacing.md) {
                                    Text("Personal Information")
                                        .font(DesignSystem.Typography.headline)
                                        .foregroundColor(DesignSystem.Colors.text)
                                    
                                    VStack(spacing: DesignSystem.Spacing.md) {
                                        InputField("Display Name", text: $displayName)
                                            .textFieldStyle(RoundedBorderTextFieldStyle())
                                        
                                        InputField("Bio", text: $userBio)
                                            .textFieldStyle(RoundedBorderTextFieldStyle())
                                        
                                        InputField("Location", text: $userLocation)
                                            .textFieldStyle(RoundedBorderTextFieldStyle())
                                    }
                                }
                            }
                            .padding(.horizontal, DesignSystem.Spacing.lg)
                        }
                        .padding(.vertical, DesignSystem.Spacing.lg)
                    }
                }
            }
            .navigationBarHidden(true)
        }
    }
}

// MARK: - Image Picker
struct ImagePicker: UIViewControllerRepresentable {
    @Binding var selectedImage: UIImage?
    @Environment(\.dismiss) private var dismiss
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        picker.sourceType = .photoLibrary
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker
        
        init(_ parent: ImagePicker) {
            self.parent = parent
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.selectedImage = image
            }
            parent.dismiss()
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

// MARK: - Additional Views
struct PrioritizationView: View {
    let messages: [Message]
    @Binding var path: NavigationPath
    
    var body: some View {
        ZStack {
            DesignSystem.Colors.background
                .ignoresSafeArea()
            
            VStack(spacing: DesignSystem.Spacing.lg) {
                HStack {
                    Button("Back") {
                        path.removeLast()
                    }
                    .foregroundColor(DesignSystem.Colors.secondary)
                    
                    Spacer()
                    
                Text("Message Prioritization")
                    .font(DesignSystem.Typography.titleMedium)
                    .foregroundColor(DesignSystem.Colors.text)
                
                Spacer()
                }
                .padding(.horizontal, DesignSystem.Spacing.lg)
                .padding(.top, DesignSystem.Spacing.lg)
                
                Text("Message prioritization coming soon...")
                    .font(DesignSystem.Typography.bodyMedium)
                    .foregroundColor(DesignSystem.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                
                Spacer()
            }
        }
        .navigationBarHidden(true)
    }
}

struct UserPortalView: View {
    @Binding var path: NavigationPath
    
    var body: some View {
        ZStack {
            DesignSystem.Colors.background
                .ignoresSafeArea()
            
            VStack(spacing: DesignSystem.Spacing.lg) {
                HStack {
                    Button("Back") {
                        path.removeLast()
                    }
                    .foregroundColor(DesignSystem.Colors.secondary)
                    
                    Spacer()
                    
                    Text("User Portal")
                    .font(DesignSystem.Typography.titleMedium)
                    .foregroundColor(DesignSystem.Colors.text)
                
                Spacer()
                }
                .padding(.horizontal, DesignSystem.Spacing.lg)
                .padding(.top, DesignSystem.Spacing.lg)
                
                Text("User portal coming soon...")
                    .font(DesignSystem.Typography.bodyMedium)
                    .foregroundColor(DesignSystem.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                
                Spacer()
            }
        }
        .navigationBarHidden(true)
    }
}

struct SubscriptionView: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
        ZStack {
            DesignSystem.Colors.background
                .ignoresSafeArea()
            
                VStack(spacing: DesignSystem.Spacing.xl) {
                    Image(systemName: "lock.shield")
                        .font(.system(size: 60))
                        .foregroundColor(DesignSystem.Colors.secondary)
                    
                    Text("Subscriptions")
                    .font(DesignSystem.Typography.titleMedium)
                    .foregroundColor(DesignSystem.Colors.text)

                    Text("Zeroa does not sell a subscription in this version.")
                        .font(DesignSystem.Typography.bodyMedium)
                        .foregroundColor(DesignSystem.Colors.textSecondary)
                        .multilineTextAlignment(.center)
                    
                    VStack(spacing: DesignSystem.Spacing.md) {
                        PrimaryButton("Close", isLoading: false) {
                            dismiss()
                        }
                    }
                }
                .padding(DesignSystem.Spacing.xl)
            }
            .navigationBarHidden(true)
        }
    }
}

// MARK: - Preference Picker View
struct PreferencePickerView: View {
    let title: String
    @Binding var selection: String
    let options: [String]
    let onSelectionChanged: ((String) -> Void)?
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                DesignSystem.Colors.background
                    .ignoresSafeArea()
                
                VStack(spacing: DesignSystem.Spacing.lg) {
                    HStack {
                        Button("Cancel") {
                            dismiss()
                        }
                        .foregroundColor(DesignSystem.Colors.secondary)
                
                Spacer()
                
                        Text(title)
                            .font(DesignSystem.Typography.titleMedium)
                            .foregroundColor(DesignSystem.Colors.text)
                        
                        Spacer()
                        
                        Button("Done") {
                            dismiss()
                        }
                        .foregroundColor(DesignSystem.Colors.secondary)
                    }
                    .padding(.horizontal, DesignSystem.Spacing.lg)
                    .padding(.top, DesignSystem.Spacing.lg)
                    
                    ScrollView {
                        VStack(spacing: DesignSystem.Spacing.sm) {
                            ForEach(options, id: \.self) { option in
                                Button(action: {
                                    selection = option
                                    onSelectionChanged?(option)
                                    dismiss()
                                }) {
                                    HStack {
                                        Text(option)
                    .font(DesignSystem.Typography.bodyMedium)
                                            .foregroundColor(DesignSystem.Colors.text)
                
                Spacer()
                                        
                                        if selection == option {
                                            Image(systemName: "checkmark")
                                                .foregroundColor(DesignSystem.Colors.secondary)
                                        }
                                    }
                                    .padding(DesignSystem.Spacing.md)
                                    .background(selection == option ? DesignSystem.Colors.secondary.opacity(0.1) : DesignSystem.Colors.surface)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                            }
                        }
                        .padding(.horizontal, DesignSystem.Spacing.lg)
                    }
            }
        }
        .navigationBarHidden(true)
        }
    }
}

// MARK: - Menu Item View
struct MenuItemView: View {
    let icon: String
    let title: String
    let subtitle: String
    let color: Color
    
    var body: some View {
        HStack(spacing: DesignSystem.Spacing.md) {
            ZStack {
                Circle()
                    .fill(color)
                    .frame(width: 50, height: 50)
                
                Image(systemName: icon)
                    .font(.system(size: 24))
                    .foregroundColor(.white)
            }
            
            VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                Text(title)
                    .font(DesignSystem.Typography.titleSmall)
                    .foregroundColor(DesignSystem.Colors.text)
                
                Text(subtitle)
                    .font(DesignSystem.Typography.bodyMedium)
                    .foregroundColor(DesignSystem.Colors.textSecondary)
            }
            
            Spacer()
            
            Image(systemName: "chevron.right")
                .font(.system(size: 16))
                .foregroundColor(DesignSystem.Colors.textSecondary)
        }
        .padding(DesignSystem.Spacing.md)
        .background(DesignSystem.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: DesignSystem.CornerRadius.medium))
    }
}

// MARK: - Menu View
struct MenuView: View {
    @Binding var path: NavigationPath
    @State private var showLogoutAlert = false
    @StateObject private var themeManager = ThemeManager.shared
    
    var body: some View {
        ZStack {
            DesignSystem.Colors.background
                .ignoresSafeArea()
            
            VStack(spacing: DesignSystem.Spacing.xl) {
                // Header
                VStack(spacing: DesignSystem.Spacing.md) {
                    Text("Menu")
                        .font(DesignSystem.Typography.titleLarge)
                        .foregroundColor(DesignSystem.Colors.text)
                    
                    Text("Wallet settings")
                        .font(DesignSystem.Typography.bodyMedium)
                        .foregroundColor(DesignSystem.Colors.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, DesignSystem.Spacing.xxl)
                
                // Menu Items
                VStack(spacing: DesignSystem.Spacing.md) {
                    if ZeroaFeatureFlags.switchboardEnabled {
                        NavigationLink(destination: HybridMessagingView()) {
                            MenuItemView(
                                icon: "network",
                                title: "Hybrid Messaging",
                                subtitle: "P2P + Layer 2 + Blockchain",
                                color: .purple
                            )
                        }
                        .accessibilityIdentifier("menu.hybridMessaging")
                    }
                    
                    // Settings
                    NavigationLink(destination: SettingsView(path: $path)) {
                        MenuItemView(
                            icon: "gearshape",
                            title: "Settings",
                            subtitle: "AI Status, Security & Preferences",
                            color: .blue
                        )
                    }
                    
                    // Support & Help
                    NavigationLink(destination: SupportView(path: $path)) {
                        MenuItemView(
                            icon: "questionmark.circle",
                            title: "Support & Help",
                            subtitle: "Get help and report issues",
                            color: .green
                        )
                    }
                    
                    // Log Out
                    Button(action: {
                        showLogoutAlert = true
                    }) {
                        MenuItemView(
                            icon: "rectangle.portrait.and.arrow.right",
                            title: "Log Out",
                            subtitle: "Sign out of your account",
                            color: .red
                        )
                    }
                }
                .padding(.horizontal, DesignSystem.Spacing.lg)
                
                Spacer()
            }
        }
        .alert("Log Out", isPresented: $showLogoutAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Log Out", role: .destructive) {
                logout()
            }
        } message: {
            Text("Are you sure you want to log out?")
        }
    }
    
    private func logout() {
        WalletService.shared.clear()
        path = NavigationPath()
    }
}

// MARK: - Filter View
struct FilterView: View {
    @Binding var enabledCoins: [String: Bool]
    let onDismiss: () -> Void
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ZStack {
                DesignSystem.Colors.background
                    .ignoresSafeArea()
                
                VStack(spacing: DesignSystem.Spacing.lg) {
                    // Header
                    HStack {
                        Button("Cancel") {
                            dismiss()
                        }
                        .foregroundColor(DesignSystem.Colors.secondary)
                        
                        Spacer()
                        
                        Text("Filter Assets")
                            .font(DesignSystem.Typography.titleMedium)
                            .foregroundColor(DesignSystem.Colors.text)
                        
                        Spacer()
                        
                        Button("Done") {
                            onDismiss()
                            dismiss()
                        }
                        .foregroundColor(DesignSystem.Colors.secondary)
                    }
                    .padding(.horizontal, DesignSystem.Spacing.lg)
                    .padding(.top, DesignSystem.Spacing.lg)
                    
                    // Filter Options
                    ScrollView {
                        VStack(spacing: DesignSystem.Spacing.md) {
                            ForEach(ZeroaFeatureFlags.enabledCoinNames.sorted(), id: \.self) { coin in
                                HStack {
                                    // Coin Icon
                                    ZStack {
                                        Circle()
                                            .fill(CoinIconHelper.getCoinIconBackground(for: coin))
                                            .frame(width: 40, height: 40)
                                        
                                        if CoinIconHelper.isCustomImage(for: coin) {
                                            CoinIconHelper.getCoinIcon(for: coin)
                                                .resizable()
                                                .aspectRatio(contentMode: .fit)
                                                .frame(width: 24, height: 24)
                                        } else {
                                            CoinIconHelper.getCoinIcon(for: coin)
                                                .font(.system(size: 16, weight: .medium))
                                                .foregroundColor(CoinIconHelper.getCoinIconColor(for: coin))
                                        }
                                    }
                                    
                                    // Coin Name
                                    Text(coin)
                                        .font(DesignSystem.Typography.bodyMedium)
                                        .foregroundColor(DesignSystem.Colors.text)
                                    
                                    Spacer()
                                    
                                    // Toggle Switch
                                    Toggle("", isOn: Binding(
                                        get: { enabledCoins[coin] ?? true },
                                        set: { enabledCoins[coin] = $0 }
                                    ))
                                    .toggleStyle(SwitchToggleStyle(tint: Look.purple))
                                }
                                .padding(.horizontal, DesignSystem.Spacing.lg)
                                .padding(.vertical, DesignSystem.Spacing.sm)
                                .background(Look.wash)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }
                        .padding(.horizontal, DesignSystem.Spacing.lg)
                    }
                }
            }
        }
        .navigationBarHidden(true)
    }
}

