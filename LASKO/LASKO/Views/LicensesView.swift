import SwiftUI

/// SIL OFL 1.1 notices for bundled brand fonts (Plus Jakarta Sans + Inter).
struct LicensesView: View {
    var onBack: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            ScreenHeader(title: "Licences", back: {
                if let onBack {
                    onBack()
                } else {
                    dismiss()
                }
            })

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 24) {
                    Text("Open font licences")
                        .font(LaskoFont.caption(13))
                        .foregroundColor(Look.secondary)
                        .accessibilityIdentifier("licenses.heading")

                    licenseBlock(
                        title: "Plus Jakarta Sans",
                        subtitle: "Wordmark and headings — SIL Open Font License 1.1",
                        resource: "PlusJakartaSans-OFL"
                    )
                    licenseBlock(
                        title: "Inter",
                        subtitle: "UI text — SIL Open Font License 1.1",
                        resource: "Inter-OFL"
                    )
                    Color.clear.frame(height: 40)
                }
                .padding(20)
            }
        }
        .background(Look.canvas.ignoresSafeArea())
        .navigationBarHidden(true)
        .accessibilityIdentifier("licenses.screen")
    }

    private func licenseBlock(title: String, subtitle: String, resource: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(LaskoFont.heading(18))
                .foregroundColor(Look.ink)
            Text(subtitle)
                .font(LaskoFont.caption(13))
                .foregroundColor(Look.secondary)
            Text(loadLicenseText(resource))
                .font(LaskoFont.caption(11))
                .foregroundColor(Look.secondary)
                .textSelection(.enabled)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Look.wash)
        .clipShape(RoundedRectangle(cornerRadius: Look.cardRadius, style: .continuous))
    }

    private func loadLicenseText(_ resource: String) -> String {
        if let url = Bundle.main.url(forResource: resource, withExtension: "txt"),
           let text = try? String(contentsOf: url, encoding: .utf8) {
            return text
        }
        return "License text unavailable."
    }
}
