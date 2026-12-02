import Foundation
import CometChatSDK

// The flag-message dialog's value types (report/CometChatCore.md §1). The SDK owns the names
// `FlagReason` and `FlagDetail` (`CometChatSDK.swiftinterface:242-250`, `:2018-2028`), so the
// Kit's values are `FlagReasonItem` and `FlagMessageDetail`, as `ChatUser` sits beside `User`.
//
// The submit's state is the list's `MessageFlagState` (`MessageListStore.swift`), reused, not
// redeclared: it is what lets the pure dialog take one `flagState` whichever store is behind it.

/// One reason a message can be reported for — a value copy of the SDK's `FlagReason`, so the
/// pure layer can hold it and the Storybook can build one with no session.
///
/// `id` is the identity and an empty id is legal: the server can send one, and Android renders
/// it as an empty chip (android-bugs.md K-9).
public struct FlagReasonItem: Identifiable, Hashable, Sendable {
    /// The server's id — `spam`, `sexual`, `harassment` or one of the app's own.
    public let id: String
    /// The server's name — the chip's text when neither the localisation map nor the built-in
    /// table knows the id (android-bugs.md B-6: never the id).
    public let name: String
    /// The server's description. Carried; rendered by nothing, as on Android.
    public let description: String
    /// When the reason was created.
    public let createdAt: Date
    /// When the reason was last updated.
    public let updatedAt: Date

    /// Creates a reason. Only `id` and `name` are drawn.
    public init(id: String, name: String, description: String = "",
                createdAt: Date = .distantPast, updatedAt: Date = .distantPast) {
        self.id = id
        self.name = name
        self.description = description
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// The SDK's reason as a value — `createdAt` / `updatedAt` are whole seconds.
    package init(_ reason: FlagReason) {
        self.init(id: reason.id, name: reason.name, description: reason.description,
                  createdAt: Date(timeIntervalSince1970: TimeInterval(reason.createdAt)),
                  updatedAt: Date(timeIntervalSince1970: TimeInterval(reason.updatedAt)))
    }
}

/// What the Report button hands out of the pure dialog: the message, the selected reason and
/// the remark. The connected layers build the SDK's `FlagDetail(messageId:reasonId:remark:)`
/// from it.
public struct FlagMessageDetail: Hashable, Sendable {
    /// The message being reported.
    public let messageID: Int
    /// The selected reason's id.
    public let reasonID: String
    /// The remark, verbatim — `""` when the field is hidden or empty.
    public let remark: String

    /// Creates a detail.
    public init(messageID: Int, reasonID: String, remark: String) {
        self.messageID = messageID
        self.reasonID = reasonID
        self.remark = remark
    }
}

/// The reasons fetch, as a state. Android has none — the Kotlin dialog shows at once and the
/// reasons land later (`CometChatMessageList.kt:4169-4182`). The enum exists so Kotlin's first
/// frame and the empty frame are two fixtures, and so a test can pin B-1: `.failed` renders
/// exactly as `.loaded` with no reasons — no spinner, no text, Report never enables.
public enum FlagMessageReasonsState: Equatable, Sendable {
    /// The dialog is open and `getFlagReasons` has not answered.
    case loading
    /// The fetch answered; the reasons may be empty.
    case loaded
    /// The fetch failed; there are no reasons. Carries the error for `onError` only — nothing
    /// renders it.
    case failed(CometChatError)
}
