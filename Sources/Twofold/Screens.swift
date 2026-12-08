import AppKit
import SwiftUI
import TwofoldCore

// MARK: - Empty, no results, locked

struct EmptyStateView: View {
    @Environment(\.panelScale) private var scale

    var body: some View {
        VStack(spacing: 18 * scale) {
            VStack(spacing: 10 * scale) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 26 * scale, weight: .medium))
                    .foregroundStyle(.tint)
                    .frame(width: 54 * scale, height: 54 * scale)
                    .background(Theme.accent.opacity(0.14), in: .rect(cornerRadius: 15 * scale, style: .continuous))
                    .symbolEffect(.breathe.pulse, options: .repeating)
                VStack(spacing: 4) {
                    Text("Add your first account")
                        .font(.system(size: 16 * scale, weight: .semibold))
                    Text("Your codes stay in your Mac’s Keychain and never leave this Mac.")
                        .font(.system(size: 12 * scale))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, 8 * scale)

            AddOptions()
        }
        .padding(14 * scale)
    }
}

struct NoResultsView: View {
    @Environment(\.panelScale) private var scale
    let query: String

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 20 * scale, weight: .light))
                .foregroundStyle(.tertiary)
            Text("No accounts match “\(query)”")
                .font(.system(size: 13 * scale, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30 * scale)
    }
}

struct LockedView: View {
    @Environment(Store.self) private var store
    @Environment(\.panelScale) private var scale

    var body: some View {
        VStack(spacing: 14 * scale) {
            Image(systemName: "touchid")
                .font(.system(size: 30 * scale, weight: .light))
                .foregroundStyle(.pink)
                .frame(width: 58 * scale, height: 58 * scale)
                .background(Color.pink.opacity(0.12), in: .rect(cornerRadius: 16 * scale, style: .continuous))
                .symbolEffect(.pulse, isActive: store.isAuthenticating)
            VStack(spacing: 3) {
                Text("Twofold is locked")
                    .font(.system(size: 15 * scale, weight: .semibold))
                Text("Unlock to see your codes.")
                    .font(.system(size: 12 * scale))
                    .foregroundStyle(.secondary)
            }
            Button("Unlock") { store.unlock() }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .disabled(store.isAuthenticating)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28 * scale)
    }
}

// MARK: - Adding

struct AddOptionsView: View {
    @Environment(\.panelScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: 10 * scale) {
            AddOptions()
            Text("From Google Authenticator: tap **Transfer accounts → Export** on your phone, take a photo of each QR code, then choose those photos here.")
                .font(.system(size: 11 * scale))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 6)
        }
        .padding(12 * scale)
    }
}

/// The three ways in, as one group of rows.
private struct AddOptions: View {
    @Environment(Store.self) private var store

    var body: some View {
        GroupBox {
            OptionRow(symbol: "qrcode.viewfinder", title: "Choose QR Image…",
                      detail: "A photo or screenshot of a QR code") { store.chooseImages() }
            RowDivider()
            OptionRow(symbol: "doc.on.clipboard", title: "Paste from Clipboard",
                      detail: "A copied QR image or otpauth:// link", keys: ["⌘", "V"]) { store.importFromPasteboard() }
            RowDivider()
            OptionRow(symbol: "keyboard", title: "Enter Setup Key",
                      detail: "The key shown when you turn on 2FA") { store.navigate(.addKey) }
        }
    }
}

private struct OptionRow: View {
    @Environment(\.panelScale) private var scale
    let symbol: String
    let title: String
    let detail: String
    var keys: [String] = []
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11 * scale) {
                Image(systemName: symbol)
                    .font(.system(size: 14 * scale, weight: .medium))
                    .foregroundStyle(.tint)
                    .frame(width: 30 * scale, height: 30 * scale)
                    .background(Theme.accent.opacity(0.13), in: .rect(cornerRadius: 8 * scale, style: .continuous))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.system(size: 13 * scale, weight: .medium))
                    Text(detail).font(.system(size: 11 * scale)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 6)
                if keys.isEmpty {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11 * scale, weight: .semibold))
                        .foregroundStyle(.tertiary)
                } else {
                    KeyCaps(keys: keys)
                }
            }
            .padding(.horizontal, 10 * scale)
            .frame(height: 50 * scale)
            .background(.primary.opacity(hovering ? 0.05 : 0))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

struct AccountForm: View {
    @Environment(Store.self) private var store
    @Environment(\.panelScale) private var scale
    let editing: Account?

    @FocusState private var focus: Field?

    private enum Field { case issuer, name, key }

    var body: some View {
        @Bindable var draft = store.draft
        VStack(alignment: .leading, spacing: 12 * scale) {
            GroupBox {
                FieldRow(label: "Service", prompt: "GitHub", text: $draft.issuer)
                    .focused($focus, equals: .issuer)
                RowDivider()
                FieldRow(label: "Account", prompt: "you@example.com", text: $draft.name)
                    .focused($focus, equals: .name)
                if editing == nil {
                    RowDivider()
                    FieldRow(label: "Setup key", prompt: "JBSW Y3DP EHPK 3PXP", text: $draft.key, monospaced: true)
                        .focused($focus, equals: .key)
                }
            }

            HStack(alignment: .top) {
                if editing == nil {
                    Text("Paste the key shown when you turn on two-factor, or a whole otpauth:// link.")
                        .font(.system(size: 11 * scale))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 12)
                Button(editing == nil ? "Add Account" : "Save", action: submit)
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!isValid)
            }
            .padding(.horizontal, 4)
        }
        .padding(12 * scale)
        .onAppear {
            store.draft.reset(editing)
            focus = editing == nil ? .key : .issuer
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

private struct FieldRow: View {
    @Environment(\.panelScale) private var scale
    let label: String
    let prompt: String
    @Binding var text: String
    var monospaced = false

    var body: some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.system(size: 12 * scale, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 74 * scale, alignment: .leading)
            TextField(prompt, text: $text)
                .textFieldStyle(.plain)
                .font(monospaced ? .system(size: 13 * scale, design: .monospaced) : .system(size: 13 * scale))
        }
        .padding(.horizontal, 12 * scale)
        .frame(height: 40 * scale)
    }
}

// MARK: - Settings

struct SettingsView: View {
    @Environment(Store.self) private var store
    @Environment(\.panelScale) private var scale

    var body: some View {
        @Bindable var store = store
        VStack(alignment: .leading, spacing: 6 * scale) {
            SectionTitle("General")
            GroupBox {
                SettingRow(symbol: "command", title: "Open Twofold") { ShortcutButton() }
                RowDivider()
                SettingRow(symbol: "power", title: "Open at Login") {
                    Toggle("", isOn: $store.launchAtLogin).labelsHidden()
                }
                RowDivider()
                SettingRow(symbol: "magnifyingglass", title: "Show in Spotlight") {
                    Toggle("", isOn: $store.spotlightEnabled).labelsHidden()
                }
            }

            SectionTitle("Security").padding(.top, 6 * scale)
            GroupBox {
                SettingRow(symbol: "touchid", title: "Require Touch ID") {
                    Toggle("", isOn: $store.requireAuth).labelsHidden()
                }
            }

            HStack(spacing: 6) {
                Image(systemName: "lock.fill")
                Text("\(store.accounts.count) \(store.accounts.count == 1 ? "account" : "accounts") in your Keychain · Twofold \(Self.version)")
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Quit Twofold (⌘Q)")
            }
            .font(.system(size: 11 * scale))
            .foregroundStyle(.tertiary)
            .padding(.horizontal, 6)
            .padding(.top, 8 * scale)
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .padding(12 * scale)
    }

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    }
}

private struct SectionTitle: View {
    @Environment(\.panelScale) private var scale
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.system(size: 11 * scale, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.leading, 6)
    }
}

private struct SettingRow<Accessory: View>: View {
    @Environment(\.panelScale) private var scale
    let symbol: String
    let title: String
    @ViewBuilder let accessory: Accessory

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 13 * scale, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 20 * scale)
            Text(title)
                .font(.system(size: 13 * scale))
            Spacer()
            accessory
        }
        .padding(.horizontal, 12 * scale)
        .frame(height: 40 * scale)
        .contentShape(.rect)
    }
}

/// Click, then press the new shortcut. Escape cancels; Delete turns the shortcut off.
private struct ShortcutButton: View {
    @Environment(Store.self) private var store
    @Environment(\.panelScale) private var scale

    var body: some View {
        Button {
            store.isRecordingShortcut.toggle()
        } label: {
            Group {
                if store.isRecordingShortcut {
                    Pill(text: "Press keys…", tinted: true)
                } else if let shortcut = store.shortcut {
                    KeyCaps(keys: shortcut.symbols)
                } else {
                    Pill(text: "Off", tinted: false)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help("Click, then press a shortcut with ⌘, ⌥ or ⌃. Delete turns it off.")
    }

    private struct Pill: View {
        @Environment(\.panelScale) private var scale
        let text: String
        let tinted: Bool

        var body: some View {
            Text(text)
                .font(.system(size: 11 * scale, weight: .medium))
                .foregroundStyle(tinted ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                .padding(.horizontal, 7)
                .frame(minHeight: 19 * scale)
                .background(tinted ? AnyShapeStyle(Theme.accent.opacity(0.14)) : AnyShapeStyle(.primary.opacity(0.07)),
                            in: .rect(cornerRadius: 5, style: .continuous))
        }
    }
}

// MARK: - Grouped rows

/// Rows on one soft rounded background, like System Settings.
private struct GroupBox<Content: View>: View {
    @Environment(\.panelScale) private var scale
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .background(.primary.opacity(0.045), in: .rect(cornerRadius: 12 * scale, style: .continuous))
            .clipShape(.rect(cornerRadius: 12 * scale, style: .continuous))
    }
}

private struct RowDivider: View {
    var body: some View {
        Rectangle()
            .fill(.primary.opacity(0.07))
            .frame(height: 1)
            .padding(.leading, 12)
    }
}
