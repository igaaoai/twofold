# Twofold

A tiny two-factor authenticator that lives in your Mac's menu bar. Press a shortcut, type a few letters, hit Return, and the code is on your clipboard.

Built in SwiftUI with Liquid Glass. Free, open source, no account, no network, no tracking.

**Requires macOS 26 (Tahoe) or later.**

## Features

- **Spotlight-style panel:** press **⌥⌘.** from anywhere (you can change it in Settings) and Twofold opens in the middle of the screen. Or click the key icon in the menu bar.
- **Type, Return, paste:** start typing a service name, press **Return**, and the code is copied. **⌘V** into the app you were in. Press **↓** on an empty search to see every account.
- **From macOS Spotlight:** **⌘Space**, type the service name, **Return**. Twofold copies a fresh code and puts you back where you were.
- **Import from Google Authenticator:** on the phone, go to *Transfer accounts → Export*. Take a photo of the QR code, then use **＋ → Photo** (or copy the image and use **＋ → Paste**). If the export has several QR codes, import each one.
- **Add by hand:** **＋ → Key** takes a setup key or an `otpauth://` link.
- **Edit or delete:** right-click an account. Deleting can be undone from the banner.
- Supports TOTP with SHA-1, SHA-256 and SHA-512, 6 to 8 digits, any period.

## Install

Twofold isn't notarized yet, so for now you build it yourself. You only need the Command Line Tools, not Xcode:

```bash
xcode-select --install          # once, if you don't have them
git clone https://github.com/igaaoai/twofold.git
cd twofold
./scripts/build.sh --install    # builds, copies to ~/Applications and launches
```

The app is ad-hoc signed, so the first time (and after each rebuild) macOS asks whether Twofold can use its Keychain item. Choose **Always Allow**.

To have it start with your Mac, turn on **Open at Login** in Settings (**⌘,** while the panel is open).

## Privacy and security

- Secrets live in one item in your login Keychain. The app has no network code.
- Copied codes are marked so clipboard managers skip them, and they're cleared after 60 seconds.
- Spotlight only gets service and account names, never secrets or codes. You can turn it off in Settings.
- Settings has an optional Touch ID lock.

There is no backup or sync yet. **Keep your recovery codes** for each service somewhere safe.

See [SECURITY.md](SECURITY.md) for the details and how to report a vulnerability privately.

## Uninstall

Quit Twofold (**⌘Q** in the panel), delete `~/Applications/Twofold.app`, then remove its data:

```bash
security delete-generic-password -s io.github.igaaoai.twofold.vault   # your accounts, permanently
defaults delete io.github.igaaoai.twofold                              # settings
```

## Development

```bash
swift build                      # debug build
swift run -c release SelfTest    # RFC 6238 vectors, link and export parsing, QR decoding, Keychain migration
.build/release/Twofold --demo    # fake accounts, never touches the Keychain
```

The code is split into `TwofoldCore` (accounts, TOTP, import parsing, Keychain vault, no UI) and `Twofold` (the AppKit/SwiftUI app).

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE)
