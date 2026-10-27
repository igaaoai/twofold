import Foundation

// MARK: - otpauth://totp/Issuer:name?secret=…

extension Account {
    public init(otpauthURI string: String) throws {
        guard
            let components = URLComponents(string: string.trimmingCharacters(in: .whitespacesAndNewlines)),
            components.scheme?.lowercased() == "otpauth"
        else { throw ImportError.invalidLink }
        guard components.host?.lowercased() == "totp" else { throw ImportError.unsupportedType }

        var query: [String: String] = [:]
        for item in components.queryItems ?? [] where query[item.name.lowercased()] == nil {
            query[item.name.lowercased()] = item.value ?? ""
        }

        guard let secretText = query["secret"], !secretText.isEmpty else { throw ImportError.missingSecret }
        guard let secret = Base32.decode(secretText) else { throw ImportError.invalidSecret }

        var label = components.path
        if label.hasPrefix("/") { label.removeFirst() }
        let (labelIssuer, name) = Self.splitLabel(label)
        let issuer = (query["issuer"]).flatMap { $0.isEmpty ? nil : $0 } ?? labelIssuer

        self.init(
            issuer: issuer,
            name: name,
            secret: secret,
            algorithm: Algorithm(rawValue: (query["algorithm"] ?? "SHA1").uppercased()) ?? .sha1,
            digits: Int(query["digits"] ?? "") ?? 6,
            period: Int(query["period"] ?? "") ?? 30
        )
    }

    /// Splits "Issuer:name" labels. A label with no colon is just a name.
    static func splitLabel(_ label: String) -> (issuer: String, name: String) {
        guard let colon = label.firstIndex(of: ":") else {
            return ("", label.trimmingCharacters(in: .whitespaces))
        }
        return (
            String(label[..<colon]).trimmingCharacters(in: .whitespaces),
            String(label[label.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
        )
    }
}

// MARK: - otpauth-migration://offline?data=… (Google Authenticator export)

/// Google Authenticator’s export QR holds a base64 protobuf `MigrationPayload`.
public enum Migration {
    public static func parse(_ string: String) throws -> ImportResult {
        guard
            let components = URLComponents(string: string.trimmingCharacters(in: .whitespacesAndNewlines)),
            components.scheme?.lowercased() == "otpauth-migration",
            let encoded = components.queryItems?.first(where: { $0.name == "data" })?.value
        else { throw ImportError.invalidLink }

        // Some tools turn "+" into a space or use the URL-safe alphabet.
        var base64 = encoded
            .replacingOccurrences(of: " ", with: "+")
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while base64.count % 4 != 0 { base64 += "=" }
        guard let payload = Data(base64Encoded: base64) else { throw ImportError.invalidMigrationData }

        var result = ImportResult()
        var batchSize = 0
        var batchIndex = 0
        var reader = ProtoReader(payload)
        while let (field, wireType) = try reader.nextField() {
            switch (field, wireType) {
            case (1, 2):
                if let account = try parseParameters(reader.bytes()) {
                    result.accounts.append(account)
                } else {
                    result.skipped += 1
                }
            case (3, 0): batchSize = Int(try reader.varint())
            case (4, 0): batchIndex = Int(try reader.varint())
            default: try reader.skip(wireType)
            }
        }
        if batchSize > 1 {
            result.batch = .init(index: batchIndex + 1, size: batchSize)
        }
        return result
    }

    /// Returns nil for entries that can’t be shown as time-based codes.
    private static func parseParameters(_ bytes: [UInt8]) throws -> Account? {
        var secret = Data()
        var name = ""
        var issuer = ""
        var algorithm = Account.Algorithm.sha1
        var digits = 6
        var isTOTP = true

        var reader = ProtoReader(Data(bytes))
        while let (field, wireType) = try reader.nextField() {
            switch (field, wireType) {
            case (1, 2): secret = Data(try reader.bytes())
            case (2, 2): name = String(decoding: try reader.bytes(), as: UTF8.self)
            case (3, 2): issuer = String(decoding: try reader.bytes(), as: UTF8.self)
            case (4, 0):
                switch try reader.varint() {
                case 2: algorithm = .sha256
                case 3: algorithm = .sha512
                case 4: return nil  // MD5
                default: algorithm = .sha1
                }
            case (5, 0): digits = try reader.varint() == 2 ? 8 : 6
            case (6, 0): isTOTP = try reader.varint() != 1  // 1 = HOTP
            default: try reader.skip(wireType)
            }
        }
        guard isTOTP, !secret.isEmpty else { return nil }

        // Names usually arrive as "Issuer:account".
        let (labelIssuer, labelName) = Account.splitLabel(name)
        if issuer.isEmpty {
            issuer = labelIssuer
            name = labelName
        } else if labelIssuer.caseInsensitiveCompare(issuer) == .orderedSame {
            name = labelName
        }
        return Account(issuer: issuer, name: name, secret: secret, algorithm: algorithm, digits: digits)
    }
}

/// Just enough protobuf to read the migration payload.
struct ProtoReader {
    private let data: [UInt8]
    private var index = 0

    init(_ data: Data) { self.data = Array(data) }

    mutating func nextField() throws -> (Int, Int)? {
        guard index < data.count else { return nil }
        let key = try varint()
        return (Int(key >> 3), Int(key & 7))
    }

    mutating func varint() throws -> UInt64 {
        var result: UInt64 = 0
        var shift: UInt64 = 0
        while true {
            guard index < data.count, shift < 64 else { throw ImportError.invalidMigrationData }
            let byte = data[index]
            index += 1
            result |= UInt64(byte & 0x7F) << shift
            if byte & 0x80 == 0 { return result }
            shift += 7
        }
    }

    mutating func bytes() throws -> [UInt8] {
        let length = try varint()
        guard length <= UInt64(data.count - index) else { throw ImportError.invalidMigrationData }
        let end = index + Int(length)
        defer { index = end }
        return Array(data[index..<end])
    }

    mutating func skip(_ wireType: Int) throws {
        switch wireType {
        case 0: _ = try varint()
        case 1: try advance(8)
        case 2: _ = try bytes()
        case 5: try advance(4)
        default: throw ImportError.invalidMigrationData
        }
    }

    private mutating func advance(_ count: Int) throws {
        guard index + count <= data.count else { throw ImportError.invalidMigrationData }
        index += count
    }
}
