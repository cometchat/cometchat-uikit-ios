import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif
import CometChatCore

/// **Message information, connected** — Compose's `CometChatMessageInformation`
/// (`messageinformation/ui/CometChatMessageInformation.kt:90-102` at fd4ae7b16), the Kotlin View
/// toolkit's behaviour where the two differ.
///
/// Owns a ``CometChatMessageInformationStore`` (or is given one) and renders the pure
/// `CometChatUI.CometChatMessageInformation` with its state; all appearance is the pure layer's.
///
/// ```swift
/// .sheet(item: $inspected) { message in
///     CometChatMessageInformation(message: message, onError: { print($0) })
/// }
/// ```
///
/// - A one-to-one message's receipt is synthesised from the message at once — the first frame is
///   the receipts, not a shimmer (Compose's `remember(message)`, CMI `:111-119`). A group
///   message's receipts are fetched (`getMessageReceipts`).
/// - While the sheet is shown, the store's own receipt listener merges delivered / read stamps:
///   a new member at the top, a known member's row updated. Appearing registers a listener
///   (the store's `init` made the first — MI3); disappearing removes the last.
/// - `textFormatters` `nil` means one mentions formatter, so a mention in the bubble reads as a
///   name (Compose `:133-135`; batch plan §6.1 A10).
/// - `onError` fires for every error, including one a reused store already holds when the sheet
///   appears (Compose's `LaunchedEffect(exception)` over a field that is never cleared — MI7).
public struct CometChatMessageInformation: View {

    @State private var store: CometChatMessageInformationStore

    let message: BaseMessage
    let style: CometChatMessageInformationStyle
    let toolBarTitleText: String?
    let hideToolBar: Bool
    let bubbleFactories: [any BubbleFactory]
    let textFormatters: [any CometChatTextFormatter]?
    let imageSource: any ImageSource
    let bubbleView: ((BaseMessage) -> AnyView)?
    let onDismiss: (() -> Void)?
    let onError: ((CometChatError) -> Void)?
    /// The logged-in user's uid — tests replace it.
    var loggedInUserUID: () -> String? = { CometChat.getLoggedInUser()?.uid }

    /// Compose's 11 parameters, less `modifier`.
    ///
    /// - Parameters:
    ///   - message: the inspected message — one of mine.
    ///   - store: Compose's `viewModel`; inject one to share, seed or subclass it. By default the
    ///     sheet makes its own for `message`.
    ///   - style: the sheet's appearance.
    ///   - toolBarTitleText: replaces "Message Info".
    ///   - hideToolBar: hides the navigation bar and its title.
    ///   - bubbleFactories: the bubble's renderers, ahead of the built-ins.
    ///   - textFormatters: format the bubble's text; `nil` is one mentions formatter.
    ///   - imageSource: loads the bubble's avatar and media; defaults to the Kit's shared cached loader.
    ///   - bubbleView: replaces the bubble inside its container.
    ///   - onDismiss: the presented sheet went away.
    ///   - onError: the receipts could not be fetched.
    public init(
        message: BaseMessage,
        store: CometChatMessageInformationStore? = nil,
        style: CometChatMessageInformationStyle = .init(),
        toolBarTitleText: String? = nil,
        hideToolBar: Bool = false,
        bubbleFactories: [any BubbleFactory] = [],
        textFormatters: [any CometChatTextFormatter]? = nil,
        imageSource: any ImageSource = CometChatSharedImageSource(),
        bubbleView: ((BaseMessage) -> AnyView)? = nil,
        onDismiss: (() -> Void)? = nil,
        onError: ((CometChatError) -> Void)? = nil
    ) {
        // `State(wrappedValue:)` keeps only the first initialiser's store, so the synthesis it
        // runs here is a value the kept instance holds; the closures are applied in `body`.
        _store = State(wrappedValue: store ?? Self.makeStore(for: message))
        self.message = message
        self.style = style
        self.toolBarTitleText = toolBarTitleText
        self.hideToolBar = hideToolBar
        self.bubbleFactories = bubbleFactories
        self.textFormatters = textFormatters
        self.imageSource = imageSource
        self.bubbleView = bubbleView
        self.onDismiss = onDismiss
        self.onError = onError
    }

    public var body: some View {
        let uid = loggedInUserUID()
        pure(uid)
            .environment(\.cometChatLoggedInUserID, uid)
            .cometChatImageSource(imageSource)
            .task(id: message.id) { Self.start(store, with: message) }
            .onDisappear { store.removeListener() }
            // CMI `:143-147`: every exception, a stale one included when the sheet appears (MI7).
            .onChange(of: store.exception, initial: true) { _, exception in
                Self.report(exception, to: onError)
            }
    }

    /// The pure sheet over the store's state, every pure parameter forwarded.
    func pure(_ uid: String?) -> CometChatUI.CometChatMessageInformation {
        let raw = message
        return CometChatUI.CometChatMessageInformation(
            uiState: store.uiState, conversationKind: store.conversationKind,
            message: chatMessage(currentUserUID: uid), receipts: store.receipts, style: style,
            toolBarTitleText: toolBarTitleText, hideToolBar: hideToolBar, bubbleFactories: bubbleFactories,
            bubbleView: bubbleView.map { slot in { _ in slot(raw) } }, onDismiss: onDismiss)
    }

    /// The message as the list maps its rows, with the effective formatters — one mentions
    /// formatter when none are given.
    func chatMessage(currentUserUID: String?) -> ChatMessage {
        let (formatters, mentionAllID) = effectiveFormatters
        return MessageMapper.bubbleMessage(message, currentUserUID: currentUserUID, formatters: formatters,
                                           mentionAllID: mentionAllID)
    }

    /// The given formatters, or one mentions formatter — Compose's default (CMI `:133-135`).
    var effectiveFormatters: (formatters: [any CometChatTextFormatter], mentionAllID: String?) {
        CometChatMessageBubble.effectiveFormatters(textFormatters)
    }

    // MARK: - Lifecycle

    /// A store made for `message`: its `init` registers the first listener (MI3), and the message is
    /// set at once — the 1-1 receipt is synthesised before the first frame; a group fetch starts.
    static func makeStore(for message: BaseMessage) -> CometChatMessageInformationStore {
        let store = CometChatMessageInformationStore()
        store.setMessage(message)
        return store
    }

    /// On appear: an injected store is given this message unless it already holds it; then the
    /// second listener registration (Compose's `DisposableEffect`, CMI `:150-155`; MI3).
    static func start(_ store: CometChatMessageInformationStore, with message: BaseMessage) {
        if store.message !== message { store.setMessage(message) }
        store.addListener()
    }

    static func report(_ exception: CometChatError?, to onError: ((CometChatError) -> Void)?) {
        if let exception { onError?(exception) }
    }
}
