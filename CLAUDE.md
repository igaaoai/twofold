# Twofold — notes for Claude

Menu bar 2FA authenticator for macOS 26+, Swift Package (no Xcode project), no dependencies, no network code.

- Build/install: `./scripts/build.sh --install`. Tests: `swift run -c release SelfTest` (`--skip-keychain` in CI).
- `TwofoldCore`: accounts, TOTP, import parsing, `KeychainVault`. `Twofold`: AppKit/SwiftUI app. Keep UI out of Core.
- Bundle ID `io.github.igaaoai.twofold`; vault in the Keychain item `io.github.igaaoai.twofold.vault`.
- Earlier builds used `local.twofold.app` / `local.twofold.vault`. `KeychainVault.load()` moves the old item and deletes it only after the copy reads back identical; `Migration.run()` copies settings and keeps ⌘. for upgraders. Don't remove these until nobody runs a pre-December-2026 build.
- Ad-hoc signed: every rebuild makes macOS ask again for Keychain access ("Always Allow").
- `@State` needs Xcode's macro plugin, so view state lives in `Store`/`Draft` (Command Line Tools only).
- Global shortcut uses Carbon `RegisterEventHotKey` (no Accessibility permission). It is paused while Settings is recording a new one.

## Estado atual

08/12/2026, branch `public-readiness` (não mesclado em `main`):
- Feito: licença MIT, SECURITY.md, CONTRIBUTING.md, CHANGELOG.md, README para uso público, CI (GitHub Actions, `macos-26`), templates de issue.
- Feito: novo bundle ID com migração automática do cofre e das configurações (testado na instalação real: cofre migrado, item antigo removido).
- Feito: atalho global configurável em Ajustes (padrão ⌥⌘. para instalações novas; quem atualiza mantém ⌘.).
- Repositório ainda **privado**. Falta decidir: histórico/e-mail dos commits antes de abrir, conta Apple Developer (assinatura + notarização + DMG/Homebrew).
- Próximo: backup/exportação criptografada, leitura de QR na tela, importar de outros apps (2FAS, Aegis, Bitwarden).
- CI ainda não rodou (só roda em `main` e em PRs); conferir se o runner `macos-26` existe quando abrir o PR.
