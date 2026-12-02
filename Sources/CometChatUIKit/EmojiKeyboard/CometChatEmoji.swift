import Foundation
import CometChatCore

/// One emoji — **v5's `CometChatEmoji`** (`Shared/Views/Emoji Keyboard/CometChatEmoji.swift`),
/// kept as the UIKit keyboard's callback payload so a v5 host's `(CometChatEmoji) -> Void`
/// compiles unchanged (EK-D7). A thin value over Core's `ChatEmoji`.
public struct CometChatEmoji: Hashable, Sendable {
    /// The emoji's keywords — parsed and never read by the Kit (android-bugs.md EK7).
    public let keywords: [String]
    /// The glyph.
    public let emoji: String

    /// An emoji with its keywords.
    public init(keywords: [String], emoji: String) {
        self.keywords = keywords
        self.emoji = emoji
    }

    init(_ core: ChatEmoji) {
        self.init(keywords: core.keywords, emoji: core.emoji)
    }
}

/// One category — v5's internal `CometChatEmojiCategory`, made public so
/// ``CometChatEmojiKeyboard/emojiCategories`` is readable. v5's `symbol` (the asset name) is
/// dropped: the icon follows the id.
public struct CometChatEmojiCategory: Hashable, Sendable {
    /// The category id — `people`, `animals_and_nature`, …
    public let id: String
    /// The category's name, the section header — an English literal (EK6).
    public let name: String
    /// The category's emojis, in order.
    public let emojis: [CometChatEmoji]

    init(_ core: ChatEmojiCategory) {
        id = core.id
        name = core.name
        emojis = core.emojis.map(CometChatEmoji.init)
    }
}
