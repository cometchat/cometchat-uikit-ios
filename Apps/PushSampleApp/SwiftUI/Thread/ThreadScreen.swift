import SwiftUI
import AppSupport
import CometChatSwiftUI
import CometChatSDK
import CometChatCore

// The SwiftUI toolkit's thread screen — the Sample's, not the Kit's (Kotlin ships
// no thread screen and the Kit has no screens layer). v5's `ThreadedMessagesVC` and the Kotlin master
// app's `ThreadMessageActivity`: "Thread" over the conversation name in the bar with the Sample's own
// bell, the parent above the replies, the composer on the thread. Reached from `ChatScreen`'s list by
// `onThreadRepliesClick`. The UIKit twin is ThreadViewController.swift.

/// A thread to open — `BaseMessage` is neither `Hashable` nor `Identifiable`, so the route is keyed on
/// the parent's id.
struct ThreadRoute: Identifiable, Hashable {
    let parent: BaseMessage
    var id: Int { parent.id }
    static func == (lhs: ThreadRoute, rhs: ThreadRoute) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// The stores a seeded thread screen is drawn from (the `--threadheader-swiftui` route); the live
/// screen makes its own.
struct ThreadScreenStores {
    var header: MessageHeaderStore?
    var thread: CometChatThreadHeaderStore?
    var list: MessageListStore?
    var composer: MessageComposerStore?
}

struct ThreadScreen: View {
    let parent: BaseMessage
    /// The chat the thread belongs to — the 1-1 counterpart or the group.
    let target: ChatTarget
    /// A message inside the thread to land on — a search hit.
    var goToMessageID: Int? = nil
    var stores = ThreadScreenStores()
    /// At the root of an iPad split's detail column (a search hit's thread): what back does there.
    var onClose: (() -> Void)? = nil
    @Environment(\.appSplitShowsBack) private var showsSplitBack

    @Environment(\.dismiss) private var dismiss
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    /// The bar bell's outcome — shown by the screen, full-width.
    @State private var toast: CometChatToastMessage?
    /// "Message Privately"'s sender: their one-to-one chat, pushed over the thread, as the chat
    /// pushes it (ChatScreen.swift).
    @State private var privateChat: ChatTarget?

    var body: some View {
        let c = theme.colors(for: colorScheme)
        ChatLayout {
            VStack(spacing: 0) {
                // The bell is in the bar, so the strip's stays hidden — the two never both render
                // (TVC `:85-88`; MAK `:233-235`). `maxHeight` stays the Kit's 250.
                CometChatSwiftUI.CometChatThreadHeader(parentMessage: parent, store: stores.thread,
                                                       hideThreadSubscriptionButton: true)
                CometChatSwiftUI.CometChatMessageList(
                    store: stores.list, user: target.user, group: target.group, parentMessage: parent,
                    onMessagePrivately: { privateChat = ChatTarget(user: $0) },
                    goToMessageId: goToMessageID.map { .constant($0) })
            }
        } header: {
            CometChatSwiftUI.CometChatMessageHeader(
                user: target.user, group: target.group, store: stores.header,
                hideBackButton: onClose != nil && !showsSplitBack,
                titleView: { _, _ in
                    AnyView(Text(AppStrings.thread).font(theme.typography.heading4Bold).foregroundStyle(c.textPrimary))
                },
                subtitleView: { user, group in
                    AnyView(Text(user?.name ?? group?.name ?? "").font(theme.typography.caption1Regular)
                        .foregroundStyle(c.textSecondary))
                },
                trailView: { _, _ in AnyView(ThreadBarBell(parent: parent, toast: $toast)) },
                onBack: { if let onClose { onClose() } else { dismiss() } })
        } composer: {
            ThreadComposerSlot(parent: parent, target: target, store: stores.composer)
        }
        .background(c.background1)
        .chatNavigationBar()
        // No back button takes the system's edge-swipe back with it (AppSupport puts it back).
        .edgeSwipeBack()
        .toolbar(.hidden, for: .tabBar)
        .cometChatToast($toast)
        .chatDestination(item: $privateChat)
    }
}

/// The thread's composer — or, while I have blocked the other person, the main chat's blocked bar
/// in its place (``ChatBlockedBar``: "You have blocked this user" and Unblock User). The chat's bar
/// follows the block as it happens; so does this, over ``ThreadBlock`` — and asks the SDK again on
/// opening, because the user the chat was opened with is as old as the chat. A group thread has no
/// user, so it is always the composer.
struct ThreadComposerSlot: View {
    let parent: BaseMessage
    let target: ChatTarget
    var store: MessageComposerStore?
    @State private var block: ThreadBlock

    init(parent: BaseMessage, target: ChatTarget, store: MessageComposerStore?) {
        self.parent = parent
        self.target = target
        self.store = store
        _block = State(initialValue: ThreadBlock(user: target.user))
    }

    var body: some View {
        Group {
            if block.isBlockedByMe, let user = target.user {
                ChatBlockedBar(user: user)
            } else {
                CometChatSwiftUI.CometChatMessageComposer(
                    user: target.user, group: target.group, parentMessageId: parent.id, messageComposerStore: store,
                    enableRichTextFormatting: true, enabledFormats: Set(RichTextFormat.allCases))
            }
        }
        .task { block.start() }
    }
}
