# Contributing

Thanks for helping. A few ground rules keep Twofold small and trustworthy:

- **No network code and no third-party dependencies.** Everything Twofold needs is in Apple's SDK. That makes the whole app easy to audit.
- **Secrets never leave the Keychain**: not to disk, logs, Spotlight or analytics.
- Keep `TwofoldCore` free of UI code so it can be tested on its own.

## Before opening a pull request

```bash
swift build -c release
swift run -c release SelfTest
```

Both must pass. If you change parsing or code generation, add a check to `Sources/SelfTest/main.swift`.

For anything bigger than a bug fix, please open an issue first so we can agree on the approach.

Security issues go through private reporting, not public issues. See [SECURITY.md](SECURITY.md).
