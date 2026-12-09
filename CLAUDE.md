# Twofold — notes for Claude

Menu bar 2FA authenticator for macOS 26+, Swift Package (no Xcode project), no dependencies, no network code.

- Build/install: `./scripts/build.sh --install`. Tests: `swift run -c release SelfTest` (`--skip-keychain` in CI).
- `TwofoldCore`: accounts, TOTP, import parsing, `KeychainVault`. `Twofold`: AppKit/SwiftUI app. Keep UI out of Core.
- Bundle ID `io.github.igaaoai.twofold`; vault in the Keychain item `io.github.igaaoai.twofold.vault`.
- Earlier builds used `local.twofold.app` / `local.twofold.vault`. `KeychainVault.load()` moves the old item and deletes it only after the copy reads back identical; `Migration.run()` copies settings and keeps ⌘. for upgraders. Don't remove these until nobody runs a pre-December-2026 build.
- Ad-hoc signed: every rebuild makes macOS ask again for Keychain access ("Always Allow").
- `@State` works with the Command Line Tools (Swift 6.4), but shared view state still lives in `Store`/`Draft`.
- Screenshots: `./scripts/screenshots.sh` regenerates `docs/screenshots/*.png` and `docs/social-preview.png` from the demo (needs Screen Recording permission; covers the screen with the demo wallpaper for about a minute). Under the hood: `.build/release/Twofold --demo [--backdrop] [--spotlight] --show <list|add|key|settings|search|banner> [--empty] [--light|--dark]`, captured with `screencapture -R`. Use the bare binary, not the .app, which reads your real settings. Offscreen `ImageRenderer` can't draw text fields or toggles.
- Merging: always merge locally and push. `gh pr merge` or the web button authors the merge commit with the personal email of the GitHub account.
- Global shortcut uses Carbon `RegisterEventHotKey` (no Accessibility permission). It is paused while Settings is recording a new one.

## Estado atual

08/12/2026 — **público**, versão 1.1.0 lançada:
- Repo `igaaoai/twofold` público (recriado limpo em 08/12/2026, só com commits no e-mail noreply). O repo antigo ficou privado e arquivado como `igaaoai/twofold-archive-2026-12`.
- Release v1.1.0 publicada com `Twofold-1.1.0.zip` (universal, sem notarização, testado: baixa, assinatura ad-hoc válida, abre).
- Relato privado de vulnerabilidades ligado; tópicos e descrição configurados.
- Merges: fazer localmente (`git merge`) e dar push. O merge pelo site do GitHub usa o e-mail pessoal da conta enquanto "Keep my email addresses private" estiver desligado.
- Screenshots do README e social preview: `./scripts/screenshots.sh` (testado em 08/12/2026).
- Versão: só em `Sources/Twofold/Version.swift` (o build.sh copia para o Info.plist). Nova versão: subir a versão, seção nova no CHANGELOG, tag `vX.Y.Z` → o workflow `release.yml` publica o zip.
- CI validado no `macos-26` (08/12/2026, verde). O workflow de Release ainda não rodou nenhuma vez: o GitHub cancelou o job duas vezes por falta de runner macOS arm64 ("capacity constraints"). Na próxima tag, se acontecer de novo: `gh run rerun <id>` mais tarde, ou publicar à mão com `./scripts/release.sh` + `gh release create` (o workflow só atualiza o zip se a release já existir).
- Falta: imagem de social preview (só pela web, Settings → Social preview), conta Apple Developer para notarizar, backup/exportação criptografada, leitura de QR na tela, importar de outros apps, Homebrew.
