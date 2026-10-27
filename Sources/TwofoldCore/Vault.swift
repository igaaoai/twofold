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
    private let service = "local.twofold.vault"
    private let account = "accounts"

    public init() {}

    private var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    public func load() throws -> [Account] {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return [] }
        guard status == errSecSuccess, let data = result as? Data else { throw VaultError(status: status) }
        return try JSONDecoder().decode([Account].self, from: data)
    }

    public func save(_ accounts: [Account]) throws {
        let data = try JSONEncoder().encode(accounts)
        let status = SecItemUpdate(baseQuery as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            var item = baseQuery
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
}

/// For demos and previews; never persists.
public final class MemoryVault: Vault, @unchecked Sendable {
    private let lock = NSLock()
    private var accounts: [Account]

    public init(_ accounts: [Account] = []) { self.accounts = accounts }

    public func load() throws -> [Account] { lock.withLock { accounts } }
    public func save(_ accounts: [Account]) throws { lock.withLock { self.accounts = accounts } }
}
