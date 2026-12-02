import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif
import CometChatCore

/// **The connected thread header** — Compose's `CometChatThreadHeader`
/// (`threadheader/ui/CometChatThreadHeader.kt:140-168` at fd4ae7b16), with v5's look.
///
/// Owns a ``CometChatThreadHeaderStore`` (or is given one), hands it the parent, keeps it listening
/// while the header is on screen, and renders the pure `CometChatUI.CometChatThreadHeader` with the
/// store's state. All appearance lives in the pure layer.
///
/// ```swift
/// VStack(spacing: 0) {
///     CometChatThreadHeader(parentMessage: parent)
///     CometChatMessageList(user: user, parentMessage: parent)
/// }
/// ```
///
/// - The count follows every reply to the parent — anyone's, yours from any device, every message
///   kind; a deleted reply stays counted (the count is v5's).
/// - The parent re-renders on its edits, deletion, receipts and pin / save changes.
/// - The bell follows the thread through ``CometChatThreadSubscription``; its outcome is a toast,
///   and `onSubscriptionToggle` hears the new state after the server accepts it. A bell elsewhere —
///   a screen's top bar — is the host's, built over ``CometChatThreadSubscription``; hide this one
///   with `hideThreadSubscription` so the two never both show.
public struct CometChatThreadHeader: View {

    @State private var store: CometChatThreadHeaderStore

    /// A seam for tests: called once `.task` has applied the view's parameters to the store, so a test
    /// awaits it instead of a clock. Internal, never part of the API.
    var onParametersApplied: (() -> Void)?
    func parametersApplied(_ perform: @escaping () -> Void) -> Self {
        var copy = self
        copy.onParametersApplied = perform
        return copy
    }

    let parentMessage: BaseMessage
    let style: CometChatThreadHeaderStyle
    let hideReactions: Bool
    let hideAvatar: Bool
    let hideReceipts: Bool
    let hideReplyCount: Bool
    let hideReplyCountBar: Bool
    let hideThreadSubscription: Bool
    let isSubscribed: Bool?
    let onSubscriptionToggle: ((Bool) -> Void)?
    let threadSubscriptionView: (() -> AnyView)?
    let maxHeight: CGFloat?
    let alignment: MessageListAlignment
    let textFormatters: [any CometChatTextFormatter]?
    let timeFormat: String?
    let dateTimeFormatter: (any CometChatDateTimeFormatter)?
    let imageSource: any ImageSource
    let bubbleFactories: [any BubbleFactory]
    let leftBubbleMargin: EdgeInsets
    let rightBubbleMargin: EdgeInsets
    let messageBubbleView: ((ChatMessage) -> AnyView)?
    let replyCountView: ((Int) -> AnyView)?
    /// The logged-in user's uid — tests replace it.
    var loggedInUserUID: () -> String? = { CometChat.getLoggedInUser()?.uid }

    /// Compose's parameters, less `modifier`, plus `dateTimeFormatter` (the list pairs it with
    /// `timeFormat`).
    ///
    /// - Parameters:
    ///   - parentMessage: the thread's root. A new object re-seeds the count and the bell.
    ///   - store: inject one to share it or supply a subclass — Compose's `viewModel`.
    ///   - hideReactions: hides the parent's reactions and ignores reaction events.
    ///   - hideAvatar: hides a group parent's avatar.
    ///   - hideReplyCount: hides the count's text; the bar and the bell stay.
    ///   - hideReplyCountBar: hides the bar and the bell.
    ///   - hideThreadSubscription: hides the bell.
    ///   - isSubscribed: the bell's state instead of the parent's flag, until the thread's next event.
    ///   - onSubscriptionToggle: the server accepted a toggle; the new state.
    ///   - threadSubscriptionView: replaces the bell where the bell would show.
    ///   - maxHeight: the strip's cap — 250 pt; `nil` is uncapped.
    ///   - textFormatters: the parent's text formatters; `nil` is one mentions formatter.
    ///   - timeFormat, dateTimeFormatter: the parent's time.
    ///   - imageSource: loads the parent's avatar and media; defaults to the Kit's shared cached loader.
    ///   - bubbleFactories: draw the parent with your own bubble for its kind.
    ///   - leftBubbleMargin, rightBubbleMargin: extra space around an incoming / outgoing parent.
    ///   - messageBubbleView: replaces the parent's bubble.
    ///   - replyCountView: replaces the count's text, handed the count.
    public init(
        parentMessage: BaseMessage,
        store: CometChatThreadHeaderStore? = nil,
        style: CometChatThreadHeaderStyle = CometChatThreadHeaderStyle(),
        hideReactions: Bool = false,
        hideAvatar: Bool = false,
        hideReceipts: Bool = false,
        hideReplyCount: Bool = false,
        hideReplyCountBar: Bool = false,
        hideThreadSubscription: Bool = false,
        isSubscribed: Bool? = nil,
        onSubscriptionToggle: ((Bool) -> Void)? = nil,
        threadSubscriptionView: (() -> AnyView)? = nil,
        maxHeight: CGFloat? = 250,
        alignment: MessageListAlignment = .standard,
        textFormatters: [any CometChatTextFormatter]? = nil,
        timeFormat: String? = nil,
        dateTimeFormatter: (any CometChatDateTimeFormatter)? = nil,
        imageSource: any ImageSource = CometChatSharedImageSource(),
        bubbleFactories: [any BubbleFactory] = [],
        leftBubbleMargin: EdgeInsets = EdgeInsets(),
        rightBubbleMargin: EdgeInsets = EdgeInsets(),
        messageBubbleView: ((ChatMessage) -> AnyView)? = nil,
        replyCountView: ((Int) -> AnyView)? = nil
    ) {
        // Nothing starts here: `State(wrappedValue:)` keeps only the first initialiser's store, and
        // the store is fed and started in `.task` (traps.md).
        _store = State(wrappedValue: store ?? CometChatThreadHeaderStore())
        self.parentMessage = parentMessage
        self.style = style
        self.hideReactions = hideReactions
        self.hideAvatar = hideAvatar
        self.hideReceipts = hideReceipts
        self.hideReplyCount = hideReplyCount
        self.hideReplyCountBar = hideReplyCountBar
        self.hideThreadSubscription = hideThreadSubscription
        self.isSubscribed = isSubscribed
        self.onSubscriptionToggle = onSubscriptionToggle
        self.threadSubscriptionView = threadSubscriptionView
        self.maxHeight = maxHeight
        self.alignment = alignment
        self.textFormatters = textFormatters
        self.timeFormat = timeFormat
        self.dateTimeFormatter = dateTimeFormatter
        self.imageSource = imageSource
        self.bubbleFactories = bubbleFactories
        self.leftBubbleMargin = leftBubbleMargin
        self.rightBubbleMargin = rightBubbleMargin
        self.messageBubbleView = messageBubbleView
        self.replyCountView = replyCountView
    }

    public var body: some View {
        // Compose's `onSubscriptionToggle` is read at the tap; the store's is replaced every composition.
        store.onSubscriptionToggle = onSubscriptionToggle
        return pure(loggedInUserUID())
            .cometChatImageSource(imageSource)
            .cometChatToast(Binding(get: { store.toast }, set: { if $0 == nil { store.clearToast() } }))
            // Compose `:184-186`, `:203-205`, `:453-455` — the formatters, the parent (keyed on the object
            // alone), the bell's seed and the reaction flag, in that order.
            .task(id: FeedKey(parent: ObjectIdentifier(parentMessage), isSubscribed: isSubscribed,
                              hideReactions: hideReactions, formatterIDs: textFormatters?.map { ObjectIdentifier($0) })) {
                feed()
                onParametersApplied?()
            }
            // Compose `:212-218` — listening while on screen.
            .task(id: ObjectIdentifier(store)) {
                store.addListener()
                store.addLocalEventListeners()
            }
            .onDisappear { store.removeListener() }
    }

    /// The store fed from the parameters: the formatters, the parent when it is a new object, the
    /// bell's seed (`isSubscribed`, else the parent's flag) and the reaction flag.
    func feed() {
        // Only formatters the view was given: an injected store keeps its own chain.
        if let textFormatters,
           store.textFormatters.map({ $0.map(ObjectIdentifier.init) }) != textFormatters.map(ObjectIdentifier.init) {
            store.textFormatters = textFormatters
        }
        if store.parent !== parentMessage { store.setParentMessage(parentMessage) }
        store.seedSubscription(isSubscribed ?? parentMessage.threadSubscribed)
        store.hideReaction = hideReactions
    }

    /// The pure strip over the store's state, every other parameter forwarded unchanged.
    func pure(_ uid: String?) -> CometChatUI.CometChatThreadHeader {
        let store = store
        return CometChatUI.CometChatThreadHeader(
            state: store.state, currentUserID: uid, style: style, hideReactions: hideReactions,
            hideAvatar: hideAvatar, hideReceipts: hideReceipts, hideReplyCount: hideReplyCount,
            hideReplyCountBar: hideReplyCountBar, hideThreadSubscription: hideThreadSubscription,
            maxHeight: maxHeight, alignment: alignment, timeFormat: timeFormat, dateTimeFormatter: dateTimeFormatter,
            bubbleFactories: bubbleFactories, leftBubbleMargin: leftBubbleMargin, rightBubbleMargin: rightBubbleMargin,
            messageBubbleView: messageBubbleView, replyCountView: replyCountView,
            threadSubscriptionView: threadSubscriptionView,
            onSubscriptionToggle: { store.toggleThreadSubscription() })
    }

    /// The store the header renders — for tests.
    var currentStore: CometChatThreadHeaderStore { store }

    struct FeedKey: Equatable {
        let parent: ObjectIdentifier
        let isSubscribed: Bool?
        let hideReactions: Bool
        let formatterIDs: [ObjectIdentifier]?
    }
}
