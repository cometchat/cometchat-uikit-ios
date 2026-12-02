import Foundation

// The long-press menu's business rules (plan D5, D11; CometChatCore.md §6, §6.1) — Android's
// `MessageOptionsUtils` (`chatuikit-core/…/utils/MessageOptionsUtils.kt`, ff3d94b42) and the
// list's resolution steps (Compose `CometChatMessageList.kt:888-930`; VM `:876-885`), as pure
// functions over values. No SDK, no view: both toolkits call it, and the property suite (P10, P17)
// runs it directly.

/// Who is looking at a message, and where — the inputs `MessageOptionsUtils` reads off the SDK
/// (`getLoggedInUser`, the group's scope and owner, the thread view, and the three feature gates).
public struct MessageContext: Equatable, Sendable {
    /// A group member's scope, as the SDK reports it.
    public enum GroupScope: Hashable, Sendable, CaseIterable {
        case participant, moderator, admin
    }

    /// The logged-in user's uid. A message is mine when its sender's uid equals it.
    public var currentUserID: String?
    /// `true` in a group conversation (Android: `group != null`).
    public var isGroup: Bool
    /// The logged-in user's scope in the group; ignored in a 1:1 conversation.
    public var groupScope: GroupScope
    /// The logged-in user owns the group. An owner counts as admin whatever the SDK reports as
    /// their scope (`MessageOptionsUtils.kt:247-253`).
    public var isGroupOwner: Bool
    /// The list shows a thread's replies (Android: a parent message id `> 0`).
    public var isThreadView: Bool
    /// `CometChat.isPinMessageEnabled()` — the app's pin feature (`MessageOptionsUtils.kt:329`).
    public var isPinMessageEnabled: Bool
    /// `CometChat.isSaveMessageEnabled()` — the app's save feature (`MessageOptionsUtils.kt:338`).
    public var isSaveMessageEnabled: Bool
    /// `CometChatUIKit.isThreadSubscriptionEnabled()` — on unless the app opted out
    /// (`MessageOptionsUtils.kt:315`; `CometChatSession.isThreadSubscriptionEnabled()`).
    public var isThreadSubscriptionEnabled: Bool

    public init(currentUserID: String? = nil, isGroup: Bool = false, groupScope: GroupScope = .participant,
                isGroupOwner: Bool = false, isThreadView: Bool = false, isPinMessageEnabled: Bool = false,
                isSaveMessageEnabled: Bool = false, isThreadSubscriptionEnabled: Bool = true) {
        self.currentUserID = currentUserID; self.isGroup = isGroup; self.groupScope = groupScope
        self.isGroupOwner = isGroupOwner; self.isThreadView = isThreadView
        self.isPinMessageEnabled = isPinMessageEnabled; self.isSaveMessageEnabled = isSaveMessageEnabled
        self.isThreadSubscriptionEnabled = isThreadSubscriptionEnabled
    }

    /// Kotlin's `message.sender?.uid == loggedInUser?.uid` (`MessageOptionsUtils.kt:246`): with
    /// nobody logged in, nothing is mine.
    public func isMine(_ message: ChatMessage) -> Bool { message.sender.id == currentUserID }

    /// Admin, moderator or owner of the group; never in a 1:1 conversation
    /// (`MessageOptionsUtils.kt:249-253`).
    public var isGroupAdmin: Bool {
        isGroup && (groupScope == .admin || groupScope == .moderator || isGroupOwner)
    }
}

/// The behaviour hooks for the option menu, as a value (plan D5) — the same contract as
/// `ConversationsPolicy`: every hook defaulted, so `.init()` is the shipping behaviour and
/// overriding one never restates the others. Each default names the Android rule it reproduces.
///
/// Pin / Unpin, Save / Unsave and Thread subscription have no hook: the SDK's feature flags and
/// the thread-subscription switch are their gates, as on Android (CometChatCore.md §6.1).
public struct MessageOptionsPolicy: Sendable {

    /// Edit. Default: my own message, and a media message only with a caption
    /// (`MessageOptionsUtils.kt:349-357`).
    public var canEdit: @Sendable (ChatMessage, MessageContext) -> Bool
    /// Delete. Default: my own message, or I am a group admin, moderator or owner (`:358-361`).
    public var canDelete: @Sendable (ChatMessage, MessageContext) -> Bool
    /// Report. Default: not my message (`:362-365`).
    public var canReport: @Sendable (ChatMessage, MessageContext) -> Bool
    /// Message privately. Default: a group, and not my message (`:366-369`).
    public var canMessagePrivately: @Sendable (ChatMessage, MessageContext) -> Bool
    /// Info. Default: my own message (`:345-348`).
    public var canViewInfo: @Sendable (ChatMessage, MessageContext) -> Bool
    /// What a disapproved message keeps, in the kind's order. Default: Copy, Delete, Translate
    /// (`:229-243`).
    public var optionsForDisapproved: [MessageOptionID]

    public init(
        canEdit: @escaping @Sendable (ChatMessage, MessageContext) -> Bool = { m, c in
            c.isMine(m) && (!MessageOptionsPolicy.isMediaMessage(m) || !(m.text ?? "").isEmpty)
        },
        canDelete: @escaping @Sendable (ChatMessage, MessageContext) -> Bool = { m, c in
            c.isMine(m) || c.isGroupAdmin
        },
        canReport: @escaping @Sendable (ChatMessage, MessageContext) -> Bool = { m, c in !c.isMine(m) },
        canMessagePrivately: @escaping @Sendable (ChatMessage, MessageContext) -> Bool = { m, c in
            c.isGroup && !c.isMine(m)
        },
        canViewInfo: @escaping @Sendable (ChatMessage, MessageContext) -> Bool = { m, c in c.isMine(m) },
        optionsForDisapproved: [MessageOptionID] = [.copy, .delete, .translate]
    ) {
        self.canEdit = canEdit; self.canDelete = canDelete; self.canReport = canReport
        self.canMessagePrivately = canMessagePrivately; self.canViewInfo = canViewInfo
        self.optionsForDisapproved = optionsForDisapproved
    }

    /// Shipping behaviour.
    public static let `default` = MessageOptionsPolicy()

    // MARK: - Default lists (plan D11)

    /// Text: the main page, then the rest (`MessageOptionsUtils.kt:67-86`).
    static let textOptions: [MessageOptionID] = [
        .reply, .replyInThread, .threadSubscription, .copy, .edit, .delete,
        .share, .translate, .markAsUnread, .pin, .unpin, .save, .unsave, .messageInformation, .report,
        .messagePrivately,
    ]
    /// Image, video, audio and file: the text list without Copy and Translate (`:43-60`).
    static let mediaOptions: [MessageOptionID] = [
        .reply, .replyInThread, .threadSubscription, .edit, .delete,
        .share, .markAsUnread, .pin, .unpin, .save, .unsave, .messageInformation, .report, .messagePrivately,
    ]
    /// Card and custom — sticker, poll, collaborative and any unknown type (`:98-136`).
    static let customOptions: [MessageOptionID] = [
        .reply, .replyInThread, .threadSubscription, .delete,
        .markAsUnread, .pin, .unpin, .save, .unsave, .messageInformation, .report, .messagePrivately,
    ]
    /// Meeting: the custom list without Report (`:146-147`).
    static let meetingOptions: [MessageOptionID] = customOptions.filter { $0 != .report }
    /// An AI assistant's reply: Copy only (`:156-158`).
    static let agenticOptions: [MessageOptionID] = [.copy]

    /// A kind's default option ids, in order — Android's `getDefaultOptionIds` (`:168-183`): a
    /// meeting first, then the agentic and card categories, then `category_type`, and any other
    /// key falls to the custom list.
    ///
    /// A voice note is the SDK's `message` / `audio` — Android keys it `message_audio`; only this
    /// Kit's mapper splits it into its own kind (`MessageKind.voiceNote`), so it takes the media list.
    public static func defaultOptionIDs(for kind: MessageKind) -> [MessageOptionID] {
        let category = kind.category.lowercased(), type = kind.type.lowercased()
        if category == "custom" && type == "meeting" { return meetingOptions }
        if category == "agentic" { return agenticOptions }
        if category == "card" { return cardOptions }
        guard category == "message" else { return customOptions }
        switch type {
        case "text": return textOptions
        case "image", "video", "audio", "file", MessageKind.voiceNote.type: return mediaOptions
        default: return customOptions
        }
    }

    /// Card: the same ids as the custom list (`:98-113`).
    static let cardOptions: [MessageOptionID] = customOptions

    // MARK: - Eligibility

    /// Whether a long press opens the menu at all: not for an unsent message (`id == 0` or no
    /// `sentAt`) or a deleted one (Compose `CometChatMessageList.kt:899-901`).
    public static func isMenuEligible(_ message: ChatMessage) -> Bool {
        message.id != 0 && message.sentAt.timeIntervalSince1970 != 0 && !message.isDeleted
    }

    /// Thread subscription is not offered on `interactive`, `action` or `call` messages; an unknown
    /// category stays eligible (`MessageOptionsUtils.kt:440-464`).
    public static func isThreadSubscriptionEligible(category: String) -> Bool {
        !["interactive", "action", "call"].contains(category.lowercased())
    }

    /// Whether the menu shows the quick-reactions row: not for an interactive message, not with
    /// `hideMessageReactionOption`, not for a disapproved message (Compose
    /// `CometChatMessageList.kt:2293-2301`).
    public static func showsQuickReactions(for message: ChatMessage, hideMessageReactionOption: Bool) -> Bool {
        message.kind.category != "interactive" && !hideMessageReactionOption && !isDisapproved(message)
    }

    /// A text or media message the moderator disapproved — Android reads the status off
    /// `TextMessage` and `MediaMessage` only (`MessageOptionsUtils.kt:230-234`).
    public static func isDisapproved(_ message: ChatMessage) -> Bool {
        message.kind.category == "message" && message.moderation == .disapproved
    }

    /// Android's `is MediaMessage`: the SDK's image, video, audio and file messages.
    public static func isMediaMessage(_ message: ChatMessage) -> Bool {
        message.kind.category == "message"
            && ["image", "video", "audio", "file", MessageKind.voiceNote.type].contains(message.kind.type)
    }

    // MARK: - Resolution

    /// The kind's default options with the business rules applied — Android's
    /// `getDefaultMessageOptions` (`MessageOptionsUtils.kt:219-267`). A disapproved message keeps
    /// only ``optionsForDisapproved``; every other option is kept or dropped by its rule
    /// (`createMessageOption`, `:290-388`).
    ///
    /// - Parameter threadSubscribed: A fresher subscription state than the message's own — a
    ///   thread's parent is authoritative for its replies (`:213-215`). `nil` reads the message.
    public func defaultOptions(for message: ChatMessage, context: MessageContext,
                               threadSubscribed: Bool? = nil) -> [MessageOption] {
        var ids = Self.defaultOptionIDs(for: message.kind)
        if Self.isDisapproved(message) {
            let kept = Set(optionsForDisapproved)
            ids = ids.filter { kept.contains($0) }
        }
        return ids.compactMap { option($0, message, context, threadSubscribed: threadSubscribed) }
    }

    /// The menu for a long-pressed message — the list's four steps (Compose
    /// `CometChatMessageList.kt:903-921`, VM `:876-885`):
    ///
    /// 1. the defaults with the business rules (``defaultOptions(for:context:threadSubscribed:)``);
    /// 2. minus the hidden ids — the list's `hide…Option` flags;
    /// 3. the defaults' Delete, when it has no title colour, takes `destructiveColor` for its title
    ///    and its glyph — the theme's error colour, which only the view layer knows (`:912-920`);
    /// 4. `options`, when it answers non-nil, **replaces** the result whole: it is not filtered,
    ///    nor coloured;
    /// 5. otherwise `addOptions` is appended after the defaults, also unfiltered and uncoloured.
    public func resolve(_ message: ChatMessage, context: MessageContext,
                        hidden: Set<MessageOptionID> = [],
                        options: ((ChatMessage) -> [MessageOption]?)? = nil,
                        addOptions: ((ChatMessage) -> [MessageOption])? = nil,
                        threadSubscribed: Bool? = nil,
                        destructiveColor: CometChatPalette.RGBA? = nil) -> [MessageOption] {
        let defaults = defaultOptions(for: message, context: context, threadSubscribed: threadSubscribed)
            .filter { !hidden.contains($0.id) }
            .map { option in
                guard let destructiveColor, option.id == .delete, option.titleColor == nil else { return option }
                return MessageOption(id: option.id, title: option.title, icon: option.icon,
                                     titleColor: destructiveColor, iconTintColor: destructiveColor,
                                     backgroundColor: option.backgroundColor, onClick: option.onClick)
            }
        if let replacement = options?(message) { return replacement }
        return defaults + (addOptions?(message) ?? [])
    }

    /// One option if its rule keeps it, else `nil` (`MessageOptionsUtils.kt:290-388`).
    private func option(_ id: MessageOptionID, _ m: ChatMessage, _ c: MessageContext,
                        threadSubscribed: Bool?) -> MessageOption? {
        switch id {
        case .replyInThread:
            // Not in a thread view, and not on a reply (`:301-304`).
            guard !c.isThreadView, (m.parentMessageID ?? 0) == 0 else { return nil }
        case .threadSubscription:
            // 1:1 and group, mine and others', any reply count; off on the ineligible categories
            // and with the switch off (`:305-322`).
            guard Self.isThreadSubscriptionEligible(category: m.kind.category),
                  c.isThreadSubscriptionEnabled else { return nil }
            return Self.threadSubscriptionOption(subscribed: threadSubscribed ?? m.threadSubscribed)
        case .pin:
            guard c.isPinMessageEnabled, !Self.isPinSaveIneligible(m), !m.isPinned else { return nil }
        case .unpin:
            guard c.isPinMessageEnabled, !Self.isPinSaveIneligible(m), m.isPinned else { return nil }
        case .save:
            guard c.isSaveMessageEnabled, !Self.isPinSaveIneligible(m), !m.isSaved else { return nil }
        case .unsave:
            guard c.isSaveMessageEnabled, !Self.isPinSaveIneligible(m), m.isSaved else { return nil }
        case .messageInformation:
            guard canViewInfo(m, c) else { return nil }
        case .edit:
            guard canEdit(m, c) else { return nil }
        case .delete:
            guard canDelete(m, c) else { return nil }
        case .report:
            guard canReport(m, c) else { return nil }
        case .messagePrivately:
            guard canMessagePrivately(m, c) else { return nil }
        case .markAsUnread:
            // Not mine, and not in a thread view (`:382-385`).
            guard !c.isMine(m), !c.isThreadView else { return nil }
        case .reply, .replyToMessage:
            // Both ids build the one Reply option (`:370-372`).
            return Self.builtIn(.reply)
        case .share, .copy, .translate:
            break
        default:
            // Any other id in a default list would be Android's `else -> null` (`:386`).
            return nil
        }
        return Self.builtIn(id)
    }

    /// Pin and save are not offered on a deleted or unsent message (`:471-472`).
    static func isPinSaveIneligible(_ m: ChatMessage) -> Bool { m.isDeleted || m.id == 0 }

    // MARK: - The built-in options

    /// A built-in option with its title and v5's glyph (`AssetConstants.swift:13-31`). `nil` for an
    /// id that is not one of the built-ins.
    public static func builtIn(_ id: MessageOptionID) -> MessageOption? {
        let entry: (String, MessageOptionIcon)
        switch id {
        case .reply, .replyToMessage: entry = (CometChatStrings.optionReply, .system("arrowshape.turn.up.left"))
        case .replyInThread: entry = (CometChatStrings.optionReplyInThread, .system("arrow.turn.down.right"))
        case .threadSubscription: return threadSubscriptionOption(subscribed: false)
        case .copy: entry = (CometChatStrings.optionCopy, .system("doc.on.doc"))
        case .edit: entry = (CometChatStrings.optionEdit, .system("pencil"))
        case .delete: entry = (CometChatStrings.optionDelete, .system("trash"))
        case .share: entry = (CometChatStrings.optionShare, .system("square.and.arrow.up"))
        case .translate: entry = (CometChatStrings.optionTranslate, .asset(.translate))
        case .markAsUnread: entry = (CometChatStrings.optionMarkUnread, .system("message.badge"))
        case .pin: entry = (CometChatStrings.optionPin, .system("pin"))
        case .unpin: entry = (CometChatStrings.optionUnpin, .system("pin.slash"))
        case .save: entry = (CometChatStrings.optionSave, .system("bookmark"))
        case .unsave: entry = (CometChatStrings.optionUnsave, .system("bookmark.fill"))
        // v5 draws Info and Report with the same glyph (`AssetConstants.swift:13`, `:21`).
        case .messageInformation: entry = (CometChatStrings.optionInfo, .system("info.circle"))
        case .report: entry = (CometChatStrings.optionReport, .system("info.circle"))
        case .messagePrivately: entry = (CometChatStrings.optionMessagePrivately, .asset(.messagePrivately))
        // The menu's navigation rows: v5's "More" glyph (`AssetConstants.swift:29`), on the row that
        // expands the rest in place. "Back" is the paged shape's only (`MessageOptionsPaginator.paginate`):
        // v5 has none, so it takes Android's arrow (`CometChatMessagePopupMenu.kt:537`).
        case .more: entry = (CometChatStrings.optionMore, .system("ellipsis"))
        case .back: entry = (CometChatStrings.optionBack, .system("arrow.backward"))
        default: return nil
        }
        return MessageOption(id: id, title: entry.0, icon: entry.1)
    }

    /// The thread-subscription option: its title and glyph say what tapping does — subscribed →
    /// "Unsubscribe from thread" with the crossed bell; else "Subscribe to thread" with the bell
    /// (`MessageOptionsUtils.kt:417-433`; v5's bells, `AssetConstants.swift:30-31`). One id both
    /// ways (state 42).
    public static func threadSubscriptionOption(subscribed: Bool) -> MessageOption {
        MessageOption(id: .threadSubscription,
                      title: subscribed ? CometChatStrings.optionUnsubscribeFromThread
                                        : CometChatStrings.optionSubscribeToThread,
                      icon: .system(subscribed ? "bell.slash" : "bell"))
    }

    /// The `hide…Option` flags as the ids they hide — Compose's visibility map
    /// (`CometChatMessageList.kt:751-781`). `hideReplyOption` hides two ids (L27).
    public static func hiddenIDs(hideReplyInThreadOption: Bool = false, hideThreadSubscriptionOption: Bool = false,
                                 hideReplyOption: Bool = false, hideCopyMessageOption: Bool = false,
                                 hideEditMessageOption: Bool = false, hideDeleteMessageOption: Bool = false,
                                 hideShareMessageOption: Bool = false, hideMessagePrivatelyOption: Bool = false,
                                 hideMessageInfoOption: Bool = false, hideMarkAsUnreadOption: Bool = false,
                                 hideTranslateMessageOption: Bool = false, hideMessageReactionOption: Bool = false,
                                 hideFlagOption: Bool = false) -> Set<MessageOptionID> {
        var ids = Set<MessageOptionID>()
        if hideReplyInThreadOption { ids.insert(.replyInThread) }
        if hideThreadSubscriptionOption { ids.insert(.threadSubscription) }
        if hideReplyOption { ids.formUnion([.reply, .replyToMessage]) }
        if hideCopyMessageOption { ids.insert(.copy) }
        if hideEditMessageOption { ids.insert(.edit) }
        if hideDeleteMessageOption { ids.insert(.delete) }
        if hideTranslateMessageOption { ids.insert(.translate) }
        if hideShareMessageOption { ids.insert(.share) }
        if hideMessagePrivatelyOption { ids.insert(.messagePrivately) }
        if hideMessageInfoOption { ids.insert(.messageInformation) }
        if hideFlagOption { ids.insert(.report) }
        if hideMarkAsUnreadOption { ids.insert(.markAsUnread) }
        if hideMessageReactionOption { ids.insert(.react) }
        return ids
    }
}
