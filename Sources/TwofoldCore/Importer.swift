import CoreGraphics
import Foundation
import ImageIO
import Vision

public enum ImportError: LocalizedError, Equatable {
    case invalidLink
    case missingSecret
    case invalidSecret
    case unsupportedType
    case invalidMigrationData
    case noQRCode
    case unreadableImage
    case nothingFound

    public var errorDescription: String? {
        switch self {
        case .invalidLink: "That doesn’t look like a 2FA link."
        case .missingSecret: "That link has no setup key."
        case .invalidSecret: "That setup key isn’t valid."
        case .unsupportedType: "Only time-based codes are supported."
        case .invalidMigrationData: "That Google Authenticator export couldn’t be read."
        case .noQRCode: "No QR code found. Try a sharper, closer photo."
        case .unreadableImage: "That image couldn’t be opened."
        case .nothingFound: "No 2FA codes found there."
        }
    }
}

public struct ImportResult: Sendable {
    public struct Batch: Sendable, Equatable {
        public var index: Int
        public var size: Int
    }

    public var accounts: [Account] = []
    /// Entries that were recognised but can’t be used (counter-based or MD5 codes).
    public var skipped = 0
    /// Google Authenticator splits big exports across several QR codes.
    public var batch: Batch?

    public init() {}

    public mutating func merge(_ other: ImportResult) {
        accounts += other.accounts
        skipped += other.skipped
        batch = other.batch ?? batch
    }
}

public enum Importer {
    /// Accepts `otpauth://` and `otpauth-migration://` links, one per line.
    public static func parse(text: String) throws -> ImportResult {
        var result = ImportResult()
        var lastError: Error?
        let lines = text
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }

        for line in lines where !line.isEmpty {
            do {
                let lowered = line.lowercased()
                if lowered.hasPrefix("otpauth-migration://") {
                    result.merge(try Migration.parse(line))
                } else if lowered.hasPrefix("otpauth://") {
                    result.accounts.append(try Account(otpauthURI: line))
                } else {
                    lastError = ImportError.invalidLink
                }
            } catch {
                lastError = error
            }
        }

        if result.accounts.isEmpty && result.skipped == 0 {
            throw lastError ?? ImportError.nothingFound
        }
        return result
    }

    public static func parse(image: CGImage) throws -> ImportResult {
        let payloads = try QRReader.payloads(in: image)
        guard !payloads.isEmpty else { throw ImportError.noQRCode }
        return try parse(text: payloads.joined(separator: "\n"))
    }

    public static func parse(imageAt url: URL) throws -> ImportResult {
        guard
            let source = CGImageSourceCreateWithURL(url as CFURL, nil),
            let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
        else { throw ImportError.unreadableImage }
        return try parse(image: image)
    }
}

public enum QRReader {
    public static func payloads(in image: CGImage) throws -> [String] {
        let request = VNDetectBarcodesRequest()
        request.symbologies = [.qr]
        try VNImageRequestHandler(cgImage: image).perform([request])
        return (request.results ?? []).compactMap(\.payloadStringValue)
    }
}
