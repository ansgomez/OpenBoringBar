import Foundation

/// Picks an emoji badge for terminal windows that run a zellij session, so
/// several Alacritty windows can be told apart in the bar. zellij sets the
/// window title to `<session> | <pane title>`; the session name decides the
/// emoji: a keyword match first, otherwise a stable pick from a palette.
enum TerminalSessionBadge {
    static let terminalBundleIdentifiers: Set<String> = ["org.alacritty"]

    /// Ordered: the first keyword contained in the session name wins.
    static let keywordEmojis: [(keyword: String, emoji: String)] = [
        ("admin", "🛠"),
        ("research", "🔬"),
        ("teach", "🎓"),
        ("lecture", "🎓"),
        ("mail", "✉️"),
        ("paper", "📄"),
        ("talk", "🎤"),
        ("slides", "🎤"),
        ("notes", "📝"),
        ("dev", "💻"),
        ("tools", "🧰"),
        ("calendar", "📅"),
    ]

    /// Visually distinct emojis for sessions no keyword matches.
    static let fallbackPalette: [String] = [
        "🦊", "🌵", "🚀", "🍋", "🐙", "🌈", "🍄", "🐝", "🧊", "🔥",
        "🌻", "🐢", "🎲", "🪐", "🍉", "🦉", "⚓️", "🎈", "🌙", "🐳",
    ]

    static func badge(bundleIdentifier: String?, title: String) -> String? {
        sessionName(bundleIdentifier: bundleIdentifier, title: title)
            .map(emoji(forSession:))
    }

    static func sessionName(bundleIdentifier: String?, title: String) -> String? {
        guard let bundleIdentifier,
              terminalBundleIdentifiers.contains(bundleIdentifier),
              let separator = title.range(of: " | ") else {
            return nil
        }
        let name = title[..<separator.lowerBound].trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? nil : name
    }

    static func emoji(forSession session: String) -> String {
        let lowered = session.lowercased()
        if let match = keywordEmojis.first(where: { lowered.contains($0.keyword) }) {
            return match.emoji
        }
        let index = Int(fnv1a(lowered) % UInt64(fallbackPalette.count))
        return fallbackPalette[index]
    }

    /// FNV-1a over UTF-8: stable across launches, unlike `hashValue`.
    static func fnv1a(_ text: String) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01b3
        }
        return hash
    }
}
