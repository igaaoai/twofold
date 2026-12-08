import AppKit
import Carbon.HIToolbox

/// The global shortcut that opens Twofold, stored as a Carbon key code and modifiers.
struct Shortcut: Codable, Equatable {
    var keyCode: Int
    var modifiers: Int
    /// What the key looks like, captured when it was recorded (e.g. "." or "K").
    var key: String

    /// ⌥⌘. for new installs. Plain ⌘. is "Cancel" in many Mac apps, so it is only kept for people upgrading.
    static let standard = Shortcut(keyCode: kVK_ANSI_Period, modifiers: optionKey | cmdKey, key: ".")
    static let legacy = Shortcut(keyCode: kVK_ANSI_Period, modifiers: cmdKey, key: ".")

    /// Modifier glyphs in the order macOS shows them, then the key.
    var symbols: [String] {
        var parts: [String] = []
        if modifiers & controlKey != 0 { parts.append("⌃") }
        if modifiers & optionKey != 0 { parts.append("⌥") }
        if modifiers & shiftKey != 0 { parts.append("⇧") }
        if modifiers & cmdKey != 0 { parts.append("⌘") }
        parts.append(key)
        return parts
    }

    /// A key press that can be a global shortcut: it needs ⌘, ⌃ or ⌥ so typing never triggers it.
    init?(event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        var modifiers = 0
        if flags.contains(.command) { modifiers |= cmdKey }
        if flags.contains(.option) { modifiers |= optionKey }
        if flags.contains(.control) { modifiers |= controlKey }
        if flags.contains(.shift) { modifiers |= shiftKey }
        guard modifiers & (cmdKey | optionKey | controlKey) != 0 else { return nil }
        let code = Int(event.keyCode)
        guard let key = Self.name(for: code, characters: event.charactersIgnoringModifiers) else { return nil }
        self.init(keyCode: code, modifiers: modifiers, key: key)
    }

    init(keyCode: Int, modifiers: Int, key: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.key = key
    }

    private static let named: [Int: String] = [
        kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_ForwardDelete: "⌦",
        kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓",
        kVK_Home: "↖", kVK_End: "↘", kVK_PageUp: "⇞", kVK_PageDown: "⇟",
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
        kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
    ]

    private static func name(for keyCode: Int, characters: String?) -> String? {
        if let name = named[keyCode] { return name }
        guard let characters, let first = characters.first, !first.isWhitespace,
              first.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) })
        else { return nil }
        return String(first).uppercased()
    }
}
