import AppKit
import SwiftUI
import TwofoldCore

struct EmptyStateView: View {
    @Environment(Store.self) private var store

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "qrcode.viewfinder")
                .font(.system(size: 42, weight: .light))
                .foregroundStyle(.tint)
                .symbolEffect(.breathe.pulse, options: .repeating)
                .padding(.top, 6)

            VStack(spacing: 6) {
                Text("No codes yet")
                    .font(.system(size: 17, weight: .semibold))
                Text("In Google Authenticator, tap **Transfer accounts → Export**, take a photo of the QR code, then bring it here.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 8) {
                Button { store.chooseImages() } label: {
                    Label("Choose Photo", systemImage: "photo.on.rectangle.angled")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)

                Button { store.importFromPasteboard() } label: {
                    Label("Paste", systemImage: "doc.on.clipboard")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glass)
            }
            .controlSize(.large)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 22)
    }
}

struct NoResultsView: View {
    let query: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 22, weight: .light))
                .foregroundStyle(.tertiary)
            Text("Nothing matches “\(query)”")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }
}

struct LockedView: View {
    @Environment(Store.self) private var store

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "touchid")
                .font(.system(size: 46, weight: .light))
                .foregroundStyle(.pink.gradient)
                .symbolEffect(.pulse, isActive: store.isAuthenticating)
            Text("Twofold is locked")
                .font(.system(size: 15, weight: .semibold))
            Button("Unlock") { store.unlock() }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .disabled(store.isAuthenticating)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }
}

struct AccountForm: View {
    @Environment(Store.self) private var store
    let editing: Account?

    @FocusState private var focus: Field?

    private enum Field { case issuer, name, key }

    var body: some View {
        @Bindable var draft = store.draft
        VStack(alignment: .leading, spacing: 14) {
            FieldBox(label: "Service", prompt: "GitHub", text: $draft.issuer)
                .focused($focus, equals: .issuer)
            FieldBox(label: "Account", prompt: "you@example.com", text: $draft.name)
                .focused($focus, equals: .name)
            if editing == nil {
                VStack(alignment: .leading, spacing: 6) {
                    FieldBox(label: "Setup key", prompt: "JBSW Y3DP EHPK 3PXP", text: $draft.key, monospaced: true)
                        .focused($focus, equals: .key)
                    Text("The key shown when you turn on two-factor, or an otpauth:// link.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }

            HStack {
                Spacer()
                Button(editing == nil ? "Add Account" : "Save", action: submit)
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!isValid)
            }
        }
        .padding(18)
        .onAppear {
            store.draft.reset(editing)
            focus = .issuer
        }
    }

    private var isValid: Bool {
        editing != nil || Store.isValidKey(store.draft.key)
    }

    private func submit() {
        guard isValid else { return }
        let draft = store.draft
        if let editing {
            store.update(editing.id, issuer: draft.issuer, name: draft.name)
        } else {
            _ = store.addManual(issuer: draft.issuer, name: draft.name, key: draft.key)
        }
    }
}

private struct FieldBox: View {
    let label: String
    let prompt: String
    @Binding var text: String
    var monospaced = false

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.leading, 4)
            TextField(prompt, text: $text)
                .textFieldStyle(.plain)
                .font(monospaced ? .system(size: 13, design: .monospaced) : .system(size: 13))
                .padding(.horizontal, 12)
                .frame(height: 34)
                .background(.primary.opacity(0.06), in: .rect(cornerRadius: 11, style: .continuous))
        }
    }
}

struct SettingsView: View {
    @Environment(Store.self) private var store

    var body: some View {
        @Bindable var store = store
        VStack(spacing: 2) {
            SettingRow(symbol: "touchid", tint: .pink, title: "Require Touch ID") {
                Toggle("", isOn: $store.requireAuth).labelsHidden()
            }
            SettingRow(symbol: "power", tint: .green, title: "Open at Login") {
                Toggle("", isOn: $store.launchAtLogin).labelsHidden()
            }
            SettingRow(symbol: "magnifyingglass", tint: .indigo, title: "Show in Spotlight") {
                Toggle("", isOn: $store.spotlightEnabled).labelsHidden()
            }
            SettingRow(symbol: "keyboard", tint: .blue, title: "Open Twofold") {
                ShortcutButton()
            }

            Divider().padding(.vertical, 6).padding(.horizontal, 10)

            Button { NSApp.terminate(nil) } label: {
                SettingRow(symbol: "power.circle", tint: .gray, title: "Quit Twofold") {
                    KeyCaps(keys: ["⌘", "Q"])
                }
            }
            .buttonStyle(.plain)

            Label("\(store.accounts.count) accounts in your Mac’s Keychain. Nothing leaves this Mac.", systemImage: "lock.fill")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .padding(.top, 10)
                .padding(.bottom, 4)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .padding(10)
    }
}

private struct SettingRow<Accessory: View>: View {
    let symbol: String
    let tint: Color
    let title: String
    @ViewBuilder let accessory: Accessory

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(tint.gradient, in: .rect(cornerRadius: 8, style: .continuous))
            Text(title)
                .font(.system(size: 13, weight: .medium))
            Spacer()
            accessory
        }
        .padding(.horizontal, 10)
        .frame(height: 44)
        .contentShape(.rect)
    }
}

/// Click, then press the new shortcut. Escape cancels; Delete turns the shortcut off.
private struct ShortcutButton: View {
    @Environment(Store.self) private var store

    var body: some View {
        Button {
            store.isRecordingShortcut.toggle()
        } label: {
            Group {
                if store.isRecordingShortcut {
                    Text("Press keys…")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.tint)
                        .padding(.horizontal, 6)
                        .frame(minHeight: 20)
                        .background(.tint.opacity(0.12), in: .rect(cornerRadius: 5, style: .continuous))
                } else if let shortcut = store.shortcut {
                    KeyCaps(keys: shortcut.symbols)
                } else {
                    Text("Off")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .frame(minHeight: 20)
                        .background(.primary.opacity(0.07), in: .rect(cornerRadius: 5, style: .continuous))
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help("Click, then press a shortcut with ⌘, ⌥ or ⌃. Delete turns it off.")
    }
}

private struct KeyCaps: View {
    let keys: [String]

    var body: some View {
        HStack(spacing: 3) {
            ForEach(keys, id: \.self) { key in
                Text(key)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 20, minHeight: 20)
                    .background(.primary.opacity(0.07), in: .rect(cornerRadius: 5, style: .continuous))
            }
        }
    }
}
