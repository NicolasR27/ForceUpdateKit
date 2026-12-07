import SwiftUI

/// ViewModifier that automatically checks for updates on appear
/// and presents the appropriate UI (hard block or soft banner).
struct UpdateCheckModifier: ViewModifier {
    @State private var updateManager: UpdateManager
    private let appearance: UpdateAppearance
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(options: UpdateOptions) {
        self.init(
            manager: UpdateManager(
                checker: options.checker,
                frequency: options.frequency,
                storeURL: options.storeURL
            ),
            appearance: options.appearance
        )
    }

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
    /// Check for updates and present the built-in update UI.
    ///
    /// ```swift
    /// ContentView()
    ///     .checkForUpdates(options: UpdateOptions(configURL: configURL))
    /// ```
    public func checkForUpdates(options: UpdateOptions = UpdateOptions()) -> some View {
        modifier(UpdateCheckModifier(options: options))
    }

    /// Present the update UI for a manager the app owns, so code outside the
    /// view tree — a network layer that sees `HTTP 426` — can call
    /// ``UpdateManager/requireUpdate(message:storeURL:)``.
    ///
    /// ```swift
    /// ContentView()
    ///     .checkForUpdates(manager: AppUpdates.manager)
    /// ```
    public func checkForUpdates(manager: UpdateManager, appearance: UpdateAppearance = UpdateAppearance()) -> some View {
        modifier(UpdateCheckModifier(manager: manager, appearance: appearance))
    }
}
