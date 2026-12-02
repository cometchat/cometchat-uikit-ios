import Foundation

/// What the emoji keyboard shows. Android has two observable states and no more: the cache
/// is either not yet filled (a blank card on Kotlin, `EmojiKeyBoardView.kt:92-101`) or filled.
///
/// ```
/// [initial] → loading     the keyboard starts parsing the bundled file
/// loading   → content     the parse finished — with categories, or with none if it failed
/// ```
///
/// `content` carries no data: the categories are the store's
/// ``CometChatEmojiKeyboardStore/categories``. The selected tab is a sub-state of `content`,
/// not a case — a `switch` on it would tear the grid down on every scroll tick.
public enum EmojiKeyboardUIState: Equatable, Sendable {
    /// The file is being parsed. Renders **nothing** — Kotlin's blank card, v5's blank grid;
    /// Compose's spinner is not copied (EK-N2, EK-D5).
    case loading
    /// The categories are available — including **none**: a failed parse leaves the keyboard
    /// blank forever (EK16, copied). There is no `.empty` and no `.error`.
    case content
}
