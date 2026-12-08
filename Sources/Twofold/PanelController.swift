import AppKit
import SwiftUI

/// Owns the menu bar icon and the floating glass panel under it.
///
/// The panel is a tall, fully transparent window; SwiftUI draws the glass inside it,
/// so height changes animate as springs instead of window resizes.
@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    private let store: Store
    private let keepOpen: Bool
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let panel = GlassPanel(
        contentRect: NSRect(origin: .zero, size: PanelController.size(for: .menuBar)),
        styleMask: [.borderless, .nonactivatingPanel],
        backing: .buffered,
        defer: true
    )
    private var clickMonitor: Any?
    private var lastHide = Date.distantPast

    init(store: Store, keepOpen: Bool) {
        self.store = store
        self.keepOpen = keepOpen
        super.init()

        if let button = statusItem.button {
            // Sized to fill the menu bar like full-height icons (e.g. Amphetamine's moon).
            let image = NSImage(systemSymbolName: "key.fill", accessibilityDescription: "Twofold")?
                .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 15, weight: .medium))
            image?.isTemplate = true
            button.image = image
            button.target = self
            button.action = #selector(statusItemClicked)
            button.sendAction(on: [.leftMouseDown, .rightMouseDown])
        }

        let host = NSHostingView(rootView: PanelView().environment(store))
        host.sizingOptions = []
        panel.contentView = host
        panel.delegate = self
        panel.onCancel = { [weak self] in
            guard let self, !self.store.handleEscape() else { return }
            self.hide()
        }
        panel.onPasteNonText = { [weak store] in store?.importFromPasteboard() }
        panel.onCommand = { [weak store] key in store?.handleCommand(key) ?? false }

        // Settings records the global shortcut from the next key press.
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak store] event in
            nonisolated(unsafe) let event = event  // local monitors run on the main thread
            let consumed = MainActor.assumeIsolated { store?.record(event) == true }
            return consumed ? nil : event
        }

        store.hidePanel = { [weak self] in self?.hide() }
        store.showPanel = { [weak self, weak store] in self?.show(store?.presentation ?? .menuBar) }
    }

    @objc private func statusItemClicked() { toggle(.menuBar) }

    func toggle(_ presentation: Presentation) {
        if store.isPresented {
            hide()
        } else if Date.now.timeIntervalSince(lastHide) > 0.25 {
            show(presentation)
        }
    }

    func show(_ presentation: Presentation = .menuBar) {
        hideGeneration += 1  // cancels a close that's still animating
        let wasOnScreen = panel.isVisible
        store.presentation = presentation
        position(presentation)
        store.panelWillShow()
        panel.makeKeyAndOrderFront(nil)
        statusItem.button?.highlight(presentation == .menuBar)

        // Let SwiftUI draw the closed state once, then spring it open.
        DispatchQueue.main.async { [store] in
            withAnimation(.spring(duration: wasOnScreen ? 0.3 : 0.42, bounce: 0.24)) { store.isPresented = true }
        }

        if clickMonitor == nil, !keepOpen {
            clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
                MainActor.assumeIsolated { self?.hideUnlessBusy() }
            }
        }
    }

    func hide() {
        guard panel.isVisible, store.isPresented else { return }
        withAnimation(.smooth(duration: 0.24)) { store.isPresented = false }
        lastHide = .now
        statusItem.button?.highlight(false)
        if let clickMonitor { NSEvent.removeMonitor(clickMonitor) }
        clickMonitor = nil
        store.panelDidHide()

        hideGeneration += 1
        let generation = hideGeneration
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.26) { [weak self] in
            guard let self, self.hideGeneration == generation else { return }
            self.panel.orderOut(nil)
        }
    }

    private var hideGeneration = 0

    private func hideUnlessBusy() {
        guard !keepOpen, !store.isAuthenticating else { return }
        hide()
    }

    func windowDidResignKey(_ notification: Notification) {
        hideUnlessBusy()
    }

    private func position(_ presentation: Presentation) {
        let size = Self.size(for: presentation)
        panel.setContentSize(size)

        switch presentation {
        case .spotlight:
            // Same spot as Spotlight: centered, about a quarter of the way down the screen the pointer is on.
            let mouse = NSEvent.mouseLocation
            guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }
            let frame = screen.frame
            let top = frame.maxY - frame.height * 0.24
            panel.setFrameOrigin(NSPoint(x: frame.midX - size.width / 2, y: top + 8 - size.height))

        case .menuBar:
            guard let screen = statusItem.button?.window?.screen ?? NSScreen.main else { return }
            var anchor = NSRect(x: screen.visibleFrame.maxX - 120, y: screen.visibleFrame.maxY, width: 0, height: 0)
            if let button = statusItem.button, let window = button.window, window.frame.minY > screen.frame.midY {
                anchor = window.convertToScreen(button.convert(button.bounds, to: nil))
            }
            let visible = screen.visibleFrame
            let x = min(max(anchor.midX - size.width / 2, visible.minX + 4), visible.maxX - size.width - 4)
            // The SwiftUI content has 8pt of top padding, so the glass sits 6pt below the menu bar.
            panel.setFrameOrigin(NSPoint(x: x, y: anchor.minY + 2 - size.height))
        }
    }

    static func size(for presentation: Presentation) -> NSSize {
        NSSize(width: PanelView.width(for: presentation) + 32, height: 760)
    }
}

/// Borderless, non-activating: it takes the keyboard without stealing focus from the app
/// you're in, so shortcut → type → Return → ⌘V never leaves that app.
final class GlassPanel: NSPanel {
    var onCancel: (() -> Void)?
    var onPasteNonText: (() -> Void)?
    var onCommand: ((String) -> Bool)?

    override init(contentRect: NSRect, styleMask style: NSWindow.StyleMask, backing: NSWindow.BackingStoreType, defer flag: Bool) {
        super.init(contentRect: contentRect, styleMask: style, backing: backing, defer: flag)
        isFloatingPanel = true
        level = .popUpMenu
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isMovable = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) { onCancel?() }

    // An accessory app has no Edit menu, so route the standard shortcuts by hand.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard flags.contains(.command), let key = event.charactersIgnoringModifiers?.lowercased() else {
            return super.performKeyEquivalent(with: event)
        }

        if flags == .command, key == "v", NSPasteboard.general.string(forType: .string) == nil {
            onPasteNonText?()
            return true
        }

        let action: Selector? = switch (key, flags.contains(.shift)) {
        case ("x", false): #selector(NSText.cut(_:))
        case ("c", false): #selector(NSText.copy(_:))
        case ("v", false): #selector(NSText.paste(_:))
        case ("a", false): #selector(NSText.selectAll(_:))
        case ("z", false): Selector(("undo:"))
        case ("z", true): Selector(("redo:"))
        default: nil
        }
        if let action, NSApp.sendAction(action, to: nil, from: self) { return true }
        if onCommand?(key) == true { return true }
        return super.performKeyEquivalent(with: event)
    }
}
