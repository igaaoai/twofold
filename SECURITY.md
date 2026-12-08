# Security

Twofold holds two-factor secrets, so security reports get priority.

## Reporting a vulnerability

Please **don't open a public issue**. Use GitHub's private reporting instead: on the repository page, open **Security → Report a vulnerability**. Include what you found, how to reproduce it, and which version or commit you tested.

You should hear back within a week. Once a fix ships, you'll be credited in the release notes unless you'd rather not be.

## What Twofold does to protect your secrets

- All accounts live in a single item in your **login Keychain** (`io.github.igaaoai.twofold.vault`), readable only while the Mac is unlocked. Nothing is written to disk in plain text.
- The app has **no network code**. It never sends or receives anything.
- Copied codes are marked `org.nspasteboard.ConcealedType` so clipboard managers skip them, and are cleared from the clipboard after 60 seconds if nothing else replaced them.
- Spotlight only receives service and account names, never secrets or codes. It can be turned off in Settings.
- An optional Touch ID (or password) lock protects the panel and Spotlight copies.

## What it does not protect against

- Malware running as your user while the Mac is unlocked can read the clipboard and, after you allow it, the Keychain item.
- Anyone who can unlock your Mac account can open Twofold unless the Touch ID lock is on.
- Twofold doesn't back up your accounts yet. If you lose the Mac or its Keychain, you lose the codes. Keep your services' recovery codes somewhere safe.

## Supported versions

Only the latest release (or `main`) gets security fixes.
