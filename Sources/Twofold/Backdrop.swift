import AppKit
import SwiftUI

/// Demo only (`--backdrop`): a colorful full-screen wallpaper behind the panel, so screenshots
/// show the glass over something pleasant instead of whatever is on your desktop.
@MainActor
enum Backdrop {
    private static var window: NSWindow?

    static func show() {
        guard let screen = NSScreen.main else { return }
        let window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.level = .floating
        window.ignoresMouseEvents = true
        window.contentView = NSHostingView(rootView: Wallpaper())
        window.orderFrontRegardless()
        self.window = window
    }
}

private struct Wallpaper: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        MeshGradient(
            width: 3, height: 3,
            points: [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [0.55, 0.45], [1, 0.5], [0, 1], [0.5, 1], [1, 1]],
            colors: dark
                ? [.init(red: 0.10, green: 0.10, blue: 0.30), .init(red: 0.25, green: 0.14, blue: 0.45), .init(red: 0.06, green: 0.20, blue: 0.40),
                   .init(red: 0.18, green: 0.22, blue: 0.62), .init(red: 0.42, green: 0.22, blue: 0.62), .init(red: 0.10, green: 0.36, blue: 0.58),
                   .init(red: 0.08, green: 0.12, blue: 0.28), .init(red: 0.30, green: 0.14, blue: 0.40), .init(red: 0.06, green: 0.24, blue: 0.36)]
                : [.init(red: 0.78, green: 0.84, blue: 1.00), .init(red: 0.92, green: 0.80, blue: 0.98), .init(red: 0.74, green: 0.90, blue: 0.98),
                   .init(red: 0.62, green: 0.70, blue: 1.00), .init(red: 0.90, green: 0.70, blue: 0.95), .init(red: 0.60, green: 0.86, blue: 0.96),
                   .init(red: 0.80, green: 0.80, blue: 0.98), .init(red: 0.96, green: 0.82, blue: 0.90), .init(red: 0.76, green: 0.92, blue: 0.94)]
        )
        .ignoresSafeArea()
    }
}
