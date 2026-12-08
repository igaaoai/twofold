# Twofold — notes for Claude

Menu bar 2FA authenticator for macOS 26+, Swift Package (no Xcode project), no dependencies, no network code.

- Build/install: `./scripts/build.sh --install`. Tests: `swift run -c release SelfTest` (`--skip-keychain` in CI).
- `TwofoldCore`: accounts, TOTP, import parsing, `KeychainVault`. `Twofold`: AppKit/SwiftUI app. Keep UI out of Core.
- Bundle ID `io.github.igaaoai.twofold`; vault in the Keychain item `io.github.igaaoai.twofold.vault`.
- Earlier builds used `local.twofold.app` / `local.twofold.vault`. `KeychainVault.load()` moves the old item and deletes it only after the copy reads back identical; `Migration.run()` copies settings and keeps ⌘. for upgraders. Don't remove these until nobody runs a pre-December-2026 build.
- Ad-hoc signed: every rebuild makes macOS ask again for Keychain access ("Always Allow").
- `@State` works with the Command Line Tools (Swift 6.4), but shared view state still lives in `Store`/`Draft`.
- UI screenshots: `.build/release/Twofold --demo [--backdrop] [--spotlight] --show <list|add|key|settings|search|banner> [--empty] [--light|--dark]` (run the bare binary, not the .app: the .app reads your real settings domain), then capture the window with `screencapture -R` (offscreen `ImageRenderer` can't draw text fields or toggles, so the old `--snapshot` was removed).
- Global shortcut uses Carbon `RegisterEventHotKey` (no Accessibility permission). It is paused while Settings is recording a new one.

## Estado atual

08/12/2026 — versão 1.1.0:
- Feito: interface nova, atalho configurável, novo bundle ID com migração (testada na instalação real), licença MIT, SECURITY/CONTRIBUTING/CHANGELOG, README com screenshots (`docs/screenshots/`) e instruções de download.
- Feito: build universal (`scripts/build.sh --universal`), `scripts/release.sh` gera `build/Twofold-<versão>.zip`; workflow `release.yml` publica a release ao criar tag `v*`.
- Feito: histórico reescrito para o e-mail noreply do GitHub (force push único, autorizado em 08/12/2026); este repo usa `user.email` noreply localmente.
- Versão: só em `Sources/Twofold/Version.swift` (o build.sh copia para o Info.plist).
- App sem notarização: quem baixa precisa de "Abrir Mesmo Assim" (explicado no README e nas notas da release).
- Falta: imagem de social preview no GitHub (só pela web), conta Apple Developer para notarizar, backup/exportação criptografada, leitura de QR na tela, importar de outros apps, Homebrew.
