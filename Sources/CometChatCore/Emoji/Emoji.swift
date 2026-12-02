import Foundation

// The emoji keyboard's value types (emojikeyboard/CometChatCore.md §1). Android has no view
// model for the keyboard — `chatuikit-core` holds nothing emoji-related — so these mirror the
// models both Android toolkits parse `emoji.json` into: Compose's `Emoji` / `EmojiCategory`
// (`chatuikit-compose/…/emojikeyboard/model/Emoji.kt`) and the Kotlin View toolkit's.
//
// The names take the Kit's `Chat…` prefix: v5's public `CometChatEmoji` stays the UIKit
// toolkit's callback payload (EK-D7), and a Core type of the same name would be ambiguous in
// every file importing both.

/// One emoji — Compose's `Emoji`, Kotlin's, and v5's `CometChatEmoji`.
public struct ChatEmoji: Identifiable, Hashable, Sendable, Decodable {
    /// The glyph — JSON `emoji`.
    public let emoji: String
    /// JSON `keywords`. Parsed and **never read** — neither Android toolkit has a search
    /// (android-bugs.md EK7, copied). The `fitzpatrick_scale` key one entry carries is ignored,
    /// as Gson ignores it.
    public let keywords: [String]

    /// The glyph: no two entries in Android's file share one.
    public var id: String { emoji }

    /// An emoji with its keywords.
    public init(emoji: String, keywords: [String] = []) {
        self.emoji = emoji
        self.keywords = keywords
    }

    private enum CodingKeys: String, CodingKey { case emoji, keywords }

    /// Decodes JSON `{ "emoji": …, "keywords": [...] }`; absent keywords decode as none.
    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        emoji = try c.decode(String.self, forKey: .emoji)
        keywords = try c.decodeIfPresent([String].self, forKey: .keywords) ?? []
    }
}

/// One category — Compose's `EmojiCategory`; v5's internal `CometChatEmojiCategory`.
///
/// Android's `symbol` is not carried: it is `0` for every category in the file and is read
/// only for an unknown id. The tab icon is derived from ``id`` instead (``EmojiCategoryIcon``),
/// so a value can never carry a wrong icon — v5's `symbols` category showed the animals icon
/// (EK-V1, corrected).
public struct ChatEmojiCategory: Identifiable, Hashable, Sendable, Decodable {
    /// JSON `id` — `people`, `animals_and_nature`, … The tab icon's key.
    public let id: String
    /// JSON `name` — an English literal, the section header and the tab's accessibility label.
    /// `symbols` is lower-case in Android's file and stays so (EK6, copied).
    public let name: String
    /// The category's emojis, in file order. An empty array is tolerated, as Kotlin
    /// tolerates it (Compose's `require` is not copied — EK18).
    public let emojis: [ChatEmoji]

    /// A category of `emojis`.
    public init(id: String, name: String, emojis: [ChatEmoji]) {
        self.id = id
        self.name = name
        self.emojis = emojis
    }

    private enum CodingKeys: String, CodingKey { case id, name, emojis }
}

/// Android's id → drawable map (`EmojiKeyBoardView.kt:172-181`; Compose
/// `EmojiCategoryTabBar.kt:40-49`), as the eight `CometChatAsset` cases.
public enum EmojiCategoryIcon: String, CaseIterable, Sendable {
    case smileys = "people"
    case animals = "animals_and_nature"
    case food = "food_and_drink"
    case activity
    case travel = "travel_and_places"
    case objects
    case symbols
    case flags

    /// The icon for a category id. Android lower-cases the id first; `nil` for an unknown id —
    /// Android draws resource `0`, i.e. nothing.
    public init?(categoryId: String) {
        self.init(rawValue: categoryId.lowercased())
    }

    /// v5's template PNG for this category, `cc-emoji-smileys` … `cc-emoji-flags`.
    public var asset: CometChatAsset {
        switch self {
        case .smileys: .emojiSmileys
        case .animals: .emojiAnimals
        case .food: .emojiFood
        case .activity: .emojiActivity
        case .travel: .emojiTravel
        case .objects: .emojiObjects
        case .symbols: .emojiSymbols
        case .flags: .emojiFlags
        }
    }
}
