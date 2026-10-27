// Renders the 1024px app icon: swift scripts/make-icon.swift <output.png>
import AppKit
import SwiftUI

struct Icon: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 186, style: .continuous)
        ZStack {
            shape
                .fill(LinearGradient(
                    colors: [Color(red: 0.42, green: 0.40, blue: 1.0), Color(red: 0.12, green: 0.72, blue: 0.95), Color(red: 0.20, green: 0.90, blue: 0.80)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ))
            // Glassy sheen across the top.
            shape
                .fill(LinearGradient(colors: [.white.opacity(0.38), .white.opacity(0.0)], startPoint: .top, endPoint: .center))
            shape
                .strokeBorder(LinearGradient(colors: [.white.opacity(0.6), .white.opacity(0.08)], startPoint: .top, endPoint: .bottom), lineWidth: 6)

            // Two overlapping glass discs: "twofold".
            ZStack {
                Circle()
                    .fill(.white.opacity(0.28))
                    .frame(width: 400, height: 400)
                    .offset(x: -95, y: -40)
                Circle()
                    .fill(.white.opacity(0.92))
                    .frame(width: 400, height: 400)
                    .offset(x: 95, y: 40)
                    .shadow(color: .black.opacity(0.18), radius: 24, y: 14)
                Image(systemName: "lock.fill")
                    .font(.system(size: 170, weight: .semibold))
                    .foregroundStyle(LinearGradient(colors: [Color(red: 0.35, green: 0.36, blue: 0.98), Color(red: 0.10, green: 0.62, blue: 0.92)], startPoint: .top, endPoint: .bottom))
                    .offset(x: 95, y: 40)
            }
        }
        .frame(width: 824, height: 824)
        .shadow(color: .black.opacity(0.28), radius: 22, y: 14)
        .frame(width: 1024, height: 1024)
    }
}

let output = URL(fileURLWithPath: CommandLine.arguments[1])
MainActor.assumeIsolated {
    let renderer = ImageRenderer(content: Icon())
    renderer.scale = 1
    guard let image = renderer.cgImage else { fatalError("render failed") }
    let rep = NSBitmapImageRep(cgImage: image)
    try! rep.representation(using: .png, properties: [:])!.write(to: output)
}
