import SwiftUI

struct ZeroaApprovalSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var laskoService: LASKOService
    @EnvironmentObject var authUIState: AuthUIState

    @State private var showingApproved = false
    @State private var pollTimer: Timer?
    @State private var zeroaAvailable: Bool = true
    @State private var didAutoOpenZeroa = false

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: showingApproved ? "checkmark.seal.fill" : "lock.shield.fill")
                .font(.system(size: 56))
                .foregroundColor(showingApproved ? .green : Look.orange)
                .padding(.top, 8)

            Text(showingApproved ? "Approved" : "Connect with Zeroa")
                .font(LaskoFont.heading(22))

            Text(showingApproved ? "You're connected to Zeroa."
                 : "Approve this request in Zeroa to let LASKO access your TLS address and post on your behalf.")
                .multilineTextAlignment(.center)
                .font(LaskoFont.body(15))
                .foregroundColor(Look.secondary)
                .padding(.horizontal, 16)

            if let error = laskoService.errorMessage, !showingApproved {
                Text(error)
                    .font(LaskoFont.caption(13))
                    .foregroundColor(Look.down)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 12)
            }

            if !showingApproved {
                VStack(spacing: 12) {
                    Button {
                        openZeroaOrStore()
                    } label: {
                        HStack {
                            Image(systemName: "arrow.up.right.square")
                            Text(zeroaAvailable ? "Open Zeroa to Approve" : "Get Zeroa on the App Store")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Look.orange)

                    if zeroaAvailable {
                        Button {
                            openAppStore()
                        } label: {
                            HStack {
                                Image(systemName: "square.and.arrow.down")
                                Text("Download Zeroa")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .padding(.top, 6)
            }

            Spacer(minLength: 8)
        }
        .padding(20)
        .presentationDetents([.height(340), .medium])
        .presentationDragIndicator(.visible)
        .onAppear {
            refreshZeroaAvailability()
            // Start polling every 0.5s while the sheet is visible
            pollTimer?.invalidate()
            pollTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
                Task { @MainActor in
                    laskoService.checkForAuthResponse()
                }
            }
            if zeroaAvailable && !didAutoOpenZeroa {
                didAutoOpenZeroa = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    openZeroaOrStore()
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
            // Re-check when returning from Zeroa
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                laskoService.checkForAuthResponse()
            }
        }
        .onChange(of: laskoService.isAuthenticatedWithZeroa, initial: false) { _, isAuthed in
            if isAuthed {
                withAnimation(.spring()) {
                    showingApproved = true
                    authUIState.step = .approved
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                    pollTimer?.invalidate()
                    dismiss()
                }
            }
        }
        .onDisappear {
            pollTimer?.invalidate()
            if !laskoService.isAuthenticatedWithZeroa, authUIState.step == .waiting {
                // User dismissed without completing — allow Join again.
                authUIState.step = .idle
            }
        }
    }

    private func refreshZeroaAvailability() {
        guard let url = URL(string: LASKOAuthValidation.zeroaURLScheme) else {
            zeroaAvailable = false
            return
        }
        zeroaAvailable = UIApplication.shared.canOpenURL(url)
    }

    private func openZeroaOrStore() {
        refreshZeroaAvailability()
        if zeroaAvailable, let url = URL(string: LASKOAuthValidation.zeroaURLScheme) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        } else {
            openAppStore()
        }
    }

    private func openAppStore() {
        if let url = URL(string: LASKOAuthValidation.zeroaAppStoreURL) {
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        }
    }
}
