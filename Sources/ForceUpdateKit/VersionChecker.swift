import Foundation

/// Protocol for checking the minimum required app version.
///
/// Conform to this protocol to implement custom version check sources
/// (remote JSON, App Store lookup, Firebase Remote Config, etc.).
public protocol VersionChecking: Sendable {
    func checkForUpdate(currentVersion: AppVersion) async throws -> UpdateRequirement
}

// MARK: - Remote JSON Version Checker

/// Checks the app version against a JSON endpoint you control.
///
/// This is the recommended approach for hard blocks — you have full control
/// over the response format and can change requirements without an app release.
///
/// Expected JSON format: see ``RemoteVersionConfig``.
///
/// ```swift
/// let checker = RemoteJSONVersionChecker(
///     url: URL(string: "https://example.com/app-config.json")!
/// )
/// let requirement = try await checker.checkForUpdate(currentVersion: .current)
/// ```
public actor RemoteJSONVersionChecker: VersionChecking {
    private let url: URL
    private let session: URLSession

    public init(url: URL, session: URLSession = .shared) {
        self.url = url
        self.session = session
    }

    public func checkForUpdate(currentVersion: AppVersion) async throws -> UpdateRequirement {
        let (data, response) = try await session.data(from: url)

        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw VersionCheckError.serverError
        }

        let config = try JSONDecoder().decode(RemoteVersionConfig.self, from: data)
        return config.requirement(for: currentVersion)
    }
}

// MARK: - App Store Lookup Checker

/// Checks the app version against the App Store using the iTunes Search API.
///
/// Zero infrastructure needed — queries Apple's public API using the app's
/// own bundle identifier by default.
///
/// **Limitations:**
/// - Undocumented rate limits (use `.daily` frequency, not `.everyLaunch`)
/// - Cannot distinguish hard vs soft — every newer version is a soft update
/// - Propagation delay: new versions may take up to 24h to appear after release
///
/// ```swift
/// let checker = AppStoreLookupChecker()  // uses Bundle.main.bundleIdentifier
/// let requirement = try await checker.checkForUpdate(currentVersion: .current)
/// ```
public actor AppStoreLookupChecker: VersionChecking {
    private let bundleId: String
    private let countryCode: String
    private let session: URLSession

    public init(
        bundleId: String? = nil,
        countryCode: String = "us",
        session: URLSession = .shared
    ) {
        self.bundleId = bundleId ?? Bundle.main.bundleIdentifier ?? ""
        self.countryCode = countryCode
        self.session = session
    }

    public func checkForUpdate(currentVersion: AppVersion) async throws -> UpdateRequirement {
        guard !bundleId.isEmpty else {
            throw VersionCheckError.invalidBundleId
        }

        var components = URLComponents(string: "https://itunes.apple.com/lookup")!
        components.queryItems = [
            URLQueryItem(name: "bundleId", value: bundleId),
            URLQueryItem(name: "country", value: countryCode),
        ]

        guard let url = components.url else {
            throw VersionCheckError.invalidResponse
        }

        let (data, response) = try await session.data(from: url)

        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw VersionCheckError.serverError
        }

        let result = try JSONDecoder().decode(AppStoreLookupResponse.self, from: data)

        guard let first = result.results.first,
              let latestVersion = AppVersion(string: first.version) else {
            return .none
        }

        if currentVersion < latestVersion {
            return .softUpdate(
                version: latestVersion,
                message: "Version \(latestVersion.displayString) is available on the App Store.",
                storeURL: first.trackViewUrl.flatMap(URL.init(string:))
            )
        }

        return .none
    }
}

/// Response model for the iTunes Search API lookup endpoint.
private struct AppStoreLookupResponse: Codable {
    let resultCount: Int
    let results: [AppStoreLookupResult]
}

private struct AppStoreLookupResult: Codable {
    let version: String
    let trackViewUrl: String?
}

// MARK: - Errors

/// Errors that can occur during version checking.
public enum VersionCheckError: Error, LocalizedError {
    case serverError
    case invalidBundleId
    case invalidResponse

    public var errorDescription: String? {
        switch self {
        case .serverError:
            return "Failed to reach the version check server."
        case .invalidBundleId:
            return "Bundle identifier is missing or invalid."
        case .invalidResponse:
            return "Received an invalid response from the version check server."
        }
    }
}
