import AppKit
import Observation
import SwiftUI
import TwofoldCore

@MainActor
@Observable
final class ToastModel {
    var account: Account?
    var code = ""
    var isPresented = false
}

/// A floating glass confirmation near the top of the screen, like the system volume HUD.
/// It springs in and blurs away; it never just appears or vanishes.
@MainActor
final class ToastController {
    private let model = ToastModel()
    private var generation = 0
    private lazy var panel: NSPanel = {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 140),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.level = .statusBar
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.contentView = NSHostingView(rootView: ToastView(model: model))
        return panel
    }()

    func show(account: Account, code: String) {
        generation += 1
        let current = generation

        let restart = model.isPresented
        model.account = account
        model.code = code
        if let screen = NSScreen.main {
            let frame = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: frame.midX - panel.frame.width / 2, y: frame.maxY - panel.frame.height - 30))
        }
        panel.orderFrontRegardless()
        DispatchQueue.main.async { [model] in
            withAnimation(.spring(duration: restart ? 0.3 : 0.45, bounce: 0.3)) { model.isPresented = true }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.9) { [weak self] in
            guard let self, self.generation == current else { return }
            withAnimation(.smooth(duration: 0.35)) { self.model.isPresented = false }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.38) {
                if self.generation == current { self.panel.orderOut(nil) }
            }
        }
    }
}

private struct ToastView: View {
    let model: ToastModel

    var body: some View {
        Group {
            if let account = model.account {
                HStack(spacing: 14) {
                    IconTile(seed: account.displayIssuer, side: 36)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(account.displayIssuer)
                            .font(.system(size: 13, weight: .semibold))
                        Label("Copied", systemImage: "checkmark")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.green)
                            .symbolEffect(.bounce, value: model.isPresented)
                    }
                    Spacer(minLength: 16)
                    Text(model.code.groupedCode)
                        .font(.system(size: 26, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
                .padding(.leading, 14)
                .padding(.trailing, 22)
                .frame(height: 62)
                .fixedSize()
                .glassEffect(.regular, in: .capsule)
            }
        }
        .scaleEffect(model.isPresented ? 1 : 0.8)
        .offset(y: model.isPresented ? 0 : -14)
        .blur(radius: model.isPresented ? 0 : 12)
        .opacity(model.isPresented ? 1 : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
