import Foundation

/// Semantic version representation (major.minor.patch) with comparison support.
///
/// Parses version strings like "2.1.3" and provides `Comparable` conformance
/// for safe numeric comparison — never compare version strings lexicographically.
///
/// ```swift
/// let current = AppVersion.current  // From Bundle
/// let minimum = AppVersion(string: "2.0.0")!
/// if current < minimum { /* force update */ }
/// ```
public struct AppVersion: Sendable, Codable, Hashable {
    public let major: Int
    public let minor: Int
    public let patch: Int

    public init(major: Int, minor: Int, patch: Int = 0) {
        self.major = major
        self.minor = minor
        self.patch = patch
    }

    /// Parse from a version string like "2.1.3" or "2.1".
    /// Returns nil if the string cannot be parsed.
    public init?(string: String) {
        let parts = string
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: ".", omittingEmptySubsequences: false)

        guard (2...3).contains(parts.count) else { return nil }

        let components = parts.compactMap { Int($0) }
        guard components.count == parts.count, components.allSatisfy({ $0 >= 0 }) else { return nil }

        self.major = components[0]
        self.minor = components[1]
        self.patch = components.count == 3 ? components[2] : 0
    }

    /// The current app version from the main bundle's `CFBundleShortVersionString`.
    public static var current: AppVersion {
        let versionString = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
        return AppVersion(string: versionString) ?? AppVersion(major: 0, minor: 0, patch: 0)
    }

    /// Display string, e.g. "2.1.3".
    public var displayString: String {
        "\(major).\(minor).\(patch)"
    }
}

extension AppVersion: Comparable {
    public static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        return lhs.patch < rhs.patch
    }
}

extension AppVersion: CustomStringConvertible {
    public var description: String { displayString }
}
