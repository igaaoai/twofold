import AppKit
import SwiftUI

/// Debug aid: `Twofold --demo --snapshot out.png` renders each screen to an image.
/// Offscreen rendering can't sample a real backdrop, so glass shows flatter than on screen.
@MainActor
enum Snapshot {
    static func render(store: Store, to url: URL) {
        var images: [CGImage] = []
        store.isPresented = true
        for setup in [{ store.route = .list }, { store.query = "g" }, { store.query = ""; store.showingAddActions = true }, { store.showingAddActions = false; store.route = .settings }, { store.route = .add }] {
            setup()
            for scheme in [ColorScheme.light, .dark] {
                let view = PanelView()
                    .environment(store)
                    .frame(width: 392, height: 600)
                    .background(LinearGradient(colors: [.purple, .blue, .teal], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .environment(\.colorScheme, scheme)
                let renderer = ImageRenderer(content: view)
                renderer.scale = 2
                if let image = renderer.cgImage { images.append(image) }
            }
        }
        // Rows on their own, since scroll views don't render offscreen.
        for scheme in [ColorScheme.light, .dark] {
            let now = Date()
            let rows = VStack(spacing: 2) {
                ForEach(Array(store.filtered.prefix(8).enumerated()), id: \.element.id) { index, account in
                    AccountRow(account: account, date: index == 3 ? now.addingTimeInterval(account.secondsRemaining(at: now) - 3) : now,
                               isSelected: index == 0, isCopied: index == 5)
                        .frame(height: 58)
                }
            }
            .padding(6)
            .frame(width: 360)
            .glassEffect(.regular, in: .rect(cornerRadius: 26, style: .continuous))
            .padding(.top, 58)
            .frame(width: 392, height: 600, alignment: .top)
            .background(LinearGradient(colors: [.purple, .blue, .teal], startPoint: .topLeading, endPoint: .bottomTrailing))
            .environment(\.colorScheme, scheme)
            let renderer = ImageRenderer(content: rows)
            renderer.scale = 2
            if let image = renderer.cgImage {
                let rep = NSBitmapImageRep(cgImage: image)
                try? rep.representation(using: .png, properties: [:])?.write(to: url.deletingPathExtension().appendingPathExtension("rows-\(scheme == .light ? "light" : "dark").png"))
            }
        }
        // Spotlight mode, wider and bigger.
        store.route = .list
        store.showingAddActions = false
        store.query = ""
        store.presentation = .spotlight
        for scheme in [ColorScheme.light, .dark] {
            let view = PanelView()
                .environment(store)
                .frame(width: 612, height: 160)
                .background(LinearGradient(colors: [.purple, .blue, .teal], startPoint: .topLeading, endPoint: .bottomTrailing))
                .environment(\.colorScheme, scheme)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            if let image = renderer.cgImage {
                let rep = NSBitmapImageRep(cgImage: image)
                try? rep.representation(using: .png, properties: [:])?.write(to: url.deletingPathExtension().appendingPathExtension("spotlight-\(scheme == .light ? "light" : "dark").png"))
            }
        }
        store.presentation = .menuBar

        guard let first = images.first else { return }
        let width = first.width * 2, height = first.height * images.count / 2
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        for (index, image) in images.enumerated() {
            let x = (index % 2) * first.width
            let y = height - (index / 2 + 1) * first.height
            context.draw(image, in: CGRect(x: x, y: y, width: first.width, height: first.height))
        }
        let rep = NSBitmapImageRep(cgImage: context.makeImage()!)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}
