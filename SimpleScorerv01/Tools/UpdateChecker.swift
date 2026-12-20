//
//  UpdateChecker.swift
//  SimpleScorerv01
//
//  Created by Stephane Giloppe on 12/20/26.
//  Copyright © 2026 Stephane Giloppe. All rights reserved.
//

import Foundation

// Tells when the App Store has a newer version. Asked to Apple once a day at most, nothing about the player is sent.
// Each version is announced once, on the setup screen and never during a game. It stays in the settings after that
@MainActor
class UpdateChecker: ObservableObject {

    static let shared = UpdateChecker()

    static let lastCheckKey = "updateLastCheck"
    static let latestVersionKey = "updateLatestVersion"
    static let announcedVersionKey = "updateAnnouncedVersion"

    // Newer version waiting on the App Store
    @Published private(set) var availableVersion: String?
    // Same, until the player has answered the alert
    @Published private(set) var versionToAnnounce: String?

    private let installedVersion: String
    private let systemVersion: String
    private let defaults: UserDefaults
    private let fetch: () async throws -> Data
    private var isChecking = false

    init(installedVersion: String = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "",
         systemVersion: String = UpdateChecker.currentSystemVersion,
         defaults: UserDefaults = .standard,
         fetch: @escaping () async throws -> Data = UpdateChecker.askAppStore) {
        self.installedVersion = installedVersion
        self.systemVersion = systemVersion
        self.defaults = defaults
        self.fetch = fetch
        // Found by an earlier check, and still not installed
        update(latest: defaults.string(forKey: UpdateChecker.latestVersionKey))
    }

    // When the app opens or comes back. Without network, it is tried again the next time
    func checkIfNeeded(now: Date = Date()) async {
        if let last = defaults.object(forKey: UpdateChecker.lastCheckKey) as? Date,
           (0..<24 * 3600).contains(now.timeIntervalSince(last)) {
            return
        }
        guard !isChecking else { return }
        isChecking = true
        defer { isChecking = false }

        guard let data = try? await fetch(),
              let release = UpdateChecker.release(from: data)
        else { return }

        defaults.set(now, forKey: UpdateChecker.lastCheckKey)
        // A version this iPhone can't install isn't worth a word
        let installable = !UpdateChecker.isVersion(release.minimumOsVersion, newerThan: systemVersion)
        let latest = installable ? release.version : nil
        defaults.set(latest, forKey: UpdateChecker.latestVersionKey)
        update(latest: latest)
    }

    // The alert was answered, Update or Not now : this version isn't announced again
    func markAnnounced() {
        defaults.set(versionToAnnounce, forKey: UpdateChecker.announcedVersionKey)
        versionToAnnounce = nil
    }

    private func update(latest: String?) {
        guard let latest, !installedVersion.isEmpty,
              UpdateChecker.isVersion(latest, newerThan: installedVersion)
        else {
            availableVersion = nil
            versionToAnnounce = nil
            return
        }
        availableVersion = latest
        versionToAnnounce = defaults.string(forKey: UpdateChecker.announcedVersionKey) == latest ? nil : latest
    }

    // MARK: App Store

    struct Release: Decodable {
        let version: String
        let minimumOsVersion: String
    }

    private struct Lookup: Decodable {
        let results: [Release]
    }

    nonisolated static func release(from data: Data) -> Release? {
        try? JSONDecoder().decode(Lookup.self, from: data).results.first
    }

    nonisolated static func askAppStore() async throws -> Data {
        #if DEBUG
        // -demoUpdate <version> : as if the App Store had this version
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "-demoUpdate"), arguments.indices.contains(index + 1) {
            return Data(#"{"results":[{"version":"\#(arguments[index + 1])","minimumOsVersion":"17.0"}]}"#.utf8)
        }
        #endif
        let request = URLRequest(url: AppConfig.appStoreLookupURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        return try await URLSession.shared.data(for: request).0
    }

    nonisolated static var currentSystemVersion: String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
    }

    // Number by number : 2.10 is newer than 2.9, and 2.2.0 is 2.2
    nonisolated static func isVersion(_ version: String, newerThan other: String) -> Bool {
        let numbers = version.split(separator: ".").map { Int($0) ?? 0 }
        let others = other.split(separator: ".").map { Int($0) ?? 0 }
        for index in 0..<max(numbers.count, others.count) {
            let number = index < numbers.count ? numbers[index] : 0
            let reference = index < others.count ? others[index] : 0
            if number != reference {
                return number > reference
            }
        }
        return false
    }
}
