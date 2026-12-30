import SwiftUI

struct ContentView: View {
    @EnvironmentObject var laskoService: LASKOService
    @EnvironmentObject private var authUIState: AuthUIState
    @StateObject private var shell = LookShellState()
    @State private var showApprovalSheet = false

    /// Demo / screenshot mode can auto-enter the feed; welcome-only arg keeps the landing screen.
    private var welcomeOnlyForScreenshots: Bool {
        ProcessInfo.processInfo.arguments.contains("-UI_TEST_WELCOME_ONLY")
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            if shell.hasEnteredApp {
                DashboardHost()
                    .environmentObject(shell)
                    .transition(.opacity)
            } else {
                LookWelcomeView(
                    showApprovalSheet: $showApprovalSheet,
                    onEnterAuthenticated: {
                        shell.enterAsMember()
                    },
                    onEnterGuest: {
                        shell.enterAsGuest()
                        if LASKOService.isScreenshotDemoMode {
                            laskoService.loadMockData()
                        } else {
                            Task { await laskoService.fetchPosts() }
                        }
                    }
                )
                .transition(.opacity)
            }

            if let toast = shell.toast {
                ToastBanner(text: toast)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(2)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: shell.hasEnteredApp)
        .preferredColorScheme(.light)
        .environmentObject(shell)
        .onAppear {
            // Screenshot demo: stay on welcome unless the UI test taps Join / Guest.
            // (Zeroa Look used a separate WELCOME_ONLY flag for the same reason.)
            if LASKOService.isScreenshotDemoMode && !welcomeOnlyForScreenshots {
                // Leave hasEnteredApp false so 01-welcome can be captured first.
            }
        }
        .onChange(of: laskoService.isAuthenticatedWithZeroa, initial: false) { _, isAuthed in
            if isAuthed {
                DispatchQueue.main.async {
                    authUIState.step = .approved
                    if !welcomeOnlyForScreenshots {
                        shell.enterAsMember()
                    }
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .laskoDidDeleteAccount)) { _ in
            shell.leaveToWelcome()
            authUIState.step = .idle
        }
        .sheet(isPresented: $showApprovalSheet) {
            ZeroaApprovalSheet()
                .environmentObject(laskoService)
                .environmentObject(authUIState)
        }
    }
}

// MARK: - Welcome (Look)

struct LookWelcomeView: View {
    @EnvironmentObject var laskoService: LASKOService
    @EnvironmentObject private var authUIState: AuthUIState
    @Binding var showApprovalSheet: Bool
    var onEnterAuthenticated: () -> Void
    var onEnterGuest: () -> Void

    var body: some View {
        ZStack {
            Look.welcomeCharcoal.ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()
                VStack(spacing: 18) {
                    Image("LaskoWelcomeLockup")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: 240)
                        .frame(height: 176)
                        .shadow(color: Look.orange.opacity(0.28), radius: 15, y: 8)
                        .accessibilityLabel("LASKO")

                    Text("The social home your community can actually keep.")
                        .font(LaskoFont.body(16))
                        .foregroundColor(.white.opacity(0.7))
                        .tracking(0.4)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                        .accessibilityIdentifier("welcome.tagline")

                    authStatusBadge
                }
                Spacer()

                VStack(spacing: 12) {
                    FillButton(
                        title: joinButtonTitle,
                        isLoading: authUIState.step == .waiting
                    ) {
                        if laskoService.isAuthenticatedWithZeroa || LASKOService.isScreenshotDemoMode {
                            onEnterAuthenticated()
                        } else {
                            DispatchQueue.main.async {
                                authUIState.step = .waiting
                                showApprovalSheet = true
                            }
                            laskoService.requestZeroaAuthentication()
                        }
                    }
                    .accessibilityIdentifier("welcome.join")
                    .disabled(authUIState.step == .waiting)

                    if LASKOFeatureFlags.guestBrowseEnabled {
                        WelcomeOutlineButton(title: "Guest") {
                            onEnterGuest()
                        }
                        .accessibilityIdentifier("welcome.guest")

                        Text("Look around with no identity. Public posts only.")
                            .font(LaskoFont.caption(12))
                            .foregroundColor(.white.opacity(0.55))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 8)
                    }

                    Text("Zero tolerance for objectionable content or abusive users. Report and block tools are built into every post.")
                        .font(LaskoFont.caption(11))
                        .foregroundColor(.white.opacity(0.55))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 8)
                        .padding(.top, 4)

                    telestaiFooter
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 28)
            }
        }
    }

    private var joinButtonTitle: String {
        if laskoService.isAuthenticatedWithZeroa || LASKOService.isScreenshotDemoMode {
            return "Join as me"
        }
        if authUIState.step == .waiting {
            return "Waiting for Zeroa…"
        }
        return "Join as me"
    }

    @ViewBuilder
    private var authStatusBadge: some View {
        if laskoService.isAuthenticatedWithZeroa || LASKOService.isScreenshotDemoMode {
            HStack {
                Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
                Text("Connected to Zeroa")
                    .foregroundColor(.green)
                    .font(LaskoFont.bodyMedium(14))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.green.opacity(0.2))
            .clipShape(Capsule())
        } else if authUIState.step == .waiting {
            HStack {
                ProgressView().tint(.orange)
                Text("Waiting for Zeroa approval…")
                    .foregroundColor(.orange)
                    .font(LaskoFont.bodyMedium(14))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.orange.opacity(0.2))
            .clipShape(Capsule())
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    laskoService.checkForAuthResponse()
                }
            }
        } else if authUIState.step == .approved {
            HStack {
                Image(systemName: "checkmark.seal.fill").foregroundColor(.green)
                Text("Approved")
                    .foregroundColor(.green)
                    .font(LaskoFont.bodyMedium(14))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(Color.green.opacity(0.2))
            .clipShape(Capsule())
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    onEnterAuthenticated()
                }
            }
        }
    }

    private var telestaiFooter: some View {
        VStack(spacing: 6) {
            Text("Part of the Telestai Ecosystem")
                .font(LaskoFont.caption(12))
                .foregroundColor(.white.opacity(0.6))
                .multilineTextAlignment(.center)
            Image("TelestaiLogo")
                .resizable()
                .renderingMode(.original)
                .aspectRatio(contentMode: .fit)
                .frame(width: 30, height: 30)
                .opacity(0.95)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 16)
    }
}

// MARK: - Shared helpers (editors, composer stubs, reward)

struct TelestaiRewardActionButton: View {
    @State private var showReward = false
    private let gold = Color(red: 156 / 255, green: 152 / 255, blue: 118 / 255)
    @State private var isActive = false

    var body: some View {
        HStack(spacing: 6) {
            Button(action: {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                    showReward = true
                }
                isActive = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                    withAnimation(.easeOut(duration: 0.2)) {
                        showReward = false
                    }
                }
            }) {
                Image("TelestaiLogo")
                    .renderingMode(.template)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 22, height: 22)
                    .foregroundColor(isActive ? gold : Look.secondary)
                    .scaleEffect(showReward ? 1.12 : 1.0)
            }
            .buttonStyle(.plain)
            Text("+10 TLS")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(gold)
                .frame(width: 54, alignment: .leading)
                .opacity(showReward ? 1 : 0)
                .animation(.easeInOut(duration: 0.2), value: showReward)
        }
    }
}

struct NameEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var username: String
    @State private var tempUsername: String

    init(username: Binding<String>) {
        self._username = username
        self._tempUsername = State(initialValue: username.wrappedValue)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text("Edit Username")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(Look.ink)

                TextField("Username", text: $tempUsername)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                    .padding(.horizontal, 20)

                FillButton(title: "Save") {
                    username = tempUsername
                    dismiss()
                }
                .padding(.horizontal, 20)

                Spacer()
            }
            .padding()
            .background(Look.canvas)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(Look.orange)
                }
            }
        }
    }
}

struct BioEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var bio: String
    @State private var tempBio: String

    init(bio: Binding<String>) {
        self._bio = bio
        self._tempBio = State(initialValue: bio.wrappedValue)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Text("Edit Bio")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(Look.ink)

                TextEditor(text: $tempBio)
                    .frame(height: 100)
                    .padding(8)
                    .background(Look.wash)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .padding(.horizontal, 20)

                FillButton(title: "Save") {
                    bio = tempBio
                    dismiss()
                }
                .padding(.horizontal, 20)

                Spacer()
            }
            .padding()
            .background(Look.canvas)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(Look.orange)
                }
            }
        }
    }
}

struct FormattingToolbar: View {
    @Binding var text: String
    var body: some View {
        HStack(spacing: 12) {
            Button(action: { surround(with: "**") }) { Text("B").fontWeight(.bold) }
            Button(action: { surround(with: "*") }) { Text("I").italic() }
            Button(action: { surround(with: "`") }) { Text("Code").font(.caption) }
            Button(action: { text.append("\n\n• ") }) { Text("• List").font(.caption) }
            Spacer()
            Text("\(text.count)/1000")
                .font(.caption)
                .foregroundColor(.gray)
        }
        .foregroundColor(.black)
    }
    private func surround(with token: String) {
        text = token + text + token
    }
}

struct RichPreview: View {
    let text: String
    var body: some View {
        Text(text)
            .foregroundColor(.black)
            .multilineTextAlignment(.leading)
    }
}

struct PollMakerSheet: View {
    @Binding var options: [String]
    @Binding var durationHours: Int
    @Environment(\.dismiss) private var dismiss
    @State private var newOption: String = ""
    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                HStack {
                    TextField("Add option", text: $newOption)
                        .textFieldStyle(.roundedBorder)
                    Button("Add") {
                        if !newOption.trimmingCharacters(in: .whitespaces).isEmpty {
                            options.append(newOption)
                            newOption = ""
                        }
                    }
                }
                .padding(.horizontal)
                Stepper("Duration: \(durationHours)h", value: $durationHours, in: 1...168)
                    .padding(.horizontal)
                List {
                    ForEach(options.indices, id: \.self) { i in
                        Text(options[i])
                    }
                    .onDelete { idx in options.remove(atOffsets: idx) }
                }
                Button("Done") { dismiss() }
                    .padding(.bottom)
            }
            .navigationTitle("Create Poll")
        }
    }
}

struct SchedulerSheet: View {
    @Binding var scheduledDate: Date?
    @Environment(\.dismiss) private var dismiss
    @State private var tempDate: Date = Date().addingTimeInterval(3600)
    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                DatePicker("Schedule", selection: $tempDate, displayedComponents: [.date, .hourAndMinute])
                    .datePickerStyle(.graphical)
                    .padding()
                HStack {
                    Button("Clear") { scheduledDate = nil; dismiss() }
                    Spacer()
                    Button("Set") { scheduledDate = tempDate; dismiss() }
                }
                .padding(.horizontal)
            }
            .navigationTitle("Schedule Post")
        }
    }
}

func getRankImageName(for rank: String) -> String? {
    switch rank {
    case "Bronze", "Silver", "Gold":
        return "medal.fill"
    case "Platinum":
        return "crown.fill"
    case "Diamond":
        return "diamond.fill"
    default:
        return nil
    }
}

#Preview {
    ContentView()
        .environmentObject(LASKOService())
        .environmentObject(AuthUIState())
}
