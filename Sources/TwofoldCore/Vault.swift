import Foundation
import Security

public protocol Vault: Sendable {
    func load() throws -> [Account]
    func save(_ accounts: [Account]) throws
}

public struct VaultError: LocalizedError {
    public let status: OSStatus
    public var errorDescription: String? {
        let message = SecCopyErrorMessageString(status, nil) as String? ?? "error \(status)"
        return "Keychain: \(message)"
    }
}

/// Keeps every account in one encrypted item in the login keychain. Nothing touches disk or network.
public struct KeychainVault: Vault {
    /// Where the vault lives now.
    public static let defaultService = "io.github.igaaoai.twofold.vault"
    /// Where earlier builds kept it. Read once, moved to `defaultService`, then removed.
    public static let legacyServices = ["local.twofold.vault"]

    private let service: String
    private let legacy: [String]
    private let account = "accounts"

    public init(service: String = KeychainVault.defaultService, legacyServices: [String] = KeychainVault.legacyServices) {
        self.service = service
        self.legacy = legacyServices
    }

    private func query(_ service: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    private func read(_ service: String) throws -> Data? {
        var query = query(service)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw VaultError(status: status) }
        return data
    }

    public func load() throws -> [Account] {
        if let data = try read(service) {
            return try JSONDecoder().decode([Account].self, from: data)
        }
        for old in legacy {
            guard let data = try read(old) else { continue }
            let accounts = try JSONDecoder().decode([Account].self, from: data)
            try save(accounts)
            // Only drop the old item once the new one reads back the same.
            if let copy = try read(service), try JSONDecoder().decode([Account].self, from: copy) == accounts {
                SecItemDelete(query(old) as CFDictionary)
            }
            return accounts
        }
        return []
    }

    public func save(_ accounts: [Account]) throws {
        let data = try JSONEncoder().encode(accounts)
        let status = SecItemUpdate(query(service) as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            var item = query(service)
            item[kSecValueData as String] = data
            item[kSecAttrLabel as String] = "Twofold"
            item[kSecAttrDescription as String] = "Two-factor authentication secrets"
            item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlocked
            let addStatus = SecItemAdd(item as CFDictionary, nil)
            guard addStatus == errSecSuccess else { throw VaultError(status: addStatus) }
        } else if status != errSecSuccess {
            throw VaultError(status: status)
        }
    }

    /// Removes the vault item. Used by the self-test to clean up after itself.
    public func destroy() {
        SecItemDelete(query(service) as CFDictionary)
    }
}

/// For demos and previews; never persists.
public final class MemoryVault: Vault, @unchecked Sendable {
    private let lock = NSLock()
    private var accounts: [Account]

    public init(_ accounts: [Account] = []) { self.accounts = accounts }

    public func load() throws -> [Account] { lock.withLock { accounts } }
    public func save(_ accounts: [Account]) throws { lock.withLock { self.accounts = accounts } }
}
