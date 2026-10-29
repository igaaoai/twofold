import SwiftUI
import TwofoldCore

struct AccountList: View {
    @Environment(Store.self) private var store
    private let rowHeight: CGFloat = 58

    var body: some View {
        let accounts = store.visibleAccounts
        ScrollViewReader { proxy in
            ScrollView {
                // Paused while the panel is hidden: it stays in memory, and an unpaused
                // timeline keeps redrawing at 30 fps in the background.
                TimelineView(.animation(minimumInterval: 1 / 30, paused: !store.isPresented)) { context in
                    LazyVStack(spacing: 2) {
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
            .frame(height: min(CGFloat(accounts.count) * (rowHeight + 2) + 10, 7.5 * (rowHeight + 2)))
            .onChange(of: store.selection) { _, id in
                guard let id else { return }
                withAnimation(.smooth(duration: 0.2)) { proxy.scrollTo(id) }
            }
        }
    }
}

struct AccountRow: View {
    let account: Account
    let date: Date
    let isSelected: Bool
    let isCopied: Bool

    var body: some View {
        let code = account.code(at: date)
        let remaining = account.secondsRemaining(at: date)
        let urgent = remaining <= 5

        HStack(spacing: 12) {
            Monogram(seed: account.displayIssuer)

            VStack(alignment: .leading, spacing: 1) {
                Text(account.displayIssuer)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                if let subtitle = account.subtitle {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }

            Spacer(minLength: 8)

            ZStack(alignment: .trailing) {
                if isCopied {
                    Label("Copied", systemImage: "checkmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.green)
                        .transition(.blurReplace.combined(with: .scale(0.85)))
                } else {
                    Text(code.groupedCode)
                        .font(.system(size: 20, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .transition(.blurReplace.combined(with: .scale(0.85)))
                }
            }
            .animation(.snappy(duration: 0.35), value: code)

            CountdownRing(fraction: remaining / Double(account.period), urgent: urgent)
        }
        .padding(.horizontal, 12)
        .frame(maxHeight: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.primary.opacity(isSelected ? 0.075 : 0))
        }
        .contentShape(.rect(cornerRadius: 16))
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
                .stroke(.primary.opacity(0.1), lineWidth: 2.5)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(urgent ? Color.orange : Color.accentColor, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: 16, height: 16)
    }
}

/// A colored initial; the color is derived from the name so it's stable across launches.
struct Monogram: View {
    let seed: String

    private static let palette: [(Color, Color)] = [
        (Color(red: 0.40, green: 0.52, blue: 1.00), Color(red: 0.30, green: 0.30, blue: 0.92)),  // indigo
        (Color(red: 0.25, green: 0.78, blue: 1.00), Color(red: 0.05, green: 0.52, blue: 0.95)),  // sky
        (Color(red: 0.20, green: 0.86, blue: 0.72), Color(red: 0.02, green: 0.62, blue: 0.56)),  // teal
        (Color(red: 0.45, green: 0.86, blue: 0.40), Color(red: 0.16, green: 0.66, blue: 0.30)),  // green
        (Color(red: 1.00, green: 0.80, blue: 0.25), Color(red: 0.98, green: 0.58, blue: 0.08)),  // amber
        (Color(red: 1.00, green: 0.55, blue: 0.35), Color(red: 0.94, green: 0.32, blue: 0.20)),  // coral
        (Color(red: 1.00, green: 0.42, blue: 0.58), Color(red: 0.88, green: 0.18, blue: 0.40)),  // pink
        (Color(red: 0.82, green: 0.48, blue: 1.00), Color(red: 0.58, green: 0.26, blue: 0.90)),  // violet
        (Color(red: 0.62, green: 0.66, blue: 0.74), Color(red: 0.40, green: 0.44, blue: 0.52)),  // graphite
    ]

    var body: some View {
        let colors = Self.palette[Self.index(for: seed)]
        Text(seed.first.map { String($0).uppercased() } ?? "?")
            .font(.system(size: 15, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: 34, height: 34)
            .background {
                Circle().fill(LinearGradient(colors: [colors.0, colors.1], startPoint: .topLeading, endPoint: .bottomTrailing))
            }
            .overlay(Circle().strokeBorder(.white.opacity(0.28), lineWidth: 0.5))
            .shadow(color: colors.1.opacity(0.3), radius: 3, y: 1)
    }

    private static func index(for seed: String) -> Int {
        var hash: UInt32 = 2_166_136_261  // FNV-1a
        for byte in seed.lowercased().utf8 { hash = (hash ^ UInt32(byte)) &* 16_777_619 }
        return Int(hash % UInt32(palette.count))
    }
}
