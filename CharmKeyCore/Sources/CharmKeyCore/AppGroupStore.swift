import Foundation

public enum CharmKeyConstants {
    public static let appGroupIdentifier = "group.com.charmkey.shared"
    public static let snapshotUpdatedNotification = "com.charmkey.snapshot.updated"
}

/// Persists configuration, crush profiles, and the latest Back-Tap screenshot snapshot
/// inside the shared App Group container so the Host App, App Intent (Shortcuts),
/// and Keyboard Extension stay seamlessly in sync.
public final class AppGroupStore: @unchecked Sendable {
    private let baseDirectory: URL
    private let lock = NSLock()
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public static let shared = AppGroupStore(appGroupIdentifier: CharmKeyConstants.appGroupIdentifier)

    public init(appGroupIdentifier: String = CharmKeyConstants.appGroupIdentifier) {
        if let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier) {
            self.baseDirectory = containerURL.appendingPathComponent("CharmKeyData", isDirectory: true)
        } else {
            let fallback = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.baseDirectory = fallback.appendingPathComponent("CharmKeyData", isDirectory: true)
        }
        self.encoder = JSONEncoder()
        self.encoder.dateEncodingStrategy = .iso8601
        self.encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601
        ensureDirectoryExists()
    }

    public init(directoryURL: URL) {
        self.baseDirectory = directoryURL
        self.encoder = JSONEncoder()
        self.encoder.dateEncodingStrategy = .iso8601
        self.encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601
        ensureDirectoryExists()
    }

    private func ensureDirectoryExists() {
        try? FileManager.default.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
    }

    private var configURL: URL { baseDirectory.appendingPathComponent("server_config.json") }
    private var profilesURL: URL { baseDirectory.appendingPathComponent("crush_profiles.json") }
    private var snapshotURL: URL { baseDirectory.appendingPathComponent("keyboard_snapshot.json") }

    // MARK: - Server Config

    public func loadConfig() -> ServerConfig {
        lock.withLock {
            guard let data = try? Data(contentsOf: configURL),
                  let decoded = try? decoder.decode(ServerConfig.self, from: data) else {
                return ServerConfig()
            }
            return decoded
        }
    }

    public func saveConfig(_ config: ServerConfig) throws {
        try lock.withLock {
            ensureDirectoryExists()
            let data = try encoder.encode(config)
            try data.write(to: configURL, options: .atomic)
        }
    }

    // MARK: - Crush Profiles

    public func loadProfiles() -> [CrushProfile] {
        lock.withLock {
            guard let data = try? Data(contentsOf: profilesURL),
                  let decoded = try? decoder.decode([CrushProfile].self, from: data),
                  !decoded.isEmpty else {
                return CrushProfile.sampleProfiles
            }
            return decoded
        }
    }

    public func saveProfiles(_ profiles: [CrushProfile]) throws {
        try lock.withLock {
            ensureDirectoryExists()
            let data = try encoder.encode(profiles)
            try data.write(to: profilesURL, options: .atomic)
        }
    }

    public func upsertProfile(_ profile: CrushProfile) throws {
        var existing = loadProfiles()
        if let idx = existing.firstIndex(where: { $0.id == profile.id }) {
            existing[idx] = profile
        } else {
            existing.insert(profile, at: 0)
        }
        try saveProfiles(existing)
    }

    /// Finds an existing crush profile matching a screenshot header contact name, or returns the first active profile.
    public func matchOrDefaultProfile(contactName: String?) -> CrushProfile {
        let profiles = loadProfiles()
        if let name = contactName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            if let exact = profiles.first(where: { $0.nickname == name || name.contains($0.nickname) || $0.nickname.contains(name) }) {
                return exact
            }
        }
        return profiles.first ?? CrushProfile.sampleProfiles[0]
    }

    // MARK: - Shared Keyboard Snapshot

    public func loadSnapshot() -> SharedKeyboardSnapshot? {
        lock.withLock {
            guard let data = try? Data(contentsOf: snapshotURL),
                  let decoded = try? decoder.decode(SharedKeyboardSnapshot.self, from: data) else {
                return nil
            }
            return decoded
        }
    }

    public func saveSnapshot(_ snapshot: SharedKeyboardSnapshot) throws {
        try lock.withLock {
            ensureDirectoryExists()
            let data = try encoder.encode(snapshot)
            try data.write(to: snapshotURL, options: .atomic)
        }
        notifyDarwinSnapshotUpdated()
    }

    private func notifyDarwinSnapshotUpdated() {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        let name = CFNotificationName(CharmKeyConstants.snapshotUpdatedNotification as CFString)
        CFNotificationCenterPostNotification(center, name, nil, nil, true)
    }
}
