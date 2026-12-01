//
//  CometChatEmojiCategory.swift
 
//
//  Created by Abdullah Ansari on 08/06/22.
//

import Foundation

struct CometChatEmojiCategories: Decodable {
    let emojiCategory: [CometChatEmojiCategory]
}

struct CometChatEmojiCategory: Decodable {
    let id: String
    let symbol: String
    let name: String
    let emojis: [CometChatEmoji]

    /// The section header text. `name` is English data from the embedded JSON, so the header
    /// maps the category `id` to a localized key and falls back to `name` for an unknown id.
    var localizedName: String {
        switch id {
        case "people": return "EMOJI_CATEGORY_PEOPLE".localize()
        case "animals_and_nature": return "EMOJI_CATEGORY_ANIMALS_AND_NATURE".localize()
        case "food_and_drink": return "EMOJI_CATEGORY_FOOD_AND_DRINK".localize()
        case "activity": return "EMOJI_CATEGORY_ACTIVITY".localize()
        case "travel_and_places": return "EMOJI_CATEGORY_TRAVEL_AND_PLACES".localize()
        case "objects": return "EMOJI_CATEGORY_OBJECTS".localize()
        case "symbols": return "EMOJI_CATEGORY_SYMBOLS".localize()
        case "flags": return "EMOJI_CATEGORY_FLAGS".localize()
        default: return name
        }
    }
}
