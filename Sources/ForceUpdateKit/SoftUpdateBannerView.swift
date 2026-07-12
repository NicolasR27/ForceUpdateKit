import SwiftUI

/// Non-blocking banner shown when a soft (recommended) update is available.
///
/// Displays a message with "Update" and "Later" buttons. Skipping a version
/// suppresses the prompt until a newer version is released.
///
/// ```swift
/// SoftUpdateBannerView(
///     message: "A new version is available.",
///     onUpdate: { updateManager.openAppStore() },
///     onSkip: { updateManager.skipCurrentUpdate() }
/// )
/// ```
public struct SoftUpdateBannerView: View {
    private let message: String
    private let appearance: UpdateAppearance
    private let onUpdate: () -> Void
    private let onSkip: () -> Void

    public init(
        message: String,
        appearance: UpdateAppearance = UpdateAppearance(),
        onUpdate: @escaping () -> Void,
        onSkip: @escaping () -> Void
    ) {
        self.message = message
        self.appearance = appearance
        self.onUpdate = onUpdate
        self.onSkip = onSkip
    }

    public var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "arrow.down.app")
                    .font(.title3)
                    .foregroundStyle(.tint)

                VStack(alignment: .leading, spacing: 4) {
                    Text(appearance.bannerTitle)
                        .font(.subheadline)
                        .fontWeight(.semibold)

                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button(action: onSkip) {
                    Image(systemName: "xmark")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss")
            }

            HStack(spacing: 12) {
                Button(appearance.laterButtonTitle, action: onSkip)
                    .buttonStyle(.glass)
                    .controlSize(.small)

                Button("Update", action: onUpdate)
                    .buttonStyle(.glassProminent)
                    .controlSize(.small)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding()
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
        .padding(.horizontal)
        .tint(appearance.tint)
    }
}

#Preview {
    SoftUpdateBannerView(
        message: "Version 2.1.0 is available with performance improvements.",
        onUpdate: {},
        onSkip: {}
    )
}
