import CoreImage
import Foundation
import TwofoldCore

var failures = 0

func check(_ condition: Bool, _ label: String) {
    print(condition ? "  ✓" : "  ✗", label)
    if !condition { failures += 1 }
}

print("RFC 6238 test vectors")
let secrets: [(Account.Algorithm, Data)] = [
    (.sha1, Data("12345678901234567890".utf8)),
    (.sha256, Data("12345678901234567890123456789012".utf8)),
    (.sha512, Data("1234567890123456789012345678901234567890123456789012345678901234".utf8)),
]
let vectors: [(TimeInterval, [String])] = [
    (59, ["94287082", "46119246", "90693936"]),
    (1_111_111_109, ["07081804", "68084774", "25091201"]),
    (1_111_111_111, ["14050471", "67062674", "99943326"]),
    (1_234_567_890, ["89005924", "91819424", "93441116"]),
    (2_000_000_000, ["69279037", "90698825", "38618901"]),
    (20_000_000_000, ["65353130", "77737706", "47863826"]),
]
for (time, expected) in vectors {
    for (index, (algorithm, secret)) in secrets.enumerated() {
        let account = Account(issuer: "RFC", name: "", secret: secret, algorithm: algorithm, digits: 8)
        let code = account.code(at: Date(timeIntervalSince1970: time))
        check(code == expected[index], "\(algorithm.rawValue) t=\(Int(time)) → \(code)")
    }
}

print("Base32")
let helloSecret = Data("Hello!".utf8) + Data([0xDE, 0xAD, 0xBE, 0xEF])
check(Base32.encode(helloSecret) == "JBSWY3DPEHPK3PXP", "encode")
check(Base32.decode("jbsw y3dp ehpk 3pxp") == helloSecret, "decode, lowercase with spaces")
check(Base32.decode("not base32!") == nil, "rejects invalid key")

print("otpauth:// links")
do {
    let account = try Account(otpauthURI: "otpauth://totp/ACME%20Co:john.doe@email.com?secret=HXDMVJECJJWSRB3HWIZR4IFUGFTMXBOZ&issuer=ACME%20Co&algorithm=SHA256&digits=8&period=60")
    check(account.issuer == "ACME Co", "issuer")
    check(account.name == "john.doe@email.com", "name")
    check(account.algorithm == .sha256 && account.digits == 8 && account.period == 60, "parameters")
    let bare = try Account(otpauthURI: "otpauth://totp/alice?secret=JBSWY3DPEHPK3PXP")
    check(bare.issuer == "" && bare.name == "alice" && bare.digits == 6 && bare.period == 30, "defaults")
} catch {
    check(false, "parse failed: \(error)")
}
check((try? Account(otpauthURI: "otpauth://hotp/x?secret=JBSWY3DPEHPK3PXP")) == nil, "rejects HOTP")

print("Google Authenticator export")
let migrationLink = "otpauth-migration://offline?data=CjEKCkhlbGxvId6tvu8SGEV4YW1wbGU6YWxpY2VAZ29vZ2xlLmNvbRoHRXhhbXBsZTAC"
do {
    let result = try Importer.parse(text: migrationLink)
    check(result.accounts.count == 1, "one account")
    if let account = result.accounts.first {
        check(account.issuer == "Example", "issuer")
        check(account.name == "alice@google.com", "name without issuer prefix")
        check(account.secret == helloSecret, "secret")
    }
} catch {
    check(false, "parse failed: \(error)")
}

print("QR code from an image")
do {
    let filter = CIFilter(name: "CIQRCodeGenerator")!
    filter.setValue(Data(migrationLink.utf8), forKey: "inputMessage")
    let qr = filter.outputImage!.transformed(by: CGAffineTransform(scaleX: 12, y: 12))
    let padded = qr.composited(over: CIImage(color: .white).cropped(to: qr.extent.insetBy(dx: -60, dy: -60)))
    let image = CIContext().createCGImage(padded, from: padded.extent)!
    let result = try Importer.parse(image: image)
    check(result.accounts.first?.secret == helloSecret, "decoded export QR")
} catch {
    check(false, "QR failed: \(error)")
}

print("Keychain vault migration")
if CommandLine.arguments.contains("--skip-keychain") {
    print("  – skipped")
} else {
    let suffix = UUID().uuidString
    let oldVault = KeychainVault(service: "io.github.igaaoai.twofold.selftest.old.\(suffix)", legacyServices: [])
    let newVault = KeychainVault(service: "io.github.igaaoai.twofold.selftest.new.\(suffix)", legacyServices: ["io.github.igaaoai.twofold.selftest.old.\(suffix)"])
    defer { oldVault.destroy(); newVault.destroy() }
    do {
        let accounts = [Account(issuer: "Test", name: "self", secret: helloSecret)]
        try oldVault.save(accounts)
        check(try newVault.load() == accounts, "reads the old item into the new one")
        check(try oldVault.load().isEmpty, "removes the old item after copying")
        check(try newVault.load() == accounts, "new item persists")
    } catch {
        check(false, "keychain failed: \(error)")
    }
}

print(failures == 0 ? "\nAll checks passed." : "\n\(failures) check(s) failed.")
exit(failures == 0 ? 0 : 1)
