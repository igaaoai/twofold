# Twofold

A tiny menu bar authenticator for macOS 26+, built in SwiftUI with Liquid Glass.

- **Open it:** press **⌘.** from anywhere and it appears in the middle of the screen, like Spotlight. Or click the key icon in the menu bar.
- **Find a code:** start typing, press **Return** (or click), and the code is on your clipboard. Then **⌘V** into the app you were in. Press **↓** on an empty search to see every account.
- **From Spotlight:** **⌘Space** → type the service name → **Return**. Twofold copies a fresh code and puts you back where you were.
- **Import from Google Authenticator:** on the phone, *Transfer accounts → Export*. Photograph the QR code, then use **＋ → Photo** (or copy the image and use **＋ → Paste**). If the export has several QR codes, import each one.
- **Add by hand:** **＋ → Key** takes a setup key or an `otpauth://` link.
- Right-click an account to edit or delete it (deleting can be undone from the banner).

## Security

- Secrets live in one item in your login Keychain, and the app has no network code.
- Copied codes are marked so clipboard managers skip them, and they're cleared after 60 seconds.
- Spotlight only gets service and account names, never secrets or codes. You can turn it off in Settings.
- Settings has an optional Touch ID lock.

## Build

Needs only the Command Line Tools (no Xcode):

```bash
./scripts/build.sh --install   # builds, installs to ~/Applications and launches
swift run -c release SelfTest  # RFC 6238 vectors, link and export parsing, QR decoding
```

The app is ad-hoc signed, so after each rebuild macOS asks once to let Twofold access its Keychain item. Choose **Always Allow**.

`Twofold --demo` runs with fake accounts and never touches the Keychain.
