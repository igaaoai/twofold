# Twofold

A tiny two-factor authenticator that lives in your Mac's menu bar. Press a shortcut, type a few letters, hit Return, and the code is on your clipboard.

Built in SwiftUI with Liquid Glass. Free, open source, no account, no network, no tracking.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/list-dark.png">
    <img src="docs/screenshots/list-light.png" alt="Twofold showing a list of accounts with their current codes" width="640">
  </picture>
</p>

<p align="center">
  <a href="https://github.com/igaaoai/twofold/releases/latest"><b>Download for macOS</b></a> · macOS 26 or later · Apple silicon and Intel
</p>

## Features

- **Spotlight-style panel:** press **⌥⌘.** from anywhere (you can change it in Settings) and Twofold opens in the middle of the screen. Or click the key icon in the menu bar.
- **Type, Return, paste:** your accounts are right there. Start typing to filter, use **↑↓** to pick, press **Return**, and the code is copied. **⌘V** into the app you were in.
- **From macOS Spotlight:** **⌘Space**, type the service name, **Return**. Twofold copies a fresh code and puts you back where you were.
- **Add accounts** from **Add Account** (**⌘N**): choose a photo or screenshot of a QR code, paste a copied QR image or `otpauth://` link, or type the setup key.
- **Import from Google Authenticator:** on the phone, go to *Transfer accounts → Export*, take a photo of each QR code, then choose those photos in Twofold.
- **Edit or delete:** right-click an account. Deleting can be undone from the banner.
- Supports TOTP with SHA-1, SHA-256 and SHA-512, 6 to 8 digits, any period.

## Install

1. Download **Twofold-x.y.z.zip** from the [latest release](https://github.com/igaaoai/twofold/releases/latest), unzip it and drag **Twofold** to **Applications**.
2. Open it. Twofold isn't notarized by Apple yet, so macOS says it can't verify the app. Click **Done**, then open **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to Twofold. You only do this once.
3. After you update Twofold, macOS may ask once whether it can use its Keychain item. Choose **Always Allow**.

Prefer to build it yourself? You only need the Command Line Tools, not Xcode:

```bash
xcode-select --install          # once, if you don't have them
git clone https://github.com/igaaoai/twofold.git
cd twofold
./scripts/build.sh --install    # builds, copies to ~/Applications and launches
```

Self-built copies are ad-hoc signed, so macOS asks for Keychain access again after each rebuild.

To have it start with your Mac, turn on **Open at Login** in Settings (**⌘,** while the panel is open).

## Screenshots

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/add-dark.png">
    <img src="docs/screenshots/add-light.png" alt="Add Account: choose a QR image, paste from the clipboard, or enter a setup key" width="420">
  </picture>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-dark.png">
    <img src="docs/screenshots/settings-light.png" alt="Settings: shortcut, open at login, Spotlight and Touch ID" width="420">
  </picture>
</p>

## Privacy and security

- Secrets live in one item in your login Keychain. The app has no network code.
- Copied codes are marked so clipboard managers skip them, and they're cleared after 60 seconds.
- Spotlight only gets service and account names, never secrets or codes. You can turn it off in Settings.
- Settings has an optional Touch ID lock.

There is no backup or sync yet. **Keep your recovery codes** for each service somewhere safe.

See [SECURITY.md](SECURITY.md) for the details and how to report a vulnerability privately.

## Uninstall

Quit Twofold (**⌘Q** in the panel), move **Twofold** from Applications to the Trash, then remove its data:

```bash
security delete-generic-password -s io.github.igaaoai.twofold.vault   # your accounts, permanently
defaults delete io.github.igaaoai.twofold                              # settings
```

## Development

```bash
swift build                      # debug build
swift run -c release SelfTest    # RFC 6238 vectors, link and export parsing, QR decoding, Keychain migration
.build/release/Twofold --demo    # fake accounts, never touches the Keychain
# For screenshots: --show add|key|settings|search|banner|spotlight, --empty, --light/--dark
```

The code is split into `TwofoldCore` (accounts, TOTP, import parsing, Keychain vault, no UI) and `Twofold` (the AppKit/SwiftUI app).

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE)
