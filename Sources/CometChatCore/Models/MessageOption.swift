import Foundation

// One entry of the long-press option menu (plan D11, state 41) — Android's
// `CometChatMessageOption` (`chatuikit-core/…/domain/model/CometChatMessageOption.kt`) as a value.
//
// Its own type, not the conversations' `MenuOption` (`Models/Conversation.swift:224`): Android's
// option also carries a title colour, an icon tint, a background colour and a click handler, and
// its icon is artwork, not only an SF Symbol name (CometChatCore.md §1).

/// An option's id — Android's `UIKitConstants.MessageOption` strings (`UIKitConstants.kt:557-578`),
/// so an integrator's `onMessageOptionClick` switch reads the same on both platforms. An
/// integrator's own option takes any other string.
public struct MessageOptionID: RawRepresentable, Hashable, Sendable, ExpressibleByStringLiteral,
                               CustomStringConvertible {
    public let rawValue: String
    public init(rawValue: String) { self.rawValue = rawValue }
    public init(_ rawValue: String) { self.rawValue = rawValue }
    public init(stringLiteral value: String) { self.rawValue = value }
    public var description: String { rawValue }

    public static let edit: MessageOptionID = "edit"
    public static let delete: MessageOptionID = "delete"
    public static let reply: MessageOptionID = "reply"
    public static let forward: MessageOptionID = "forward"
    public static let replyPrivately: MessageOptionID = "reply_privately"
    public static let messagePrivately: MessageOptionID = "message_privately"
    public static let copy: MessageOptionID = "copy"
    public static let translate: MessageOptionID = "translate"
    public static let messageInformation: MessageOptionID = "message_information"
    public static let share: MessageOptionID = "share"
    public static let replyInThread: MessageOptionID = "reply_in_thread"
    /// No built-in list uses it; `hideReplyOption` hides it with `reply` (android-bugs.md L27).
    public static let replyToMessage: MessageOptionID = "reply_to_message"
    public static let report: MessageOptionID = "report"
    public static let markAsUnread: MessageOptionID = "mark_as_unread"
    /// No built-in list uses it; `hideMessageReactionOption` hides it and the quick reactions.
    public static let react: MessageOptionID = "react"
    public static let threadSubscription: MessageOptionID = "thread_subscription"
    public static let pin: MessageOptionID = "pin"
    public static let unpin: MessageOptionID = "unpin"
    public static let save: MessageOptionID = "save"
    public static let unsave: MessageOptionID = "unsave"

    /// The menu's navigation rows — never a real option, never passed to `onMessageOptionClick`
    /// (`MessageOptionsPaginator.kt:28-31`). `more` is the row that expands the options past the
    /// first six in place (`MessageOptionsPaginator.split(_:)`) and, as that group's header,
    /// collapses them again. `back` belongs to the paged shape only
    /// (`MessageOptionsPaginator.paginate(_:maxVisible:)`): the Kit's own menus no longer show it.
    public static let more: MessageOptionID = "cometchat_option_more"
    public static let back: MessageOptionID = "cometchat_option_back"
}

/// An option's glyph: an SF Symbol, or an image from the Kit's catalog.
public enum MessageOptionIcon: Hashable, Sendable {
    case system(String)
    case asset(CometChatAsset)
}

/// One option in the long-press menu.
///
/// Colours are values, as Android's `@ColorInt`s are: `nil` takes the menu's default — and on
/// Delete the theme's error colour (Compose `CometChatMessageList.kt:913-918`).
public struct MessageOption: Identifiable, Equatable, Sendable {
    public let id: MessageOptionID
    public let title: String
    public let icon: MessageOptionIcon?
    public let titleColor: CometChatPalette.RGBA?
    public let iconTintColor: CometChatPalette.RGBA?
    /// Carried for the UIKit toolkit; Compose's option row never reads it
    /// (`CometChatMessagePopupMenu.kt:652-653`), so the SwiftUI menu does not either.
    public let backgroundColor: CometChatPalette.RGBA?
    /// Runs **instead of** the list's handling: an option with its own handler never reaches
    /// `onMessageOptionClick` (Compose `CometChatMessageList.kt:2322-2327`).
    public let onClick: (@MainActor @Sendable () -> Void)?

    public init(id: MessageOptionID, title: String, icon: MessageOptionIcon? = nil,
                titleColor: CometChatPalette.RGBA? = nil, iconTintColor: CometChatPalette.RGBA? = nil,
                backgroundColor: CometChatPalette.RGBA? = nil,
                onClick: (@MainActor @Sendable () -> Void)? = nil) {
        self.id = id; self.title = title; self.icon = icon
        self.titleColor = titleColor; self.iconTintColor = iconTintColor
        self.backgroundColor = backgroundColor; self.onClick = onClick
    }

    /// Everything but the handler, which has no identity to compare.
    public static func == (a: MessageOption, b: MessageOption) -> Bool {
        a.id == b.id && a.title == b.title && a.icon == b.icon && a.titleColor == b.titleColor
            && a.iconTintColor == b.iconTintColor && a.backgroundColor == b.backgroundColor
            && (a.onClick == nil) == (b.onClick == nil)
    }
}
