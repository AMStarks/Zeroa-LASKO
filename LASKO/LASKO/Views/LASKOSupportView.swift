import SwiftUI

struct LASKOSupportView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var showGuidelines = false

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Support & Help", back: { dismiss() })

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    Button {
                        showGuidelines = true
                    } label: {
                        supportRow(icon: "shield.checkered", title: "Community Guidelines", subtitle: "Zero tolerance for objectionable content")
                    }
                    .buttonStyle(.plain)

                    if let mailURL = URL(string: "mailto:support@telestai.org") {
                        Link(destination: mailURL) {
                            supportRow(icon: "envelope.fill", title: "Contact Support", subtitle: "Email support@telestai.org")
                        }
                    }

                    if let statusURL = URL(string: "https://halo.telestai.io/support") {
                        Link(destination: statusURL) {
                            supportRow(icon: "link", title: "Support site", subtitle: "halo.telestai.io/support")
                        }
                    }

                    Color.clear.frame(height: 24)
                }
                .padding(16)
            }
        }
        .background(Look.canvas.ignoresSafeArea())
        .sheet(isPresented: $showGuidelines) {
            CommunityGuidelinesView()
        }
    }

    private func supportRow(icon: String, title: String, subtitle: String) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(Look.orange)
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .foregroundColor(Look.ink)
                    .font(.system(size: 16, weight: .semibold))
                Text(subtitle)
                    .foregroundColor(Look.secondary)
                    .font(.system(size: 13))
            }

            Spacer()

            Image(systemName: "chevron.right")
                .foregroundColor(Look.secondary.opacity(0.5))
                .font(.system(size: 12, weight: .semibold))
        }
        .padding(16)
        .background(Look.wash)
        .clipShape(RoundedRectangle(cornerRadius: Look.cardRadius, style: .continuous))
    }
}
