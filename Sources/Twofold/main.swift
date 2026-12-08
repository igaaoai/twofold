import AppKit
import CoreSpotlight
import TwofoldCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var store: Store!
    private var panel: PanelController!
    private var hotKey: HotKey?
    private let toast = ToastController()
    /// The app you were in before Spotlight launched us, so focus can go back to it.
    private var previousApp: NSRunningApplication?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let demo = CommandLine.arguments.contains("--demo")
        if !demo { Migration.run() }
        store = Store(vault: demo ? MemoryVault(Demo.accounts) : KeychainVault(), indexesSpotlight: !demo)
        panel = PanelController(store: store, keepOpen: demo)
        store.showToast = { [toast] account, code in toast.show(account: account, code: code) }

        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
            MainActor.assumeIsolated { self?.previousApp = app }
        }
        previousApp = NSWorkspace.shared.frontmostApplication

        // The global shortcut (⌥⌘. by default) opens it in the middle of the screen, like Spotlight.
        store.applyShortcut = { [weak self] shortcut in
            guard let self else { return }
            self.hotKey = nil
            guard let shortcut else { return }
            self.hotKey = HotKey(keyCode: shortcut.keyCode, modifiers: shortcut.modifiers) { [weak self] in
                self?.panel.toggle(.spotlight)
            }
            if self.hotKey?.isRegistered == false {
                self.store.show("\(shortcut.symbols.joined()) is taken by another app. Pick another in Settings.", .error)
            }
        }
        store.applyShortcut(store.shortcut)

        if let index = CommandLine.arguments.firstIndex(of: "--snapshot"), index + 1 < CommandLine.arguments.count {
            Snapshot.render(store: store, to: URL(fileURLWithPath: CommandLine.arguments[index + 1]))
            NSApp.terminate(nil)
            return
        }

        // Give the menu bar a moment to place the new icon before anchoring to it.
        if demo || store.accounts.isEmpty, !launchedFromSpotlight {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self.panel.show() }
        }
    }

    private var launchedFromSpotlight = false

    func application(_ application: NSApplication, willContinueUserActivityWithType type: String) -> Bool {
        if type == CSSearchableItemActionType { launchedFromSpotlight = true }
        return type == CSSearchableItemActionType
    }

    func application(
        _ application: NSApplication,
        continue userActivity: NSUserActivity,
        restorationHandler: @escaping ([any NSUserActivityRestoring]) -> Void
    ) -> Bool {
        guard userActivity.activityType == CSSearchableItemActionType,
              let identifier = userActivity.userInfo?[CSSearchableItemActivityIdentifier] as? String
        else { return false }
        launchedFromSpotlight = true
        panel.hide()
        store.copyFromSpotlight(identifier, returnTo: previousApp)
        return true
    }

    // Opening the app from Finder or Launchpad shows the panel.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        panel.show(.spotlight)
        return false
    }
}

MainActor.assumeIsolated {
    let delegate = AppDelegate()
    NSApplication.shared.delegate = delegate
    NSApplication.shared.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { NSApplication.shared.run() }
}
