import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// How often the app should check for updates.
public enum UpdateCheckFrequency: Sendable, Equatable {
    case everyLaunch
    case daily
    case weekly

    var interval: TimeInterval {
        switch self {
        case .everyLaunch: return 0
        case .daily: return 24 * 3600
        case .weekly: return 7 * 24 * 3600
        }
    }
}

/// Coordinates version checks, throttles their frequency, and exposes the
/// current update requirement as observable state.
///
/// ```swift
/// let manager = UpdateManager(
///     checker: RemoteJSONVersionChecker(url: configURL),
///     frequency: .daily
/// )
/// await manager.checkIfNeeded()
///
/// switch manager.requirement {
/// case .none: break            // App is current
/// case .softUpdate: break      // Show banner
/// case .hardUpdate: break      // Block usage
/// }
/// ```
@MainActor
@Observable
public final class UpdateManager {
    /// The current update requirement after the last check.
    public private(set) var requirement: UpdateRequirement = .none

    /// Whether a check is currently in progress.
    public private(set) var isChecking = false

    /// Set once the server has turned this build away; no check clears it.
    public private(set) var isRequiredByServer = false

    private let checker: any VersionChecking
    private let currentVersion: AppVersion
    private let frequency: UpdateCheckFrequency
    private let fallbackStoreURL: URL?
    private let userDefaults: UserDefaults

    private static let lastCheckDateKey = "ForceUpdateKit_lastCheckDate"
    private static let skippedVersionKey = "ForceUpdateKit_skippedVersion"

    /// - Parameters:
    ///   - checker: The version check source (remote JSON, App Store lookup, or custom).
    ///   - currentVersion: The installed version. Defaults to the main bundle's version.
    ///   - frequency: How often `checkIfNeeded()` actually performs a network check.
    ///   - storeURL: Fallback App Store URL used by `openAppStore()` when the
    ///     check response doesn't carry one.
    ///   - userDefaults: Storage for check timing and skipped versions.
    public init(
        checker: any VersionChecking,
        currentVersion: AppVersion = .current,
        frequency: UpdateCheckFrequency = .daily,
        storeURL: URL? = nil,
        userDefaults: UserDefaults = .standard
    ) {
        self.checker = checker
        self.currentVersion = currentVersion
        self.frequency = frequency
        self.fallbackStoreURL = storeURL
        self.userDefaults = userDefaults
    }

    /// Check for updates only if enough time has passed since the last check.
    ///
    /// Respects the configured `frequency`. Use `checkNow()` to force a check.
    public func checkIfNeeded() async {
        guard !isRequiredByServer, shouldCheck() else { return }
        await checkNow()
    }

    /// Force an immediate version check, ignoring the frequency throttle.
    ///
    /// On network failure the requirement resets to `.none` — the user is
    /// never blocked because a check couldn't complete.
    public func checkNow() async {
        guard !isRequiredByServer else { return }
        isChecking = true
        defer { isChecking = false }

        do {
            let result = try await checker.checkForUpdate(currentVersion: currentVersion)
            recordCheckTime()

            // The server may have turned the build away while this check ran.
            guard !isRequiredByServer else { return }
            // If the user skipped this specific soft update version, stay quiet.
            if case .softUpdate(let version, _, _) = result, isVersionSkipped(version) {
                requirement = .none
            } else {
                requirement = result
            }
        } catch {
            guard !isRequiredByServer else { return }
            requirement = .none
        }
    }

    /// Block the app now because the server refused this build — an
    /// `HTTP 426 Upgrade Required` from any call. Ignores the check
    /// frequency, can't be skipped, and holds for the rest of the session.
    ///
    /// - Parameters:
    ///   - message: The copy under the title on the blocking screen.
    ///   - storeURL: Where the update button goes; falls back to the
    ///     `storeURL` passed at init.
    public func requireUpdate(message: String, storeURL: URL? = nil) {
        isRequiredByServer = true
        requirement = .hardUpdate(version: currentVersion, message: message, storeURL: storeURL ?? fallbackStoreURL)
    }

    /// Mark the current soft update version as skipped.
    ///
    /// The user won't see the soft prompt again until a newer version is available.
    public func skipCurrentUpdate() {
        if case .softUpdate(let version, _, _) = requirement {
            userDefaults.set(version.displayString, forKey: Self.skippedVersionKey)
            requirement = .none
        }
    }

    /// Open the App Store page for this app.
    ///
    /// Uses the URL from the check response, falling back to the `storeURL`
    /// passed at init. Does nothing if neither is available.
    public func openAppStore() {
        guard let url = requirement.storeURL ?? fallbackStoreURL else { return }
        #if canImport(UIKit)
        UIApplication.shared.open(url)
        #elseif canImport(AppKit)
        NSWorkspace.shared.open(url)
        #endif
    }

    // MARK: - Private

    private func shouldCheck() -> Bool {
        guard frequency != .everyLaunch else { return true }

        guard let lastCheck = userDefaults.object(forKey: Self.lastCheckDateKey) as? Date else {
            return true
        }

        return Date().timeIntervalSince(lastCheck) >= frequency.interval
    }

    private func recordCheckTime() {
        userDefaults.set(Date(), forKey: Self.lastCheckDateKey)
    }

    private func isVersionSkipped(_ version: AppVersion) -> Bool {
        guard let skippedString = userDefaults.string(forKey: Self.skippedVersionKey),
              let skipped = AppVersion(string: skippedString) else {
            return false
        }
        return skipped == version
    }
}
