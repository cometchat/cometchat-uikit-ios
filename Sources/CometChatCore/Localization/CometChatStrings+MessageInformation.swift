import Foundation

// The message-information sheet's strings — Android's keys and translations (dev-v6
// `values*/strings.xml` at fd4ae7b16), imported with `scripts/import-android-strings.py`.
// A file of its own so the satellites' parallel branches do not collide.

extension CometChatStrings {
    /// The sheet's title — `cometchat_message_info` (Compose `CometChatMessageInformation.kt:95`;
    /// v5's `MESSAGE_INFO`).
    public static var messageInfo: String { s("cometchat_message_info", "Message Info") }
    /// The one-to-one block's first title and a group row's first line — `cometchat_read`
    /// (Compose `ReceiptListItem.kt:79`; v5's `READ`).
    public static var read: String { s("cometchat_read", "Read") }
    /// The second — `cometchat_deliver` (Compose `ReceiptListItem.kt:92`; v5's `DELIVERED`).
    public static var delivered: String { s("cometchat_deliver", "Delivered") }
}
