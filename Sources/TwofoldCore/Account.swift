import CryptoKit
import Foundation

public struct Account: Codable, Identifiable, Hashable, Sendable {
    public enum Algorithm: String, Codable, Sendable, CaseIterable {
        case sha1 = "SHA1"
        case sha256 = "SHA256"
        case sha512 = "SHA512"
    }

    public var id: UUID
    public var issuer: String
    public var name: String
    public var secret: Data
    public var algorithm: Algorithm
    public var digits: Int
    public var period: Int

    public init(
        id: UUID = UUID(),
        issuer: String,
        name: String,
        secret: Data,
        algorithm: Algorithm = .sha1,
        digits: Int = 6,
        period: Int = 30
    ) {
        self.id = id
        self.issuer = issuer
        self.name = name
        self.secret = secret
        self.algorithm = algorithm
        self.digits = min(max(digits, 6), 8)
        self.period = max(period, 1)
    }

    /// The name shown in bold: the service, or the account name when there is no service.
    public var displayIssuer: String {
        if !issuer.isEmpty { return issuer }
        return name.isEmpty ? "Account" : name
    }

    /// The secondary line, shown only when it adds something.
    public var subtitle: String? {
        issuer.isEmpty || name.isEmpty ? nil : name
    }
}

// MARK: - TOTP (RFC 6238)

extension Account {
    public func code(at date: Date = .now) -> String {
        let counter = UInt64(max(0, date.timeIntervalSince1970) / Double(period))
        return Self.hotp(secret: secret, counter: counter, digits: digits, algorithm: algorithm)
    }

    public func secondsRemaining(at date: Date = .now) -> Double {
        let period = Double(self.period)
        return period - date.timeIntervalSince1970.truncatingRemainder(dividingBy: period)
    }

    /// RFC 4226 HOTP with dynamic truncation.
    public static func hotp(secret: Data, counter: UInt64, digits: Int, algorithm: Algorithm) -> String {
        var bigEndian = counter.bigEndian
        let message = withUnsafeBytes(of: &bigEndian) { Data($0) }
        let key = SymmetricKey(data: secret)

        let mac: [UInt8]
        switch algorithm {
        case .sha1: mac = Array(HMAC<Insecure.SHA1>.authenticationCode(for: message, using: key))
        case .sha256: mac = Array(HMAC<SHA256>.authenticationCode(for: message, using: key))
        case .sha512: mac = Array(HMAC<SHA512>.authenticationCode(for: message, using: key))
        }

        let offset = Int(mac[mac.count - 1] & 0x0F)
        let truncated = (UInt64(mac[offset] & 0x7F) << 24)
            | (UInt64(mac[offset + 1]) << 16)
            | (UInt64(mac[offset + 2]) << 8)
            | UInt64(mac[offset + 3])

        var modulus: UInt64 = 1
        for _ in 0..<digits { modulus *= 10 }
        let value = String(truncated % modulus)
        return String(repeating: "0", count: max(0, digits - value.count)) + value
    }
}
