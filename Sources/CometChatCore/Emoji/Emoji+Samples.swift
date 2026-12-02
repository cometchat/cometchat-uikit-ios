import Foundation

// Sample VALUES for the emoji keyboard's stories (emojikeyboard/CometChatCore.md §6). Values
// only, built through the public initialisers; never the 1 570-emoji file — the Storybook's
// baselines must stay cheap.
//
//   1, 2, 6, 7, 8, 9, 10  →  ChatEmojiCategory.samples (three categories with real ids)
//   3                     →  ChatEmojiCategory.samplesEightCategories (all eight ids)
//   4 loading · 5 empty   →  no categories; the state is the fixture

extension ChatEmojiCategory {

    /// Three categories with Android's real ids, so the icons resolve: 99, 90 and 81 glyphs —
    /// 11, 10 and 9 rows at nine columns, each taller than the sheet's 350 pt grid, so the
    /// scroll → tab rule behaves as it does on real data.
    public static let samples: [ChatEmojiCategory] = [
        ChatEmojiCategory(id: "people", name: "Smileys", emojis: glyphs(from: 0x1F600, count: 80)
                          + glyphs(from: 0x1F910, count: 19)),
        ChatEmojiCategory(id: "animals_and_nature", name: "Animals & Nature",
                          emojis: glyphs(from: 0x1F400, count: 63) + glyphs(from: 0x1F980, count: 27)),
        ChatEmojiCategory(id: "flags", name: "Flags", emojis: flags(count: 81)),
    ]

    /// All eight of Android's ids, in file order, eight glyphs each — enough tabs that the
    /// strip must scroll the selected one into view.
    public static let samplesEightCategories: [ChatEmojiCategory] = [
        ChatEmojiCategory(id: "people", name: "Smileys", emojis: glyphs(from: 0x1F600, count: 8)),
        ChatEmojiCategory(id: "animals_and_nature", name: "Animals & Nature",
                          emojis: glyphs(from: 0x1F400, count: 8)),
        ChatEmojiCategory(id: "food_and_drink", name: "Food", emojis: glyphs(from: 0x1F345, count: 8)),
        ChatEmojiCategory(id: "activity", name: "Activity", emojis: glyphs(from: 0x26BD, count: 1)
                          + glyphs(from: 0x1F3C0, count: 7)),
        ChatEmojiCategory(id: "travel_and_places", name: "Travel & Places",
                          emojis: glyphs(from: 0x1F680, count: 8)),
        ChatEmojiCategory(id: "objects", name: "Objects", emojis: glyphs(from: 0x1F4A1, count: 8)),
        ChatEmojiCategory(id: "symbols", name: "symbols", emojis: glyphs(from: 0x1F493, count: 8)),
        ChatEmojiCategory(id: "flags", name: "Flags", emojis: flags(count: 8)),
    ]

    /// `count` consecutive emoji scalars from `start`.
    private static func glyphs(from start: UInt32, count: Int) -> [ChatEmoji] {
        (0..<UInt32(count)).compactMap { Unicode.Scalar(start + $0) }.map { ChatEmoji(emoji: String($0)) }
    }

    /// Regional-indicator flag pairs (A–Z × A–Z), the first `count` of them.
    private static func flags(count: Int) -> [ChatEmoji] {
        let base: UInt32 = 0x1F1E6
        let codes = ["US", "GB", "FR", "DE", "IT", "ES", "JP", "CN", "IN", "BR", "CA", "AU", "MX", "RU",
                     "KR", "NL", "SE", "NO", "DK", "FI", "PL", "PT", "IE", "BE", "CH", "AT", "GR", "TR",
                     "IL", "EG", "ZA", "NG", "KE", "AR", "CL", "CO", "PE", "VE", "NZ", "SG", "MY", "TH",
                     "VN", "PH", "ID", "PK", "BD", "LK", "NP", "AE", "SA", "QA", "KW", "IR", "IQ", "UA",
                     "CZ", "SK", "HU", "RO", "BG", "RS", "HR", "SI", "IS", "LU", "MT", "CY", "EE", "LV",
                     "LT", "MA", "DZ", "TN", "GH", "ET", "TZ", "UG", "CU", "JM", "HK"]
        return codes.prefix(count).map { code in
            let scalars = code.unicodeScalars.compactMap { Unicode.Scalar(base + $0.value - 65) }
            return ChatEmoji(emoji: String(String.UnicodeScalarView(scalars)))
        }
    }
}
