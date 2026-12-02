import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif

/// **A conversation's pinned messages, connected** — the component an integrator uses.
///
/// Owns a `PinnedMessagesStore` (the fetch, unpin, delete, copy, translate, and the pin, unpin and
/// delete events) and renders the pure `CometChatUI.CometChatPinnedMessages`. Behaviour is Android's
/// Kotlin View toolkit (`chatuikit-kotlin/…/pinnedmessages/`, ff3d94b42) with the rulings of
/// `plans/ios-uikit-v6-pinnedmessages/plan.md` §5; the look is iOS v5's.
///
/// ```swift
/// CometChatPinnedMessages(group: group, onMessageClick: { message in
///     goToMessageId = message.id        // the message list jumps to it
///     showPinned = false
/// })
/// ```
///
/// Android's screen takes five things — the user, the group, the message click, the back click and
/// the text formatters (`CometChatPinnedMessages.kt:89-121`). This adds the style, the three state
/// views, `onError` (ruling D1), and what every connected component takes: `store` and
/// `imageSource`.
///
/// Shares its name with the pure component in `CometChatUI`; a file importing both qualifies.
public struct CometChatPinnedMessages: View {

    @State private var store: PinnedMessagesStore

    private let user: CometChatSDK.User?
    private let group: CometChatSDK.Group?
    private let textFormatters: [any CometChatTextFormatter]?
    private let style: CometChatPinnedMessagesStyle
    private let bubbleFactories: [any BubbleFactory]
    private let dateTimeFormatter: (any CometChatDateTimeFormatter)?
    private let title: String?
    private let hideToolbar: Bool
    private let hideBackIcon: Bool
    private let loadingView: (() -> AnyView)?
    private let emptyView: (() -> AnyView)?
    private let errorView: ((@escaping () -> Void) -> AnyView)?
    private let imageSource: any ImageSource
    private let onMessageClick: ((BaseMessage) -> Void)?
    private let onBack: (() -> Void)?
    private let onError: ((CometChatError) -> Void)?

    /// - Parameters:
    ///   - user: a 1-1 conversation — Android's `setUser`. Pass this or `group`.
    ///   - group: a group conversation — Android's `setGroup`.
    ///   - store: a store of your own, for tests and previews; one is made otherwise.
    ///   - textFormatters: replace the default (mentions) for every row and for Copy —
    ///     Android's `setTextFormatters`.
    ///   - onMessageClick: a row was tapped, with its message — jump to it. Android's
    ///     `setOnMessageClickListener`.
    ///   - onBack: the bar's back button — Android's `setOnBackClickListener`. Shown unless
    ///     `hideBackIcon`.
    ///   - onError: every failure — a load, a refresh, an unpin, a delete, a translation.
    public init(user: CometChatSDK.User? = nil,
                group: CometChatSDK.Group? = nil,
                store: PinnedMessagesStore? = nil,
                textFormatters: [any CometChatTextFormatter]? = nil,
                style: CometChatPinnedMessagesStyle = .init(),
                bubbleFactories: [any BubbleFactory] = [],
                dateTimeFormatter: (any CometChatDateTimeFormatter)? = nil,
                title: String? = nil,
                hideToolbar: Bool = false,
                hideBackIcon: Bool = false,
                loadingView: (() -> AnyView)? = nil,
                emptyView: (() -> AnyView)? = nil,
                errorView: ((@escaping () -> Void) -> AnyView)? = nil,
                imageSource: any ImageSource = CometChatSharedImageSource(),
                onMessageClick: ((BaseMessage) -> Void)? = nil,
                onBack: (() -> Void)? = nil,
                onError: ((CometChatError) -> Void)? = nil) {
        _store = State(wrappedValue: store ?? PinnedMessagesStore(toolkit: .swiftUI))
        self.user = user; self.group = group
        self.textFormatters = textFormatters; self.style = style
        self.bubbleFactories = bubbleFactories; self.dateTimeFormatter = dateTimeFormatter
        self.title = title; self.hideToolbar = hideToolbar; self.hideBackIcon = hideBackIcon
        self.loadingView = loadingView; self.emptyView = emptyView; self.errorView = errorView
        self.imageSource = imageSource
        self.onMessageClick = onMessageClick; self.onBack = onBack; self.onError = onError
    }

    /// The row whose Info option is open — Message Information over it, in a sheet.
    @State private var information: ChatMessage?

    public var body: some View {
        CometChatUI.CometChatPinnedMessages(
            state: store.uiState,
            messages: store.messages,
            currentUserID: store.currentUserID,
            style: style,
            bubbleFactories: bubbleFactories,
            dateTimeFormatter: dateTimeFormatter,
            title: title ?? CometChatStrings.pinnedMessagesTitle,
            hideToolbar: hideToolbar,
            hideBackIcon: hideBackIcon,
            loadingView: loadingView,
            emptyView: emptyView,
            errorView: errorView,
            options: { store.options(for: $0) },
            canUnpin: { store.canUnpin($0) },
            onMessageClick: { message in
                // Rows are values; the callback speaks SDK types. A miss means the row went
                // between render and tap — nothing to do.
                guard let raw = store.sdkMessage(for: message) else { return }
                onMessageClick?(raw)
            },
            onOptionSelected: { message, option in
                // Info is the toolkit's (the store's `select` leaves it): Message Information, as
                // the message list opens it.
                if option == .messageInformation { information = message } else { store.select(option, message: message) }
            },
            confirmation: store.pinSaveConfirmation,
            onConfirmUnpin: { store.confirmUnpin($0) },
            onDismissConfirmation: { store.dismissUnpinConfirmation() },
            deleteConfirmation: store.deleteConfirmation,
            onConfirmDelete: { store.confirmDelete($0) },
            onDismissDeleteConfirmation: { store.dismissDeleteConfirmation() },
            toast: Binding(get: { store.toast }, set: { if $0 == nil { store.clearToast() } }),
            onBack: onBack,
            onRetry: { store.retry() },
            onRefresh: { [store] in await store.refreshAndWait() }
        )
        .cometChatImageSource(imageSource)
        .cometChatVideoPosterSource(CometChatSharedVideoPosterSource())
        .cometChatAudioPlayback(CometChatSharedAudioPlayback())
        .sheet(item: $information) { message in informationSheet(for: message) }
        // Callbacks and formatters in `.task`, never `init` — `State(wrappedValue:)` keeps the
        // first store only (traps.md). Keyed on the chat, so a new chat reloads. Listening starts
        // before the load, so a pin that lands while the first page is in flight is not missed.
        .task(id: ChatKey(uid: user?.uid, guid: group?.guid)) {
            // Only what the view was given: a store handed in keeps its own `onError` and formatters
            // (the Users list's S4; the Conversations list's ENG-40950 fix). A store the view made
            // starts with none, so it still gets Android's default, one mentions formatter.
            if let onError { store.onError = onError }
            if let textFormatters {
                store.textFormatters = textFormatters
            } else if store.textFormatters.isEmpty {
                store.textFormatters = [CometChatMentionsFormatter()]
            }
            store.start()
            if let group { store.setGroup(group) } else if let user { store.setUser(user) }
        }
    }

    /// Message Information over the row's SDK message — the message list's sheet: its bubbles,
    /// the message list style's ``CometChatMessageListStyle/messageInformationStyle``, `onError`.
    @ViewBuilder
    private func informationSheet(for message: ChatMessage) -> some View {
        if let raw = store.sdkMessage(for: message) {
            CometChatMessageInformation(
                message: raw, style: style.messageListStyle?.messageInformationStyle ?? .init(),
                bubbleFactories: bubbleFactories, imageSource: imageSource,
                onDismiss: { information = nil }, onError: onError)
        }
    }

    private struct ChatKey: Hashable {
        let uid: String?
        let guid: String?
    }
}
