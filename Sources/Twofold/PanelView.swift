import SwiftUI
import TwofoldCore

/// One sheet of Liquid Glass: a header (search, or back + title), the current screen, and a footer
/// that holds the main actions and briefly turns into a status message.
struct PanelView: View {
    @Environment(Store.self) private var store

    private var large: Bool { store.presentation == .spotlight }
    private var radius: CGFloat { large ? 26 : 22 }

    var body: some View {
        VStack(spacing: 0) {
            if store.isLocked {
                LockedView()
                    .transition(.blurReplace)
            } else {
                Header()
                Hairline()
                Screen()
                    .frame(maxWidth: .infinity)
                if showsFooter {
                    Hairline()
                    Footer()
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
        }
        .frame(width: Self.width(for: store.presentation))
        .clipShape(.rect(cornerRadius: radius, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: radius, style: .continuous))
        .environment(\.panelScale, large ? 1.22 : 1)
        .tint(Theme.accent)
        // Open/close: grow in from slightly small and blurred, like Spotlight.
        .scaleEffect(store.isPresented ? 1 : 0.95, anchor: store.presentation == .menuBar ? .top : .center)
        .offset(y: store.isPresented ? 0 : (store.presentation == .menuBar ? -8 : 8))
        .blur(radius: store.isPresented ? 0 : 10)
        .opacity(store.isPresented ? 1 : 0)
        .padding(.top, 8)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(.spring(duration: 0.42, bounce: 0.16), value: store.route)
        .animation(.spring(duration: 0.5, bounce: 0.2), value: store.isLocked)
        .animation(.smooth(duration: 0.28), value: store.query)
        .animation(.spring(duration: 0.4, bounce: 0.2), value: store.banner)
    }

    static func width(for presentation: Presentation) -> CGFloat {
        presentation == .spotlight ? 600 : 380
    }

    /// The list always has its footer; other screens only borrow it to show a message.
    private var showsFooter: Bool {
        store.route == .list || store.banner != nil
    }
}

extension Store {
    /// No accounts yet: the list screen becomes a welcome, so search has nothing to do.
    var isWelcome: Bool { route == .list && accounts.isEmpty }
}

private struct Screen: View {
    @Environment(Store.self) private var store

    var body: some View {
        Group {
            switch store.route {
            case .list:
                if store.accounts.isEmpty {
                    EmptyStateView()
                } else if store.visibleAccounts.isEmpty {
                    NoResultsView(query: store.query)
                } else {
                    AccountList()
                }
            case .add:
                AddOptionsView()
            case .addKey:
                AccountForm(editing: nil)
            case .edit(let id):
                AccountForm(editing: store.account(id))
            case .settings:
                SettingsView()
            }
        }
        .transition(.blurReplace.combined(with: .scale(0.985, anchor: .top)))
    }
}

// MARK: - Header

private struct Header: View {
    @Environment(Store.self) private var store
    @Environment(\.panelScale) private var scale
    @FocusState private var searchFocused: Bool

    var body: some View {
        @Bindable var store = store
        HStack(spacing: 10 * scale) {
            if store.isWelcome {
                Image(systemName: "key.fill")
                    .font(.system(size: 13 * scale, weight: .semibold))
                    .foregroundStyle(.tint)
                Text("Twofold")
                    .font(.system(size: 15 * scale, weight: .semibold))
                Spacer()
            } else if store.route == .list {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15 * scale, weight: .medium))
                    .foregroundStyle(.secondary)
                TextField("Search accounts", text: $store.query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 16 * scale))
                    .focused($searchFocused)
                    .onSubmit { store.copySelection() }
                    .onKeyPress(.downArrow) { store.moveSelection(1); return .handled }
                    .onKeyPress(.upArrow) { store.moveSelection(-1); return .handled }
                if !store.query.isEmpty {
                    Button { store.query = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14 * scale))
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                    .transition(.scale.combined(with: .opacity))
                }
            } else {
                Button { store.back() } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12 * scale, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 26 * scale, height: 26 * scale)
                        .background(.primary.opacity(0.07), in: .circle)
                        .contentShape(.circle)
                }
                .buttonStyle(.plain)
                .help("Back (Esc)")
                Text(title)
                    .font(.system(size: 15 * scale, weight: .semibold))
                    .contentTransition(.opacity)
                Spacer()
            }
        }
        .padding(.horizontal, 16 * scale)
        .frame(height: 48 * scale)
        .onAppear { searchFocused = true }
        .onChange(of: store.openCount) { searchFocused = true }
        .onChange(of: store.route) { searchFocused = store.route == .list }
    }

    private var title: String {
        switch store.route {
        case .add: "Add Account"
        case .addKey: "Enter Setup Key"
        case .edit: "Edit Account"
        default: "Settings"
        }
    }
}

// MARK: - Footer

private struct Footer: View {
    @Environment(Store.self) private var store
    @Environment(\.panelScale) private var scale

    var body: some View {
        HStack(spacing: 6) {
            if let banner = store.banner {
                BannerView(banner: banner)
                    .transition(.blurReplace)
            } else {
                if !store.isWelcome {
                    FooterButton(symbol: "plus", title: "Add Account", help: "Add an account (⌘N)") { store.navigate(.add) }
                }
                Spacer()
                if !store.visibleAccounts.isEmpty {
                    KeyHint(key: "↩", label: "Copy")
                        .padding(.trailing, 4)
                }
                FooterButton(symbol: "gearshape", title: nil, help: "Settings (⌘,)") { store.navigate(.settings) }
            }
        }
        .padding(.horizontal, 8 * scale)
        .frame(height: 40 * scale)
    }
}

private struct FooterButton: View {
    @Environment(\.panelScale) private var scale
    let symbol: String
    let title: String?
    let help: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 12 * scale, weight: .semibold))
                if let title {
                    Text(title).font(.system(size: 12 * scale, weight: .medium))
                }
            }
            .foregroundStyle(hovering ? .primary : .secondary)
            .padding(.horizontal, 8)
            .frame(height: 26 * scale)
            .frame(minWidth: 26 * scale)
            .background(.primary.opacity(hovering ? 0.07 : 0), in: .rect(cornerRadius: 7, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(help)
    }
}

/// "↩ Copy": a key cap and what it does.
struct KeyHint: View {
    @Environment(\.panelScale) private var scale
    let key: String
    let label: String

    var body: some View {
        HStack(spacing: 5) {
            Text(label)
                .font(.system(size: 11 * scale, weight: .medium))
                .foregroundStyle(.tertiary)
            KeyCaps(keys: [key])
        }
    }
}

struct KeyCaps: View {
    @Environment(\.panelScale) private var scale
    let keys: [String]

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
                Text(key)
                    .font(.system(size: 11 * scale, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
                    .frame(minWidth: 19 * scale, minHeight: 19 * scale)
                    .background(.primary.opacity(0.07), in: .rect(cornerRadius: 5, style: .continuous))
            }
        }
    }
}

// MARK: - Banner

private struct BannerView: View {
    @Environment(Store.self) private var store
    @Environment(\.panelScale) private var scale
    let banner: Banner

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: symbol)
                .font(.system(size: 13 * scale, weight: .semibold))
                .foregroundStyle(tint)
                .symbolEffect(.bounce, value: banner.id)
            Text(banner.text)
                .font(.system(size: 12 * scale, weight: .medium))
                .lineLimit(2)
            Spacer(minLength: 4)
            if let action = banner.actionTitle {
                Button(action) { store.runBannerAction() }
                    .buttonStyle(.plain)
                    .font(.system(size: 12 * scale, weight: .semibold))
                    .foregroundStyle(.tint)
            }
        }
        .padding(.horizontal, 8)
    }

    private var symbol: String {
        switch banner.style {
        case .success: "checkmark.circle.fill"
        case .info: "info.circle.fill"
        case .error: "exclamationmark.triangle.fill"
        }
    }

    private var tint: Color {
        switch banner.style {
        case .success: .green
        case .info: .secondary
        case .error: .orange
        }
    }
}

// MARK: - Shared pieces

struct Hairline: View {
    var body: some View {
        Rectangle()
            .fill(.primary.opacity(0.08))
            .frame(height: 1)
    }
}

private struct PanelScaleKey: EnvironmentKey {
    static let defaultValue: CGFloat = 1
}

extension EnvironmentValues {
    /// 1 under the menu bar; larger in the centered Spotlight-style panel.
    var panelScale: CGFloat {
        get { self[PanelScaleKey.self] }
        set { self[PanelScaleKey.self] = newValue }
    }
}
