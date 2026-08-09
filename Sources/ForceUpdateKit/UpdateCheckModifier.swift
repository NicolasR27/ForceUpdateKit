import SwiftUI

/// ViewModifier that automatically checks for updates on appear
/// and presents the appropriate UI (hard block or soft banner).
struct UpdateCheckModifier: ViewModifier {
    @State private var updateManager: UpdateManager
    private let appearance: UpdateAppearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(manager: UpdateManager, appearance: UpdateAppearance) {
        _updateManager = State(wrappedValue: manager)
        self.appearance = appearance
    }

    func body(content: Content) -> some View {
        ZStack {
            content
                .environment(updateManager)

            // Soft update banner pinned to the top.
            if case .softUpdate(_, let message, _) = updateManager.requirement {
                VStack {
                    SoftUpdateBannerView(
                        message: message,
                        appearance: appearance,
                        onUpdate: { updateManager.openAppStore() },
                        onSkip: {
                            withAnimation(reduceMotion ? nil : .spring(duration: 0.4)) {
                                updateManager.skipCurrentUpdate()
                            }
                        }
                    )
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            // Hard update blocks everything. An overlay (not a sheet) so it
            // works identically on iOS and macOS and can't be dismissed.
            if case .hardUpdate(_, let message, _) = updateManager.requirement {
                ForceUpdateView(message: message, appearance: appearance) {
                    updateManager.openAppStore()
                }
                .transition(.opacity)
                .zIndex(1)
            }
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.4), value: updateManager.requirement)
        .task {
            await updateManager.checkIfNeeded()
        }
    }
}

extension View {
    /// Check the App Store for a newer version and show a dismissible banner
    /// when one is available. Zero configuration — uses the app's own bundle
    /// identifier via the App Store lookup endpoint.
    ///
    /// ```swift
    /// ContentView()
    ///     .checkForUpdates()
    /// ```
    ///
    /// - Note: The App Store lookup cannot distinguish mandatory from optional
    ///   updates, so every update is a soft (dismissible) prompt. For hard
    ///   blocks, use ``checkForUpdates(configURL:frequency:appearance:)``.
    public func checkForUpdates(
        frequency: UpdateCheckFrequency = .daily,
        appearance: UpdateAppearance = UpdateAppearance()
    ) -> some View {
        checkForUpdates(checker: AppStoreLookupChecker(), frequency: frequency, appearance: appearance)
    }

    /// Check a remote JSON config you host and show a blocking screen for
    /// versions below `minimumVersion`, or a dismissible banner for versions
    /// below `recommendedVersion`.
    ///
    /// ```swift
    /// ContentView()
    ///     .checkForUpdates(configURL: URL(string: "https://example.com/app-config.json")!)
    /// ```
    ///
    /// Expected JSON format: see ``RemoteVersionConfig``.
    public func checkForUpdates(
        configURL: URL,
        frequency: UpdateCheckFrequency = .daily,
        appearance: UpdateAppearance = UpdateAppearance()
    ) -> some View {
        checkForUpdates(
            checker: RemoteJSONVersionChecker(url: configURL),
            frequency: frequency,
            appearance: appearance
        )
    }

    /// Check for updates using a custom ``VersionChecking`` implementation.
    public func checkForUpdates(
        checker: any VersionChecking,
        frequency: UpdateCheckFrequency = .daily,
        storeURL: URL? = nil,
        appearance: UpdateAppearance = UpdateAppearance()
    ) -> some View {
        modifier(
            UpdateCheckModifier(
                manager: UpdateManager(checker: checker, frequency: frequency, storeURL: storeURL),
                appearance: appearance
            )
        )
    }
}
