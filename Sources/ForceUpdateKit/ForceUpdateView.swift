import SwiftUI

/// Full-screen blocking view shown when a hard (mandatory) update is required.
///
/// Displays hero artwork, a title, the message, and an update button.
/// There is no dismiss option — the user must update.
///
/// The default artwork is a mesh-gradient glow behind the app-update symbol.
/// Pass an ``UpdateAppearance`` with your own `image` to replace it, and to
/// customize the title, button label, and tint.
///
/// ```swift
/// ForceUpdateView(message: "This version is no longer supported.") {
///     updateManager.openAppStore()
/// }
///
/// // Fully branded:
/// ForceUpdateView(
///     message: "Update to keep exploring.",
///     appearance: UpdateAppearance(image: Image("update-hero"), tint: .orange)
/// ) { … }
/// ```
public struct ForceUpdateView: View {
    private let message: String
    private let appearance: UpdateAppearance
    private let onUpdate: () -> Void

    @State private var hasAppeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        message: String,
        appearance: UpdateAppearance = UpdateAppearance(),
        onUpdate: @escaping () -> Void
    ) {
        self.message = message
        self.appearance = appearance
        self.onUpdate = onUpdate
    }

    public var body: some View {
        VStack(spacing: 24) {
            Spacer()

            artwork
                .padding(.bottom, 8)

            Text(appearance.title)
                .font(.title)
                .fontWeight(.bold)

            Text(message)
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            Button(action: onUpdate) {
                Text(appearance.updateButtonTitle)
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .padding(.horizontal, 48)

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background)
        .tint(appearance.tint)
        .interactiveDismissDisabled()
        .accessibilityAddTraits(.isModal)
        .onAppear {
            guard !reduceMotion else { return }
            hasAppeared = true
        }
    }

    @ViewBuilder
    private var artwork: some View {
        if let image = appearance.image {
            image
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 220, maxHeight: 220)
                .accessibilityHidden(true)
        } else {
            defaultArtwork
        }
    }

    private var defaultArtwork: some View {
        ZStack {
            MeshGradient(
                width: 3,
                height: 3,
                points: [
                    [0.0, 0.0], [0.5, 0.0], [1.0, 0.0],
                    [0.0, 0.5], [0.4, 0.6], [1.0, 0.5],
                    [0.0, 1.0], [0.5, 1.0], [1.0, 1.0],
                ],
                colors: [
                    .accentColor.opacity(0.9), .indigo, .cyan,
                    .accentColor, .indigo.opacity(0.7), .accentColor.opacity(0.6),
                    .cyan.opacity(0.8), .accentColor.opacity(0.9), .indigo,
                ]
            )
            .frame(width: 200, height: 200)
            .clipShape(Circle())
            .blur(radius: 36)
            .opacity(0.55)

            Image(systemName: "arrow.down.app.fill")
                .font(.system(size: 56))
                .foregroundStyle(.tint)
                .symbolRenderingMode(.hierarchical)
                .symbolEffect(.bounce, options: .nonRepeating, value: hasAppeared)
                .padding(36)
                .glassEffect(.regular, in: .circle)
        }
        .accessibilityHidden(true)
    }
}

#Preview("Default artwork") {
    ForceUpdateView(message: "This version is no longer supported. Please update for security fixes.") {}
}

#Preview("Custom image + tint") {
    ForceUpdateView(
        message: "Update to keep exploring.",
        appearance: UpdateAppearance(
            image: Image(systemName: "sparkles"),
            tint: .orange,
            title: "Time to refresh!"
        )
    ) {}
}
