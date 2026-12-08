import AppKit
import CoreSpotlight
import LocalAuthentication
import Observation
import ServiceManagement
import SwiftUI
import TwofoldCore
import UniformTypeIdentifiers

/// Under the menu bar icon, or centered on screen like Spotlight (from the global shortcut).
enum Presentation {
    case menuBar
    case spotlight
}

enum Route: Hashable {
    case list
    case add
    case edit(UUID)
    case settings
}

struct Banner: Identifiable, Equatable {
    enum Style { case success, info, error }
    let id = UUID()
    var text: String
    var style: Style
    var actionTitle: String?
}

/// What's typed in the add/edit form. Lives here because `@State` needs Xcode's macro plugin.
@MainActor
@Observable
final class Draft {
    var issuer = ""
    var name = ""
    var key = ""

    func reset(_ account: Account?) {
        issuer = account?.issuer ?? ""
        name = account?.name ?? ""
        key = ""
    }
}

@MainActor
@Observable
final class Store {
    private(set) var accounts: [Account] = []
    var route: Route = .list
    var showingAddActions = false
    var query = "" {
        didSet {
            if query.lowercased().hasPrefix("otpauth") {
                let text = query
                query = ""
                importText(text)
            }
            if query.isEmpty { browsing = false }
            selection = visibleAccounts.first?.id
        }
    }
    /// The panel opens as just a search field; ↓ on an empty search browses everything.
    var browsing = false
    var selection: UUID?
    let draft = Draft()
    var copiedID: UUID?
    private(set) var banner: Banner?
    private(set) var isLocked = false
    private(set) var isAuthenticating = false
    var presentation = Presentation.menuBar
    /// Drives the open/close animation; the window stays on screen until it finishes.
    var isPresented = false
    /// Bumped every time the panel opens, so views can refocus.
    private(set) var openCount = 0

    var requireAuth: Bool {
        didSet { UserDefaults.standard.set(requireAuth, forKey: "requireAuth") }
    }

    var spotlightEnabled: Bool {
        didSet {
            UserDefaults.standard.set(spotlightEnabled, forKey: "spotlightEnabled")
            updateSpotlight()
        }
    }

    var launchAtLogin: Bool {
        didSet {
            guard launchAtLogin != oldValue else { return }
            do {
                if launchAtLogin { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                launchAtLogin = oldValue
                show(error.localizedDescription, .error)
            }
        }
    }

    /// The global shortcut; nil turns it off.
    var shortcut: Shortcut? {
        didSet {
            if let shortcut, let data = try? JSONEncoder().encode(shortcut) {
                UserDefaults.standard.set(data, forKey: "shortcut")
                UserDefaults.standard.removeObject(forKey: "shortcutDisabled")
            } else {
                UserDefaults.standard.removeObject(forKey: "shortcut")
                UserDefaults.standard.set(true, forKey: "shortcutDisabled")
            }
            applyShortcut(shortcut)
        }
    }

    /// While true the next key press becomes the shortcut, and the current one is paused so it can be pressed again.
    var isRecordingShortcut = false {
        didSet { applyShortcut(isRecordingShortcut ? nil : shortcut) }
    }

    @ObservationIgnored var applyShortcut: (Shortcut?) -> Void = { _ in }
    @ObservationIgnored var hidePanel: () -> Void = {}
    @ObservationIgnored var showToast: (Account, String) -> Void = { _, _ in }
    @ObservationIgnored private let indexesSpotlight: Bool
    @ObservationIgnored var showPanel: () -> Void = {}
    @ObservationIgnored private let vault: Vault
    @ObservationIgnored private var bannerAction: (() -> Void)?
    @ObservationIgnored private var hiddenAt: Date?

    init(vault: Vault, indexesSpotlight: Bool = true) {
        self.vault = vault
        self.indexesSpotlight = indexesSpotlight
        requireAuth = UserDefaults.standard.bool(forKey: "requireAuth")
        spotlightEnabled = UserDefaults.standard.object(forKey: "spotlightEnabled") as? Bool ?? true
        launchAtLogin = SMAppService.mainApp.status == .enabled
        if UserDefaults.standard.bool(forKey: "shortcutDisabled") {
            shortcut = nil
        } else {
            shortcut = UserDefaults.standard.data(forKey: "shortcut").flatMap { try? JSONDecoder().decode(Shortcut.self, from: $0) } ?? .standard
        }
        do {
            accounts = try vault.load()
        } catch {
            show(error.localizedDescription, .error)
        }
        isLocked = requireAuth && !accounts.isEmpty
        updateSpotlight()
    }

    var filtered: [Account] {
        let sorted = accounts.sorted {
            $0.displayIssuer.localizedStandardCompare($1.displayIssuer) == .orderedAscending
        }
        let term = query.trimmingCharacters(in: .whitespaces)
        guard !term.isEmpty else { return sorted }
        return sorted.filter { $0.issuer.localizedStandardContains(term) || $0.name.localizedStandardContains(term) }
    }

    var visibleAccounts: [Account] {
        query.isEmpty && !browsing ? [] : filtered
    }

    func account(_ id: UUID) -> Account? { accounts.first { $0.id == id } }

    // MARK: Panel lifecycle

    func panelWillShow() {
        if requireAuth, !accounts.isEmpty, let hiddenAt, Date.now.timeIntervalSince(hiddenAt) > 120 {
            isLocked = true
        }
        route = .list
        showingAddActions = false
        query = ""
        browsing = false
        selection = nil
        openCount += 1
        if isLocked { unlock() }
    }

    func panelDidHide() {
        hiddenAt = .now
        if isRecordingShortcut { isRecordingShortcut = false }
    }

    /// Settings: the key press recorded for the global shortcut. Escape cancels, Delete turns it off.
    func record(_ event: NSEvent) -> Bool {
        guard isRecordingShortcut else { return false }
        let plain = event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty
        switch Int(event.keyCode) {
        case 53 where plain:  // Escape
            isRecordingShortcut = false
        case 51 where plain, 117 where plain:  // Delete, Forward Delete
            isRecordingShortcut = false
            shortcut = nil
        default:
            guard let recorded = Shortcut(event: event) else {
                NSSound.beep()
                return true
            }
            isRecordingShortcut = false
            shortcut = recorded
        }
        return true
    }

    /// Escape steps back one level; returns false when there is nothing left to close but the panel.
    func handleEscape() -> Bool {
        withAnimation(.smooth(duration: 0.3)) {
            if showingAddActions {
                showingAddActions = false
            } else if route != .list {
                route = .list
            } else if !query.isEmpty || browsing {
                query = ""
                browsing = false
            } else {
                return false
            }
            return true
        }
    }

    func handleCommand(_ key: String) -> Bool {
        guard !isLocked else { return key == "q" ? quit() : false }
        switch key {
        case ",": navigate(.settings)
        case "n": navigate(.add)
        case "q": return quit()
        default: return false
        }
        return true
    }

    private func quit() -> Bool {
        NSApp.terminate(nil)
        return true
    }

    func navigate(_ route: Route) {
        withAnimation(.spring(duration: 0.4, bounce: 0.18)) {
            showingAddActions = false
            self.route = route
        }
    }

    // MARK: Codes

    func moveSelection(_ delta: Int) {
        if query.isEmpty && !browsing {
            guard delta > 0 else { return }
            withAnimation(.spring(duration: 0.42, bounce: 0.18)) { browsing = true }
        }
        let list = visibleAccounts
        guard !list.isEmpty else { return }
        let current = list.firstIndex { $0.id == selection } ?? (delta > 0 ? -1 : list.count)
        selection = list[min(max(current + delta, 0), list.count - 1)].id
    }

    func copySelection() {
        let list = visibleAccounts
        if let account = list.first(where: { $0.id == selection }) ?? list.first {
            copy(account, close: true)
        }
    }

    func copy(_ account: Account, close: Bool) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(account.code(), forType: .string)
        // Asks clipboard managers not to record it.
        pasteboard.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"))
        let changeCount = pasteboard.changeCount
        noteUsed(account)

        withAnimation(.snappy(duration: 0.25)) { copiedID = account.id }
        Task {
            try? await Task.sleep(for: .seconds(1.4))
            if copiedID == account.id { withAnimation(.smooth) { copiedID = nil } }
        }
        Task {
            // Don't leave codes lying around on the clipboard.
            try? await Task.sleep(for: .seconds(60))
            if pasteboard.changeCount == changeCount { pasteboard.clearContents() }
        }
        if close {
            Task {
                try? await Task.sleep(for: .milliseconds(420))
                hidePanel()
            }
        }
    }

    // MARK: Editing

    func addManual(issuer: String, name: String, key: String) -> Bool {
        let issuer = issuer.trimmingCharacters(in: .whitespaces)
        let name = name.trimmingCharacters(in: .whitespaces)
        let key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            var account: Account
            if key.lowercased().hasPrefix("otpauth://") {
                account = try Account(otpauthURI: key)
                if !issuer.isEmpty { account.issuer = issuer }
                if !name.isEmpty { account.name = name }
            } else if let secret = Base32.decode(key) {
                account = Account(issuer: issuer, name: name, secret: secret)
            } else {
                throw ImportError.invalidSecret
            }
            var result = ImportResult()
            result.accounts = [account]
            apply(result)
            return true
        } catch {
            show(error.localizedDescription, .error)
            return false
        }
    }

    static func isValidKey(_ key: String) -> Bool {
        let key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        if key.lowercased().hasPrefix("otpauth://") { return (try? Account(otpauthURI: key)) != nil }
        return (Base32.decode(key)?.count ?? 0) >= 5
    }

    func update(_ id: UUID, issuer: String, name: String) {
        guard let index = accounts.firstIndex(where: { $0.id == id }) else { return }
        accounts[index].issuer = issuer.trimmingCharacters(in: .whitespaces)
        accounts[index].name = name.trimmingCharacters(in: .whitespaces)
        persist()
        navigate(.list)
    }

    func delete(_ account: Account) {
        guard let index = accounts.firstIndex(where: { $0.id == account.id }) else { return }
        withAnimation(.smooth) { _ = accounts.remove(at: index) }
        persist()
        show("Deleted \(account.displayIssuer)", .info, action: "Undo") { [weak self] in
            guard let self else { return }
            withAnimation(.smooth) { self.accounts.insert(account, at: min(index, self.accounts.count)) }
            self.persist()
        }
    }

    private func persist() {
        do {
            try vault.save(accounts)
        } catch {
            show(error.localizedDescription, .error)
        }
        updateSpotlight()
    }

    // MARK: Spotlight

    /// Indexes service and account names only — never secrets or codes.
    private func updateSpotlight() {
        guard indexesSpotlight else { return }
        let index = CSSearchableIndex.default()
        let items = spotlightEnabled ? accounts.map(searchableItem) : []
        index.deleteSearchableItems(withDomainIdentifiers: ["accounts"]) { _ in
            guard !items.isEmpty else { return }
            index.indexSearchableItems(items) { error in
                if let error { NSLog("Twofold: Spotlight indexing failed: \(error)") }
            }
        }
    }

    /// When each account was last copied. Spotlight ranks recently used items higher.
    @ObservationIgnored private var lastUsed: [String: Double] = UserDefaults.standard.dictionary(forKey: "lastUsed") as? [String: Double] ?? [:]

    private func noteUsed(_ account: Account) {
        lastUsed[account.id.uuidString] = Date.now.timeIntervalSince1970
        UserDefaults.standard.set(lastUsed, forKey: "lastUsed")
        guard indexesSpotlight, spotlightEnabled else { return }
        CSSearchableIndex.default().indexSearchableItems([searchableItem(account)])
    }

    private func searchableItem(_ account: Account) -> CSSearchableItem {
        let attributes = CSSearchableItemAttributeSet(contentType: .item)
        attributes.title = account.displayIssuer
        attributes.displayName = account.displayIssuer
        attributes.contentDescription = [account.subtitle, "Copy verification code"].compactMap(\.self).joined(separator: " · ")
        attributes.keywords = [account.issuer, account.name, "2fa", "code", "otp", "verification", "authenticator", "twofold"].filter { !$0.isEmpty }
        // Ranking signals: maximum importance, plus how recently and how much it's used.
        attributes.rankingHint = 1
        if let used = lastUsed[account.id.uuidString] {
            attributes.lastUsedDate = Date(timeIntervalSince1970: used)
        }
        return CSSearchableItem(uniqueIdentifier: account.id.uuidString, domainIdentifier: "accounts", attributeSet: attributes)
    }

    /// Spotlight result chosen: copy a fresh code, confirm it, and get out of the way.
    func copyFromSpotlight(_ identifier: String, returnTo app: NSRunningApplication?) {
        guard let account = UUID(uuidString: identifier).flatMap(account) else { return }
        let finish = { [weak self] in
            guard let self else { return }
            self.copy(account, close: false)
            self.showToast(account, account.code())
            app?.activate()
        }
        guard requireAuth else { return finish() }
        isAuthenticating = true
        LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "copy your \(account.displayIssuer) code") { success, _ in
            Task { @MainActor in
                self.isAuthenticating = false
                if success { finish() }
            }
        }
    }

    // MARK: Import

    func chooseImages() {
        showingAddActions = false
        hidePanel()
        NSApp.activate()
        let open = NSOpenPanel()
        open.allowedContentTypes = [.image]
        open.allowsMultipleSelection = true
        open.prompt = "Import"
        open.message = "Choose photos of your Google Authenticator export QR codes"
        open.begin { [weak self] response in
            MainActor.assumeIsolated {
                guard let self else { return }
                if response == .OK { self.importImages(open.urls) }
                self.showPanel()
            }
        }
    }

    func importFromPasteboard() {
        showingAddActions = false
        let pasteboard = NSPasteboard.general
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty {
            importImages(urls)
        } else if let image = NSImage(pasteboard: pasteboard), let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            run { try Importer.parse(image: cgImage) }
        } else if let text = pasteboard.string(forType: .string) {
            importText(text)
        } else {
            show("Copy a QR photo or a 2FA link first.", .error)
        }
    }

    func importText(_ text: String) {
        run { try Importer.parse(text: text) }
    }

    func importImages(_ urls: [URL]) {
        var total = ImportResult()
        var firstError: Error?
        for url in urls {
            do { total.merge(try Importer.parse(imageAt: url)) } catch { firstError = firstError ?? error }
        }
        if total.accounts.isEmpty, total.skipped == 0, let firstError {
            show(firstError.localizedDescription, .error)
        } else {
            apply(total)
        }
    }

    private func run(_ parse: () throws -> ImportResult) {
        do { apply(try parse()) } catch { show(error.localizedDescription, .error) }
    }

    private func apply(_ result: ImportResult) {
        var known = Set(accounts.map(\.secret))
        var added: [Account] = []
        for account in result.accounts where known.insert(account.secret).inserted {
            added.append(account)
        }
        let duplicates = result.accounts.count - added.count

        withAnimation(.spring(duration: 0.45, bounce: 0.2)) {
            accounts += added
            route = .list
            showingAddActions = false
            query = ""
        }
        if !added.isEmpty { persist() }

        var parts: [String] = []
        if !added.isEmpty { parts.append(added.count == 1 ? "Added \(added[0].displayIssuer)" : "Added \(added.count) accounts") }
        if duplicates > 0 { parts.append(added.isEmpty ? "Already added" : "\(duplicates) already here") }
        if result.skipped > 0 { parts.append("\(result.skipped) unsupported") }
        if let batch = result.batch { parts.append("QR \(batch.index) of \(batch.size)") }
        show(parts.joined(separator: " · "), added.isEmpty ? .info : .success)
    }

    // MARK: Lock

    func unlock() {
        guard !isAuthenticating else { return }
        isAuthenticating = true
        LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "show your verification codes") { success, _ in
            Task { @MainActor in
                self.isAuthenticating = false
                if success {
                    withAnimation(.spring(duration: 0.5, bounce: 0.2)) { self.isLocked = false }
                    self.openCount += 1
                }
            }
        }
    }

    // MARK: Banner

    func show(_ text: String, _ style: Banner.Style, action: String? = nil, perform: (() -> Void)? = nil) {
        let banner = Banner(text: text, style: style, actionTitle: action)
        bannerAction = perform
        withAnimation(.spring(duration: 0.45, bounce: 0.25)) { self.banner = banner }
        Task {
            try? await Task.sleep(for: .seconds(action == nil ? 3.5 : 6))
            if self.banner?.id == banner.id {
                withAnimation(.smooth(duration: 0.35)) { self.banner = nil }
            }
        }
    }

    func runBannerAction() {
        bannerAction?()
        bannerAction = nil
        withAnimation(.smooth(duration: 0.3)) { banner = nil }
    }
}

enum Demo {
    static let accounts: [Account] = [
        ("GitHub", "you@example.com"), ("Google", "you@gmail.com"), ("Figma", "you@example.com"),
        ("Cloudflare", "you@example.com"), ("Vercel", "you"), ("Supabase", "you@example.com"),
        ("Notion", "you@example.com"), ("Apple", "you@icloud.com"),
    ].map { Account(issuer: $0.0, name: $0.1, secret: Data((0..<20).map { _ in UInt8.random(in: 0...255) })) }
}
