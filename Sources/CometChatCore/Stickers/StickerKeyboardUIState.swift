import Foundation

/// What the sticker keyboard shows — Android's `StickerKeyboardUIState`
/// (`chatuikit-core/…/state/StickerKeyboardUIState.kt:19-46`).
///
/// ```
/// [initial] → loading          the keyboard appears
/// loading   → content          the fetch found stickers
/// loading   → empty            the fetch found none
/// loading   → error            the fetch failed
/// error     → loading          Retry
/// ```
///
/// `content` carries no data, as on Android: the sets are the store's
/// ``CometChatStickerKeyboardStore/stickerSets``.
public enum StickerKeyboardUIState: Equatable, Sendable {
    /// Fetching. The toolkits show a shimmer.
    case loading
    /// Stickers are available.
    case content
    /// The fetch succeeded with no stickers.
    case empty
    /// The fetch failed. The toolkits show the error text and Retry.
    case error(CometChatError)
}
