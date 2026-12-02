import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif

/// **The connected message header** — the component an integrator uses.
///
/// Owns a `MessageHeaderStore` (presence, typing, membership, the Kit bus) and
/// renders the pure `CometChatUI.CometChatMessageHeader` with the result. All
/// appearance lives in the pure layer; nothing is duplicated here.
///
/// ```swift
/// CometChatMessageHeader(user: user, onBack: { dismiss() })
/// ```
///
/// Behaviour is Android **Compose**'s (`CometChatMessageHeader.kt:94-131` on
/// dev-v6), parameter for parameter: every pure parameter is forwarded, plus the
/// subject, the store and the callbacks that speak SDK types.
public struct CometChatMessageHeader: View {

    @State private var store: MessageHeaderStore

    // Data
    private let user: CometChatSDK.User?
    private let group: CometChatSDK.Group?
    // Style
    private let style: CometChatMessageHeaderStyle
    // Visibility — Compose's defaults
    private let hideBackIcon: Bool
    private let hideUserStatus: Bool
    private let hideGroupStatus: Bool
    private let hideVideoCallButton: Bool
    private let hideVoiceCallButton: Bool
    private let hideNewChatButton: Bool
    private let hideChatHistoryButton: Bool
    private let hideMenuIcon: Bool
    // Options
    private let options: [MenuOption]?
    private let onOptionSelected: ((MenuOption) -> Void)?
    /// The built-in Pinned Messages entry (plans/ios-uikit-v6-pinnedmessages, ruling D5).
    private let showPinnedMessagesOption: Bool
    private let onPinnedMessagesClick: (() -> Void)?
    // Slots
    private let leadingView: MessageHeaderSlot?
    private let titleView: MessageHeaderSlot?
    private let subtitleView: MessageHeaderSlot?
    private let trailingView: MessageHeaderSlot?
    private let auxiliaryView: MessageHeaderSlot?
    private let itemView: MessageHeaderSlot?
    // Formatters
    private let lastSeenTextFormatter: ((ChatUser) -> String)?
    private let dateTimeFormatter: (any CometChatDateTimeFormatter)?
    private let imageSource: any ImageSource
    // Callbacks
    private let onBack: (() -> Void)?
    private let onError: ((CometChatError) -> Void)?
    private let onNewChatClick: (() -> Void)?
    private let onChatHistoryClick: (() -> Void)?
    private let onVideoCallClick: ((CometChatSDK.User?, CometChatSDK.Group?) -> Void)?
    private let onVoiceCallClick: ((CometChatSDK.User?, CometChatSDK.Group?) -> Void)?
    /// The call buttons' look: 44pt-wide buttons on the trailing pill's grid. Not public: the
    /// call log details screen boxes its header's buttons as v5 does there (WS-07 CLD-3). The
    /// style's four call-icon properties are laid over it either way (ENG-57382 §6).
    var callButtonsStyle = CometChatCallButtonsStyle.messageHeaderPill

    /// - Parameters:
    ///   - user: the 1:1 subject. Android: `user`.
    ///   - group: the group subject. Android: `group`.
    ///   - store: inject one to seed state or share it. Android's
    ///     `messageHeaderViewModel`. When supplied, `user` and `group` still
    ///     replace its subject when they change.
    ///   - imageSource: loads the avatar; defaults to the Kit's shared cached loader.
    public init(
        user: CometChatSDK.User? = nil,
        group: CometChatSDK.Group? = nil,
        store: MessageHeaderStore? = nil,
        style: CometChatMessageHeaderStyle = .init(),
        hideBackIcon: Bool = false,
        hideUserStatus: Bool = false,
        hideGroupStatus: Bool = false,
        hideVideoCallButton: Bool = true,
        hideVoiceCallButton: Bool = true,
        hideNewChatButton: Bool = true,
        hideChatHistoryButton: Bool = true,
        hideMenuIcon: Bool = true,
        options: [MenuOption]? = nil,
        onOptionSelected: ((MenuOption) -> Void)? = nil,
        leadingView: MessageHeaderSlot? = nil,
        titleView: MessageHeaderSlot? = nil,
        subtitleView: MessageHeaderSlot? = nil,
        trailingView: MessageHeaderSlot? = nil,
        auxiliaryView: MessageHeaderSlot? = nil,
        itemView: MessageHeaderSlot? = nil,
        lastSeenTextFormatter: ((ChatUser) -> String)? = nil,
        dateTimeFormatter: (any CometChatDateTimeFormatter)? = nil,
        imageSource: any ImageSource = CometChatSharedImageSource(),
        onBack: (() -> Void)? = nil,
        onError: ((CometChatError) -> Void)? = nil,
        onNewChatClick: (() -> Void)? = nil,
        onChatHistoryClick: (() -> Void)? = nil,
        onVideoCallClick: ((CometChatSDK.User?, CometChatSDK.Group?) -> Void)? = nil,
        onVoiceCallClick: ((CometChatSDK.User?, CometChatSDK.Group?) -> Void)? = nil,
        showPinnedMessagesOption: Bool = false,
        onPinnedMessagesClick: (() -> Void)? = nil
    ) {
        _store = State(wrappedValue: store ?? Self.makeStore(user: user, group: group))
        // Callbacks go to the store in `body`'s `.task`, not here:
        // `State(wrappedValue:)` keeps only the FIRST init's store.
        self.user = user; self.group = group
        self.style = style
        self.hideBackIcon = hideBackIcon; self.hideUserStatus = hideUserStatus
        self.hideGroupStatus = hideGroupStatus
        self.hideVideoCallButton = hideVideoCallButton; self.hideVoiceCallButton = hideVoiceCallButton
        self.hideNewChatButton = hideNewChatButton; self.hideChatHistoryButton = hideChatHistoryButton
        self.hideMenuIcon = hideMenuIcon
        self.options = options; self.onOptionSelected = onOptionSelected
        self.leadingView = leadingView; self.titleView = titleView; self.subtitleView = subtitleView
        self.trailingView = trailingView; self.auxiliaryView = auxiliaryView; self.itemView = itemView
        self.lastSeenTextFormatter = lastSeenTextFormatter; self.dateTimeFormatter = dateTimeFormatter
        self.imageSource = imageSource
        self.onBack = onBack; self.onError = onError
        self.onNewChatClick = onNewChatClick; self.onChatHistoryClick = onChatHistoryClick
        self.onVideoCallClick = onVideoCallClick; self.onVoiceCallClick = onVoiceCallClick
        self.showPinnedMessagesOption = showPinnedMessagesOption; self.onPinnedMessagesClick = onPinnedMessagesClick
    }

    /// The Kotlin View toolkit's Pinned Messages entry (`CometChatMessageHeader.kt:559-596`), which
    /// the UIKit header already carries: `showPinnedMessagesOption` shows the ⋯ even when pinning is
    /// off for the app; the entry itself is listed first, and only while pinning is on. Compose has
    /// no such entry, and the SwiftUI header dropped it under strict Compose parity (2026-09-24);
    /// it is back by ruling D5 of plans/ios-uikit-v6-pinnedmessages (2026-10-16), Ashfaq to confirm.
    static let pinnedMessagesOptionID = "cometchat.messageHeader.pinnedMessages"

    var menuOptions: [MenuOption]? {
        guard showPinnedMessagesOption, CometChatSession.isPinMessageEnabled() else { return options }
        let pinned = MenuOption(id: Self.pinnedMessagesOptionID, title: CometChatStrings.pinnedMessages,
                                systemImage: "pin")
        return [pinned] + (options ?? [])
    }

    /// Compose renders an empty header when given neither a user nor a group; an
    /// inert store with an empty subject does the same.
    private static func makeStore(user: CometChatSDK.User?, group: CometChatSDK.Group?) -> MessageHeaderStore {
        if let user { return MessageHeaderStore(user: user) }
        if let group { return MessageHeaderStore(group: group) }
        return MessageHeaderStore(seeded: MessageHeaderState(subject: .user(ChatUser(id: "", name: ""))))
    }

    public var body: some View {
        CometChatUI.CometChatMessageHeader(
            state: store.state,
            style: style,
            hideBackIcon: hideBackIcon,
            hideUserStatus: hideUserStatus,
            hideGroupStatus: hideGroupStatus,
            hideVideoCallButton: hideVideoCallButton,
            hideVoiceCallButton: hideVoiceCallButton,
            hideNewChatButton: hideNewChatButton,
            hideChatHistoryButton: hideChatHistoryButton,
            hideMenuIcon: hideMenuIcon && !showPinnedMessagesOption,
            options: menuOptions,
            onOptionSelected: { option in
                if option.id == Self.pinnedMessagesOptionID { onPinnedMessagesClick?() } else { onOptionSelected?(option) }
            },
            leadingView: leadingView,
            titleView: titleView,
            subtitleView: subtitleView,
            trailingView: trailingView,
            auxiliaryView: auxiliaryView,
            itemView: itemView,
            lastSeenTextFormatter: lastSeenTextFormatter,
            dateTimeFormatter: dateTimeFormatter,
            onBack: onBack,
            onNewChatClick: onNewChatClick,
            onChatHistoryClick: onChatHistoryClick,
            callButtons: callButtons
        )
        .cometChatImageSource(imageSource)
        .task {
            if let onError { store.onError = onError }   // an injected store keeps its own
            // Compose's `LaunchedEffect(user)` / `(group)`: an injected store takes
            // the subject it is given.
            if let user, user.uid != store.state.user?.id { store.setUser(user) }
            if let group, group.guid != store.state.group?.id { store.setGroup(group) }
            store.start()
        }
        // A new subject goes to the store; typing is not cleared, as Compose.
        .onChange(of: user?.uid) { _, _ in if let user { store.setUser(user) } }
        .onChange(of: group?.guid) { _, _ in if let group { store.setGroup(group) } }
    }

    // MARK: - Call buttons (plan D6)

    /// Handed to the pure header only when Compose's calling check holds **and**
    /// something can show the call (deviation 1). The pure header applies the flags
    /// and the agentic override itself.
    var callButtons: ((Bool, Bool) -> AnyView)? {
        let hostTakesCall = onVoiceCallClick != nil || onVideoCallClick != nil
        guard CallingAvailability.isCallingEnabled,
              CallingAvailability.isCallScreenAvailable || hostTakesCall else { return nil }
        return { showVoice, showVideo in
            // Compose builds the connected buttons and forwards exactly the two
            // click callbacks and onError (`:506-517`).
            AnyView(CometChatSwiftUI.CometChatCallButtons(
                style: style.applyingCallIcons(to: callButtonsStyle),
                user: store.sdkUser, group: store.sdkGroup,
                hideVoiceCallButton: !showVoice, hideVideoCallButton: !showVideo,
                onVoiceCallClick: onVoiceCallClick, onVideoCallClick: onVideoCallClick,
                onError: onError))
        }
    }
}
