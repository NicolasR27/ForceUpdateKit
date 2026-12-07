import Foundation
import Testing
@testable import ForceUpdateKit

// MARK: - Test doubles

final class MockVersionChecker: VersionChecking, @unchecked Sendable {
    var requirement: UpdateRequirement
    var error: Error?
    private(set) var checkCount = 0

    init(requirement: UpdateRequirement = .none, error: Error? = nil) {
        self.requirement = requirement
        self.error = error
    }

    func checkForUpdate(currentVersion: AppVersion) async throws -> UpdateRequirement {
        checkCount += 1
        if let error { throw error }
        return requirement
    }
}

func makeDefaults() -> UserDefaults {
    let suiteName = "ForceUpdateKitTests-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.removePersistentDomain(forName: suiteName)
    return defaults
}

// MARK: - AppVersion

@Suite struct AppVersionTests {
    @Test func parsesFullVersionString() {
        let version = AppVersion(string: "2.1.3")
        #expect(version == AppVersion(major: 2, minor: 1, patch: 3))
    }

    @Test func parsesTwoComponentVersion() {
        let version = AppVersion(string: "2.1")
        #expect(version == AppVersion(major: 2, minor: 1, patch: 0))
    }

    @Test func rejectsGarbage() {
        #expect(AppVersion(string: "banana") == nil)
        #expect(AppVersion(string: "1") == nil)
        #expect(AppVersion(string: "") == nil)
        #expect(AppVersion(string: "1.two.3") == nil)
        #expect(AppVersion(string: "1.2.3.4") == nil)
        #expect(AppVersion(string: "1..3") == nil)
        #expect(AppVersion(string: "1.-2.3") == nil)
    }

    @Test func comparesNumericallyNotLexicographically() {
        // "9.0.0" > "10.0.0" lexicographically — the classic bug.
        let nine = AppVersion(string: "9.0.0")!
        let ten = AppVersion(string: "10.0.0")!
        #expect(nine < ten)
    }

    @Test func comparesAcrossComponents() {
        #expect(AppVersion(string: "1.9.9")! < AppVersion(string: "2.0.0")!)
        #expect(AppVersion(string: "2.0.9")! < AppVersion(string: "2.1.0")!)
        #expect(AppVersion(string: "2.1.0")! < AppVersion(string: "2.1.1")!)
        #expect(AppVersion(string: "2.1.1")! == AppVersion(string: "2.1.1")!)
    }
}

// MARK: - RemoteVersionConfig

@Suite struct RemoteVersionConfigTests {
    let config = RemoteVersionConfig(
        minimumVersion: "2.0.0",
        minimumVersionMessage: "Critical security fix",
        recommendedVersion: "2.1.0",
        recommendedVersionMessage: "New features",
        storeURL: "https://apps.apple.com/app/id123456789"
    )

    @Test func belowMinimumIsHardUpdate() {
        let requirement = config.requirement(for: AppVersion(string: "1.9.0")!)
        guard case .hardUpdate(let version, let message, let url) = requirement else {
            Issue.record("Expected hard update, got \(requirement)")
            return
        }
        #expect(version == AppVersion(major: 2, minor: 0, patch: 0))
        #expect(message == "Critical security fix")
        #expect(url?.absoluteString == "https://apps.apple.com/app/id123456789")
    }

    @Test func betweenMinimumAndRecommendedIsSoftUpdate() {
        let requirement = config.requirement(for: AppVersion(string: "2.0.5")!)
        guard case .softUpdate(let version, _, _) = requirement else {
            Issue.record("Expected soft update, got \(requirement)")
            return
        }
        #expect(version == AppVersion(major: 2, minor: 1, patch: 0))
    }

    @Test func atRecommendedIsNone() {
        #expect(config.requirement(for: AppVersion(string: "2.1.0")!) == .none)
        #expect(config.requirement(for: AppVersion(string: "3.0.0")!) == .none)
    }

    @Test func decodesMinimalJSON() throws {
        let json = Data("""
        {"minimumVersion": "2.0.0", "minimumVersionMessage": "Please update."}
        """.utf8)
        let decoded = try JSONDecoder().decode(RemoteVersionConfig.self, from: json)
        #expect(decoded.recommendedVersion == nil)
        #expect(decoded.requirement(for: AppVersion(string: "1.0.0")!)
            == .hardUpdate(version: AppVersion(major: 2, minor: 0), message: "Please update.", storeURL: nil))
    }
}

// MARK: - UpdateManager

@MainActor
@Suite struct UpdateManagerTests {
    @Test func hardUpdateBlocksWhenBelowMinimum() async {
        let checker = MockVersionChecker(
            requirement: .hardUpdate(version: AppVersion(major: 2, minor: 0), message: "Update", storeURL: nil)
        )
        let manager = UpdateManager(
            checker: checker,
            currentVersion: AppVersion(major: 1, minor: 0),
            userDefaults: makeDefaults()
        )

        await manager.checkNow()

        guard case .hardUpdate = manager.requirement else {
            Issue.record("Expected hard update requirement")
            return
        }
    }

    @Test func softUpdateCanBeSkippedAndStaysSkipped() async {
        let checker = MockVersionChecker(
            requirement: .softUpdate(version: AppVersion(major: 1, minor: 5), message: "New stuff", storeURL: nil)
        )
        let manager = UpdateManager(
            checker: checker,
            currentVersion: AppVersion(major: 1, minor: 0),
            frequency: .everyLaunch,
            userDefaults: makeDefaults()
        )

        await manager.checkNow()
        manager.skipCurrentUpdate()
        #expect(manager.requirement == .none)

        // Same version on the next check: still silent.
        await manager.checkNow()
        #expect(manager.requirement == .none)

        // A newer version prompts again.
        checker.requirement = .softUpdate(version: AppVersion(major: 1, minor: 6), message: "Newer", storeURL: nil)
        await manager.checkNow()
        guard case .softUpdate(let version, _, _) = manager.requirement else {
            Issue.record("Expected soft update for newer version")
            return
        }
        #expect(version == AppVersion(major: 1, minor: 6))
    }

    @Test func respectsCheckFrequency() async {
        let checker = MockVersionChecker()
        let manager = UpdateManager(
            checker: checker,
            currentVersion: AppVersion(major: 1, minor: 0),
            frequency: .daily,
            userDefaults: makeDefaults()
        )

        await manager.checkIfNeeded()
        #expect(checker.checkCount == 1)

        // Second check within the daily window is throttled.
        await manager.checkIfNeeded()
        #expect(checker.checkCount == 1)

        // checkNow ignores the throttle.
        await manager.checkNow()
        #expect(checker.checkCount == 2)
    }

    @Test func networkFailureNeverBlocks() async {
        let checker = MockVersionChecker(error: URLError(.notConnectedToInternet))
        let manager = UpdateManager(
            checker: checker,
            currentVersion: AppVersion(major: 1, minor: 0),
            userDefaults: makeDefaults()
        )

        await manager.checkNow()
        #expect(manager.requirement == .none)
    }

    @MainActor
    @Test func serverRequirementBlocksAndHolds() async {
        let checker = MockVersionChecker(error: URLError(.notConnectedToInternet))
        let store = URL(string: "https://apps.apple.com/app/id1")!
        let manager = UpdateManager(
            checker: checker,
            currentVersion: AppVersion(major: 1, minor: 0),
            frequency: .everyLaunch,
            storeURL: store,
            userDefaults: makeDefaults()
        )

        manager.requireUpdate(message: "This version is no longer supported.")
        guard case .hardUpdate(_, let message, let url) = manager.requirement else {
            Issue.record("Expected hard update requirement")
            return
        }
        #expect(message == "This version is no longer supported.")
        #expect(url == store)

        // A later check, even a failed one, can't clear it.
        await manager.checkNow()
        await manager.checkIfNeeded()
        #expect(manager.isRequiredByServer)
        #expect(checker.checkCount == 0)
        if case .hardUpdate = manager.requirement {} else { Issue.record("Server requirement was cleared") }
    }
}
