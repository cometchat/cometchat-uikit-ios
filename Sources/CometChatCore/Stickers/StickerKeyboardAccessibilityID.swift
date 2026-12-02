/// The sticker keyboard's accessibility identifiers — one source for the SwiftUI and UIKit
/// keyboards, so a UI test drives either with the same names (ENG-40948).
package enum StickerKeyboardAccessibilityID {
    package static let sticker = "cometchat.stickerKeyboard.sticker"
    package static let tab = "cometchat.stickerKeyboard.tab"
    package static let loading = "cometchat.stickerKeyboard.loading"
    package static let empty = "cometchat.stickerKeyboard.empty"
    package static let error = "cometchat.stickerKeyboard.error"
    package static let retry = "cometchat.stickerKeyboard.retry"
}
