import SwiftUI
import TwofoldCore

struct AccountList: View {
    @Environment(Store.self) private var store
    @Environment(\.panelScale) private var scale

    var body: some View {
        let accounts = store.visibleAccounts
        let rowHeight = 50 * scale
        ScrollViewReader { proxy in
            ScrollView {
                // Paused while the panel is hidden: it stays in memory, and an unpaused
                // timeline keeps redrawing at 30 fps in the background.
                TimelineView(.animation(minimumInterval: 1 / 30, paused: !store.isPresented)) { context in
                    LazyVStack(spacing: 1) {
                        ForEach(accounts) { account in
                            AccountRow(
                                account: account,
                                date: context.date,
                                isSelected: account.id == store.selection,
                                isCopied: account.id == store.copiedID
                            )
                            .frame(height: rowHeight)
                            .id(account.id)
                            .onHover { if $0 { store.selection = account.id } }
                            .onTapGesture { store.copy(account, close: true) }
                            .contextMenu {
                                Button("Copy Code", systemImage: "doc.on.doc") { store.copy(account, close: false) }
                                Button("Edit…", systemImage: "pencil") { store.navigate(.edit(account.id)) }
                                Divider()
                                Button("Delete", systemImage: "trash", role: .destructive) { store.delete(account) }
                            }
                            .transition(.blurReplace)
                        }
                    }
                    .padding(6)
                }
            }
            .scrollIndicators(.never)
            .frame(height: min(CGFloat(accounts.count) * (rowHeight + 1) + 12, 7.5 * (rowHeight + 1)))
            .onChange(of: store.selection) { _, id in
                guard let id else { return }
                withAnimation(.smooth(duration: 0.2)) { proxy.scrollTo(id) }
            }
        }
    }
}

struct AccountRow: View {
    @Environment(\.panelScale) private var scale
    let account: Account
    let date: Date
    let isSelected: Bool
    let isCopied: Bool

    var body: some View {
        let code = account.code(at: date)
        let remaining = account.secondsRemaining(at: date)
        let urgent = remaining <= 5

        HStack(spacing: 11 * scale) {
            IconTile(seed: account.displayIssuer, side: 30 * scale)

            VStack(alignment: .leading, spacing: 1) {
                Text(account.displayIssuer)
                    .font(.system(size: 13 * scale, weight: .semibold))
                    .lineLimit(1)
                if let subtitle = account.subtitle {
                    Text(subtitle)
                        .font(.system(size: 11 * scale))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }

            Spacer(minLength: 8)

            ZStack(alignment: .trailing) {
                if isCopied {
                    Label("Copied", systemImage: "checkmark")
                        .font(.system(size: 12 * scale, weight: .semibold))
                        .foregroundStyle(.green)
                        .transition(.blurReplace.combined(with: .scale(0.85)))
                } else {
                    Text(code.groupedCode)
                        .font(.system(size: 18 * scale, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .tracking(0.5)
                        .contentTransition(.numericText())
                        .transition(.blurReplace.combined(with: .scale(0.85)))
                }
            }
            .animation(.snappy(duration: 0.35), value: code)

            CountdownRing(fraction: remaining / Double(account.period), urgent: urgent)
                .frame(width: 14 * scale, height: 14 * scale)
        }
        .padding(.horizontal, 10 * scale)
        .frame(maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 12 * scale, style: .continuous)
                .fill(.primary.opacity(isSelected ? 0.08 : 0))
        }
        .contentShape(.rect(cornerRadius: 12 * scale))
        .animation(.easeOut(duration: 0.12), value: isSelected)
    }
}

extension String {
    /// "123456" → "123 456", "12345678" → "1234 5678".
    var groupedCode: String {
        let split = index(startIndex, offsetBy: count / 2)
        return "\(self[..<split]) \(self[split...])"
    }
}

struct CountdownRing: View {
    let fraction: Double
    let urgent: Bool

    var body: some View {
        ZStack {
            Circle()
                .stroke(.primary.opacity(0.1), lineWidth: 2)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(urgent ? Color.orange : Theme.accent, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}

enum Theme {
    /// Twofold's own accent, so it keeps its identity even with a graphite system accent.
    static let accent = Color(red: 0.33, green: 0.40, blue: 0.98)
}

/// The service's initial on a softly tinted square. The color comes from the name, so it's stable.
struct IconTile: View {
    let seed: String
    var side: CGFloat = 30

    static let palette: [Color] = [
        Color(red: 0.36, green: 0.45, blue: 0.98),  // indigo
        Color(red: 0.10, green: 0.60, blue: 0.95),  // blue
        Color(red: 0.05, green: 0.66, blue: 0.62),  // teal
        Color(red: 0.20, green: 0.68, blue: 0.32),  // green
        Color(red: 0.92, green: 0.58, blue: 0.05),  // amber
        Color(red: 0.95, green: 0.38, blue: 0.22),  // coral
        Color(red: 0.92, green: 0.26, blue: 0.48),  // pink
        Color(red: 0.62, green: 0.36, blue: 0.95),  // violet
        Color(red: 0.45, green: 0.50, blue: 0.58),  // graphite
    ]

    var body: some View {
        let color = Self.palette[Self.index(for: seed)]
        Text(seed.first.map { String($0).uppercased() } ?? "?")
            .font(.system(size: side * 0.46, weight: .bold, design: .rounded))
            .foregroundStyle(color)
            .frame(width: side, height: side)
            .background(color.opacity(0.16), in: .rect(cornerRadius: side * 0.28, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: side * 0.28, style: .continuous).strokeBorder(color.opacity(0.22), lineWidth: 0.5))
    }

    private static func index(for seed: String) -> Int {
        var hash: UInt32 = 2_166_136_261  // FNV-1a
        for byte in seed.lowercased().utf8 { hash = (hash ^ UInt32(byte)) &* 16_777_619 }
        return Int(hash % UInt32(palette.count))
    }
}
