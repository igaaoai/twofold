import Foundation

/// RFC 4648 Base32, the encoding used for 2FA setup keys.
public enum Base32 {
    private static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")
    private static let lookup: [Character: UInt64] = {
        var map: [Character: UInt64] = [:]
        for (index, character) in alphabet.enumerated() { map[character] = UInt64(index) }
        return map
    }()

    /// Decodes a setup key, ignoring case, spaces, dashes and padding.
    public static func decode(_ string: String) -> Data? {
        let cleaned = string.uppercased().filter { !$0.isWhitespace && $0 != "-" && $0 != "=" }
        guard !cleaned.isEmpty else { return nil }

        var buffer: UInt64 = 0
        var bits = 0
        var output = Data()
        for character in cleaned {
            guard let value = lookup[character] else { return nil }
            buffer = ((buffer << 5) | value) & 0xFFFF
            bits += 5
            if bits >= 8 {
                bits -= 8
                output.append(UInt8((buffer >> UInt64(bits)) & 0xFF))
            }
        }
        return output.isEmpty ? nil : output
    }

    public static func encode(_ data: Data) -> String {
        var output = ""
        var buffer: UInt64 = 0
        var bits = 0
        for byte in data {
            buffer = ((buffer << 8) | UInt64(byte)) & 0xFFFF
            bits += 8
            while bits >= 5 {
                bits -= 5
                output.append(alphabet[Int((buffer >> UInt64(bits)) & 31)])
            }
        }
        if bits > 0 {
            output.append(alphabet[Int((buffer << UInt64(5 - bits)) & 31)])
        }
        return output
    }
}
