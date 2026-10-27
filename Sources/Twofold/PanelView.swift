import SwiftUI
import TwofoldCore

/// Three floating pieces of Liquid Glass — top bar, card, banner — in one container,
/// so they melt into each other as they appear, move and morph.
struct PanelView: View {
    @Environment(Store.self) private var store
    @Namespace private var glass

    var body: some View {
        GlassEffectContainer(spacing: 16) {
            VStack(spacing: 10) {
                if !store.isLocked {
                    TopBar(glass: glass)
                }

                if showsCard {
                    Card()
                        .clipShape(.rect(cornerRadius: 26, style: .continuous))
                        .glassEffect(.regular, in: .rect(cornerRadius: 26, style: .continuous))
                        .glassEffectID("card", in: glass)
                }

                if let banner = store.banner {
                    BannerView(banner: banner)
                        .glassEffect(.regular, in: .capsule)
                        .glassEffectID("banner", in: glass)
                }
            }
            .frame(width: Self.width(for: store.presentation))
        }
        // Open/close: grow in from slightly small and blurred, like Spotlight.
        .scaleEffect(store.isPresented ? 1 : 0.94, anchor: store.presentation == .menuBar ? .top : .center)
        .offset(y: store.isPresented ? 0 : (store.presentation == .menuBar ? -10 : 8))
        .blur(radius: store.isPresented ? 0 : 10)
        .opacity(store.isPresented ? 1 : 0)
        .padding(.top, 8)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(.spring(duration: 0.42, bounce: 0.18), value: store.route)
        .animation(.spring(duration: 0.42, bounce: 0.22), value: store.showingAddActions)
        .animation(.spring(duration: 0.5, bounce: 0.2), value: store.isLocked)
        .animation(.smooth(duration: 0.3), value: store.query)
        .animation(.spring(duration: 0.42, bounce: 0.18), value: store.browsing)
    }

    static func width(for presentation: Presentation) -> CGFloat {
        presentation == .spotlight ? 580 : 360
    }

    /// On open it's just the search field; results grow out of it as you type.
    private var showsCard: Bool {
        store.isLocked || store.route != .list || store.accounts.isEmpty || !store.query.isEmpty || store.browsing
    }
}

private struct Card: View {
    @Environment(Store.self) private var store

    var body: some View {
        Group {
            if store.isLocked {
                LockedView()
            } else {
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
                    AccountForm(editing: nil)
                case .edit(let id):
                    AccountForm(editing: store.account(id))
                case .settings:
                    SettingsView()
                }
            }
        }
        .transition(.blurReplace.combined(with: .scale(0.98, anchor: .top)))
    }
}

// MARK: - Top bar

private struct TopBar: View {
    @Environment(Store.self) private var store
    let glass: Namespace.ID
    @FocusState private var searchFocused: Bool

    private var large: Bool { store.presentation == .spotlight }
    private var bar: CGFloat { large ? 54 : 40 }

    var body: some View {
        @Bindable var store = store
        HStack(spacing: 8) {
            switch store.route {
            case .list where store.showingAddActions:
                ActionPill(symbol: "photo.on.rectangle.angled", title: "Photo") { store.chooseImages() }
                    .glassEffectID("primary", in: glass)
                ActionPill(symbol: "doc.on.clipboard", title: "Paste") { store.importFromPasteboard() }
                    .glassEffectID("paste", in: glass)
                ActionPill(symbol: "key", title: "Key") { store.navigate(.add) }
                    .glassEffectID("key", in: glass)
                CircleButton(symbol: "xmark") { store.showingAddActions = false }
                    .glassEffectID("plus", in: glass)

            case .list:
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: large ? 19 : 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                    TextField("Search your codes", text: $store.query)
                        .textFieldStyle(.plain)
                        .font(.system(size: large ? 22 : 14))
                        .focused($searchFocused)
                        .onSubmit { store.copySelection() }
                        .onKeyPress(.downArrow) { store.moveSelection(1); return .handled }
                        .onKeyPress(.upArrow) { store.moveSelection(-1); return .handled }
                    if !store.query.isEmpty {
                        Button { store.query = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary)
                        }
                        .buttonStyle(.plain)
                        .transition(.scale.combined(with: .opacity))
                    }
                }
                .padding(.horizontal, large ? 20 : 14)
                .frame(height: bar)
                .glassEffect(.regular.interactive(), in: .capsule)
                .glassEffectID("primary", in: glass)

                CircleButton(symbol: "plus") { store.showingAddActions = true }
                    .glassEffectID("plus", in: glass)
                CircleButton(symbol: "gearshape") { store.navigate(.settings) }
                    .glassEffectID("gear", in: glass)

            case .add, .edit, .settings:
                CircleButton(symbol: "chevron.left") { store.navigate(.list) }
                    .glassEffectID("plus", in: glass)
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .frame(height: bar)
                    .glassEffect(.regular, in: .capsule)
                    .glassEffectID("primary", in: glass)
            }
        }
        .frame(height: bar)
        .environment(\.controlSide, bar)
        .onAppear { searchFocused = true }
        .onChange(of: store.openCount) { searchFocused = true }
        .onChange(of: store.route) { searchFocused = store.route == .list }
    }

    private var title: String {
        switch store.route {
        case .add: "New Account"
        case .edit: "Edit Account"
        default: "Settings"
        }
    }
}

private struct ControlSideKey: EnvironmentKey {
    static let defaultValue: CGFloat = 40
}

extension EnvironmentValues {
    /// Height of the top bar, so its buttons scale with it.
    var controlSide: CGFloat {
        get { self[ControlSideKey.self] }
        set { self[ControlSideKey.self] = newValue }
    }
}

private struct CircleButton: View {
    @Environment(\.controlSide) private var side
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: (side * 0.36).rounded(), weight: .semibold))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: side, height: side)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
    }
}

private struct ActionPill: View {
    @Environment(\.controlSide) private var side
    let symbol: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.system(size: 13, weight: .semibold))
                .frame(maxWidth: .infinity)
                .frame(height: side)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .capsule)
    }
}

// MARK: - Banner

private struct BannerView: View {
    @Environment(Store.self) private var store
    let banner: Banner

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
                .symbolEffect(.bounce, value: banner.id)
            Text(banner.text)
                .font(.system(size: 13, weight: .medium))
                .fixedSize(horizontal: false, vertical: true)
            if let action = banner.actionTitle {
                Spacer(minLength: 4)
                Button(action) { store.runBannerAction() }
                    .buttonStyle(.plain)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.tint)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(minHeight: 40)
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
