import Foundation

/// The result of a version check — determines what UI to show.
///
/// - `none`: App is up to date, no action needed.
/// - `softUpdate`: A recommended update is available. User can dismiss or skip.
/// - `hardUpdate`: A mandatory update is required. App usage is blocked.
public enum UpdateRequirement: Sendable, Equatable {
    /// App is current or the check was skipped.
    case none

    /// A recommended (non-blocking) update is available.
    case softUpdate(version: AppVersion, message: String, storeURL: URL?)

    /// A mandatory (blocking) update is required.
    case hardUpdate(version: AppVersion, message: String, storeURL: URL?)

    /// The store URL carried by this requirement, if any.
    public var storeURL: URL? {
        switch self {
        case .none: return nil
        case .softUpdate(_, _, let url), .hardUpdate(_, _, let url): return url
        }
    }
}

/// Remote configuration model for JSON-based version checking.
///
/// Expected JSON format (only `minimumVersion` and `minimumVersionMessage` are required):
/// ```json
/// {
///     "minimumVersion": "2.0.0",
///     "minimumVersionMessage": "Please update for critical security fixes.",
///     "recommendedVersion": "2.1.0",
///     "recommendedVersionMessage": "Update for new features and improvements.",
///     "storeURL": "https://apps.apple.com/app/id123456789"
/// }
/// ```
public struct RemoteVersionConfig: Sendable, Codable {
    public let minimumVersion: String
    public let minimumVersionMessage: String
    public let recommendedVersion: String?
    public let recommendedVersionMessage: String?
    public let storeURL: String?

    public init(
        minimumVersion: String,
        minimumVersionMessage: String,
        recommendedVersion: String? = nil,
        recommendedVersionMessage: String? = nil,
        storeURL: String? = nil
    ) {
        self.minimumVersion = minimumVersion
        self.minimumVersionMessage = minimumVersionMessage
        self.recommendedVersion = recommendedVersion
        self.recommendedVersionMessage = recommendedVersionMessage
        self.storeURL = storeURL
    }

    /// Evaluate the update requirement for a given app version.
    public func requirement(for currentVersion: AppVersion) -> UpdateRequirement {
        let url = storeURL.flatMap(URL.init(string:))

        // Hard block wins over soft recommendation.
        if let minimum = AppVersion(string: minimumVersion), currentVersion < minimum {
            return .hardUpdate(version: minimum, message: minimumVersionMessage, storeURL: url)
        }

        if let recommendedString = recommendedVersion,
           let recommended = AppVersion(string: recommendedString),
           currentVersion < recommended {
            let message = recommendedVersionMessage ?? "A new version (\(recommended.displayString)) is available."
            return .softUpdate(version: recommended, message: message, storeURL: url)
        }

        return .none
    }
}
