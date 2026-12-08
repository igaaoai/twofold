import Foundation

/// Carries settings over from builds that used the bundle ID `local.twofold.app`.
/// The vault itself is moved by `KeychainVault`.
enum Migration {
    static let legacyDomain = "local.twofold.app"
    private static let doneKey = "migratedFromLegacyDomain"
    private static let keys = ["requireAuth", "spotlightEnabled", "lastUsed"]

    static func run(_ defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: doneKey) else { return }
        defer { defaults.set(true, forKey: doneKey) }
        guard let old = defaults.persistentDomain(forName: legacyDomain), !old.isEmpty else { return }
        for key in keys {
            if let value = old[key], defaults.object(forKey: key) == nil { defaults.set(value, forKey: key) }
        }
        // People upgrading keep the ⌘. shortcut they already know.
        if defaults.data(forKey: "shortcut") == nil, let data = try? JSONEncoder().encode(Shortcut.legacy) {
            defaults.set(data, forKey: "shortcut")
        }
    }
}
