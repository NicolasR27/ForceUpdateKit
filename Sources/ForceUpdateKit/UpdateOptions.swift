import Foundation

/// Configuration for update checks and built-in update UI.
public struct UpdateOptions {
    let checker: any VersionChecking
    let frequency: UpdateCheckFrequency
    let storeURL: URL?
    let appearance: UpdateAppearance

    /// Check the App Store for optional updates.
    public init(
        frequency: UpdateCheckFrequency = .daily,
        appearance: UpdateAppearance = UpdateAppearance()
    ) {
        self.checker = AppStoreLookupChecker()
        self.frequency = frequency
        self.storeURL = nil
        self.appearance = appearance
    }

    /// Check a hosted JSON config for required and optional updates.
    public init(
        configURL: URL,
        frequency: UpdateCheckFrequency = .daily,
        storeURL: URL? = nil,
        appearance: UpdateAppearance = UpdateAppearance()
    ) {
        self.checker = RemoteJSONVersionChecker(url: configURL)
        self.frequency = frequency
        self.storeURL = storeURL
        self.appearance = appearance
    }

    /// Check using a custom update source.
    public init(
        checker: any VersionChecking,
        frequency: UpdateCheckFrequency = .daily,
        storeURL: URL? = nil,
        appearance: UpdateAppearance = UpdateAppearance()
    ) {
        self.checker = checker
        self.frequency = frequency
        self.storeURL = storeURL
        self.appearance = appearance
    }
}
