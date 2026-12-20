//
//  UpdateCheckerTests.swift
//  SimpleScorerTests
//
//  The new versions of the App Store : announced once, and only when they can be installed.
//

import XCTest
@testable import SimpleScorer

@MainActor
final class UpdateCheckerTests: XCTestCase {

    private var defaults: UserDefaults!
    private var requests = 0

    override func setUp() async throws {
        UserDefaults().removePersistentDomain(forName: "UpdateCheckerTests")
        defaults = UserDefaults(suiteName: "UpdateCheckerTests")
        requests = 0
    }

    private func checker(installed: String = "2.2", store: String?, minimumOS: String = "17.0") -> UpdateChecker {
        UpdateChecker(installedVersion: installed, systemVersion: "18.1.0", defaults: defaults) {
            self.requests += 1
            guard let store else { throw URLError(.notConnectedToInternet) }
            return Data(#"{"resultCount":1,"results":[{"version":"\#(store)","minimumOsVersion":"\#(minimumOS)"}]}"#.utf8)
        }
    }

    func testVersionsAreComparedNumberByNumber() {
        XCTAssertTrue(UpdateChecker.isVersion("2.10", newerThan: "2.9"))
        XCTAssertTrue(UpdateChecker.isVersion("3.0", newerThan: "2.9.5"))
        XCTAssertTrue(UpdateChecker.isVersion("2.2.1", newerThan: "2.2"))
        XCTAssertFalse(UpdateChecker.isVersion("2.2.0", newerThan: "2.2"))
        XCTAssertFalse(UpdateChecker.isVersion("2.1", newerThan: "2.2"))
    }

    func testNewVersionIsAnnouncedOnceAndStaysAvailable() async {
        let first = checker(store: "2.3")
        await first.checkIfNeeded()
        XCTAssertEqual(first.versionToAnnounce, "2.3")
        first.markAnnounced()
        XCTAssertNil(first.versionToAnnounce)

        let relaunched = checker(store: "2.3")
        XCTAssertNil(relaunched.versionToAnnounce)
        XCTAssertEqual(relaunched.availableVersion, "2.3")

        // The next one is announced again
        let later = checker(store: "2.4")
        await later.checkIfNeeded(now: Date().addingTimeInterval(25 * 3600))
        XCTAssertEqual(later.versionToAnnounce, "2.4")
    }

    func testNothingOnceInstalled() async {
        await checker(store: "2.3").checkIfNeeded()
        let updated = checker(installed: "2.3", store: "2.3")
        XCTAssertNil(updated.availableVersion)
        XCTAssertNil(updated.versionToAnnounce)
    }

    // TestFlight and the review of Apple run a version the App Store doesn't have yet
    func testNothingWhenAheadOfTheAppStore() async {
        let checker = checker(installed: "2.3", store: "2.2")
        await checker.checkIfNeeded()
        XCTAssertEqual(requests, 1)
        XCTAssertNil(checker.availableVersion)
    }

    func testNothingWhenIOSIsTooOld() async {
        let checker = checker(store: "2.3", minimumOS: "19.0")
        await checker.checkIfNeeded()
        XCTAssertNil(checker.availableVersion)
    }

    func testAskedOnceADay() async {
        let checker = checker(store: "2.2")
        let now = Date()
        await checker.checkIfNeeded(now: now)
        await checker.checkIfNeeded(now: now.addingTimeInterval(23 * 3600))
        XCTAssertEqual(requests, 1)
        await checker.checkIfNeeded(now: now.addingTimeInterval(25 * 3600))
        XCTAssertEqual(requests, 2)
    }

    func testWithoutNetworkItIsTriedAgain() async {
        let checker = checker(store: nil)
        await checker.checkIfNeeded()
        await checker.checkIfNeeded()
        XCTAssertEqual(requests, 2)
        XCTAssertNil(checker.availableVersion)
    }

    func testUnreadableAnswerIsIgnored() {
        XCTAssertNil(UpdateChecker.release(from: Data(#"{"resultCount":0,"results":[]}"#.utf8)))
        XCTAssertNil(UpdateChecker.release(from: Data("<html>".utf8)))
    }
}
