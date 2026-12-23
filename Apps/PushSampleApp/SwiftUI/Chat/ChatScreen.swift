import SwiftUI
import AppSupport
import CometChatSwiftUI
import CometChatSDK

// The SwiftUI toolkit's chat screen — v5's `MessagesVC`, Android's master-app `MessagesScreen.kt`:
// the message list fills the screen, the header is a top inset and the composer a bottom one,
// so the list scrolls under both. Reached from a plain launch: the "SwiftUI" tab → tap a
// conversation. The
// UIKit twin is UIKitChatViewController.swift.

struct ChatScreen<MessageList: View>: View {
    let target: ChatTarget

    /// **The message-list slot.** Fills the screen; the header and the composer sit over it
    /// as insets. The plain launch fills it with the connected `CometChatMessageList`, given the
    /// message to jump to — a search hit's, then a tapped pinned message's.
    let messageList: () -> MessageList

    @Environment(\.dismiss) private var dismiss
    @State private var details: AskedGroup?
    /// A one-to-one chat's "View details": the Sample's User Details (UserDetailsScreen.swift).
    @State private var userDetails: AskedUser?
    /// I have blocked the user: the composer gives way to the blocked bar (``ChatBlockedBar``).
    @State private var blockedByMe: Bool
    /// Either side has blocked: no call buttons — the Kotlin master app's `updateUserBlockStatus`
    /// (`MessagesActivity.kt:523-535`).
    @State private var callsBlocked: Bool
    @State private var watcher = ChatBlockWatcher()
    /// This chat's conversation was deleted while a screen sat over it: close once it is back on top.
    /// A covered screen's `dismiss` pops only what covers it, so the close waits for the pop.
    @State private var closesOnAppear = false
    @State private var searching = false
    /// The message the list is asked to jump to: the chat's own (a search hit that opened it), then
    /// a hit from the header's Search. The list reads it from the environment (``ChatThreadsList``).
    @State private var jump: ChatJump
    @State private var showsPinned = false
    /// A search hit inside a thread, opened over this chat.
    @State private var threadHit: ThreadHit?

    /// At the root of an iPad split's detail column: what back does there (``SplitRouteScreen``).
    /// `nil` everywhere else, where back pops.
    let onClose: (() -> Void)?
    @Environment(\.appSplitShowsBack) private var showsSplitBack

    init(target: ChatTarget, onClose: (() -> Void)? = nil,
         @ViewBuilder messageList: @escaping () -> MessageList) {
        self.target = target
        self.onClose = onClose
        self.messageList = messageList
        _jump = State(initialValue: ChatJump(messageID: target.messageID))
        _blockedByMe = State(initialValue: target.user?.blockedByMe ?? false)
        _callsBlocked = State(initialValue: target.user.map(UserDetailsText.isBlocked) ?? false)
    }

    /// Leaving the chat: the split's detail column empties; a pushed chat pops.
    private func leave() {
        if let onClose { onClose() } else { dismiss() }
    }

    var body: some View {
        ChatLayout {
            messageList()
        } header: {
            // The header never pops by itself — back is ours to handle.
            // Configured like Android's master app (MessagesScreen.kt): the ⋯ menu with
            // options. The call buttons are the Kit's own: a tap rings, on the Kit's call
            // screen — the app's root presenter (PushSampleApp.swift) shows it.
            CometChatSwiftUI.CometChatMessageHeader(
                user: target.user,
                group: target.group,
                // Beside an iPad split's sidebar there is nothing to go back to (v5 `:24-36`).
                hideBackButton: onClose != nil && !showsSplitBack,
                hideVideoCallButton: callsBlocked,
                hideVoiceCallButton: callsBlocked,
                hideMenuIcon: false,
                options: ChatScreenConfig.headerOptions,
                // "View details" opens the group's or the user's details, as Android's sample app does.
                onOptionSelected: { option in
                    switch option.id {
                    case "search": searching = true
                    case "details":
                        if let group = target.group { details = AskedGroup(group: group) }
                        else if let user = target.user { userDetails = AskedUser(user: user) }
                    default: print("header option:", option.id)
                    }
                },
                onBack: { leave() },
                // Pinned messages from the header's own entry, as Android's master app.
                showPinnedMessagesOption: true,
                onPinnedMessagesClick: { showsPinned = true }
            )
        } composer: {
            if blockedByMe, let user = target.user {
                // Android's `unblock_layout` and v5's `blockedView` in place of the composer.
                ChatBlockedBar(user: user)
            } else {
                // Every format and every attachment option on, as Android's master app does.
                CometChatSwiftUI.CometChatMessageComposer(
                    user: target.user,
                    group: target.group,
                    enableRichTextFormatting: true,
                    enabledFormats: Set(RichTextFormat.allCases),
                    hidePollsOption: false,
                    hideCollaborativeDocumentOption: false,
                    hideCollaborativeWhiteboardOption: false
                )
            }
        }
        // The header is the bar. The navigation bar stays, empty and clear (``chatNavigationBar()``).
        .chatNavigationBar(band: .list)
        // No back button takes the system's edge-swipe back with it (AppSupport puts it back).
        .edgeSwipeBack()
        .toolbar(.hidden, for: .tabBar)
        .navigationDestination(item: $details) { GroupDetailsScreen(group: $0.group) { ChatScreen<ChatThreadsList>(target: $0) } }
        // A tapped pinned message comes back here and the list jumps to it, as from the header's entry.
        .navigationDestination(item: $userDetails) { asked in
            UserDetailsScreen(user: asked.user, onPinnedMessage: { message in
                userDetails = nil
                jump.messageID = message.id
            })
        }
        // A block from anywhere — the details, the bar — redraws this chat; a deleted conversation,
        // and for a group a deleted or left group, closes it and the details over it, landing on
        // the list (Android `MessagesViewModel.kt:115-164`). Not stopped on disappear: the details
        // pushed over this chat is where the block, the delete and the leave happen.
        .task {
            if let group = target.group {
                watcher.start(guid: group.guid, onClosed: close)
                return
            }
            guard let uid = target.user?.uid else { return }
            watcher.start(uid: uid, onBlockChange: { user in
                blockedByMe = user.blockedByMe
                callsBlocked = UserDetailsText.isBlocked(user)
            }, onDeleted: close)
        }
        .onAppear {
            guard closesOnAppear else { return }
            closesOnAppear = false
            leave()
        }
        // Search, scoped to this chat (Android master app `MessagesActivity.kt:398-405`, v5
        // `MessagesVC.swift:29-76`): a hit in this chat comes back and jumps to the message in
        // place (`handleSameChatNavigation` → `gotoMessage`, `:137-143`).
        .navigationDestination(isPresented: $searching) {
            SearchScreen(uid: target.user?.uid, guid: target.group?.guid, onMessageHit: { hit in
                searching = false
                // A thread reply opens its thread over this chat, at the reply (the Kotlin master
                // app's same-chat `navigateToThread`); anything else jumps here in place.
                guard let parentID = hit.parentID else {
                    jump.messageID = hit.id
                    return
                }
                Task { @MainActor in
                    if let parent = await ChatTarget.fetchMessage(parentID) {
                        threadHit = ThreadHit(parent: parent, replyID: hit.id)
                    } else {
                        jump.messageID = hit.id
                    }
                }
            })
        }
        .navigationDestination(item: $threadHit) { hit in
            ThreadScreen(parent: hit.parent, target: ChatTarget.thread(hit.parent, in: target),
                         goToMessageID: hit.replyID)
        }
        .environment(jump)
        // Pinned messages from the header's own entry, as Android's master app: a tapped message
        // closes the screen and the list jumps to it in place, as a search hit does.
        .sheet(isPresented: $showsPinned) {
            NavigationStack {
                CometChatSwiftUI.CometChatPinnedMessages(
                    user: target.group == nil ? target.user : nil, group: target.group,
                    onMessageClicked: { message in
                        showsPinned = false
                        jump.messageID = message.id
                    },
                    onBack: { showsPinned = false })
            }
        }
    }

    /// The chat has ended. With a details screen over it, pop that first and close once this is
    /// back on top — a covered screen's `dismiss` pops only what covers it.
    private func close() {
        if userDetails != nil || details != nil {
            closesOnAppear = true
            userDetails = nil
            details = nil
        } else {
            leave()
        }
    }
}

extension ChatScreen where MessageList == ChatThreadsList {
    /// The connected message list, configured as Android's master app configures it
    /// (`MessagesScreen.kt:172-184`): it opens at the first unread message, and "N replies" opens
    /// the Sample's thread screen (ThreadScreen.swift).
    init(target: ChatTarget, onClose: (() -> Void)? = nil) {
        self.init(target: target, onClose: onClose) { ChatThreadsList(target: target) }
    }
}

/// The chat's connected list, which pushes the thread screen on "N replies" or Reply in thread —
/// a view of its own so the route lives in `@State` beside the list that sets it.
struct ChatThreadsList: View {
    let target: ChatTarget
    @State private var thread: ThreadRoute?
    /// "Message Privately"'s sender: their one-to-one chat, pushed over this one as a tapped user
    /// opens one (UsersTab.swift) — back returns here.
    @State private var privateChat: ChatTarget?
    /// The chat screen's jump request; absent where the list is hosted without a ``ChatScreen``.
    @Environment(ChatJump.self) private var jump: ChatJump?

    var body: some View {
        CometChatSwiftUI.CometChatMessageList(
            user: target.user,
            group: target.group,
            startFromUnreadMessages: true,
            onThreadRepliesClick: { thread = ThreadRoute(parent: $0) },
            onMessagePrivately: { privateChat = ChatTarget(user: $0) },
            // A search hit: the list jumps to the message and highlights it, and resets the
            // request when it lands.
            goToMessageId: jump.map { jump in Binding(get: { jump.messageID }, set: { jump.messageID = $0 }) }
                ?? target.messageID.map { .constant($0) })
        .navigationDestination(item: $thread) { route in
            ThreadScreen(parent: route.parent, target: ChatTarget.thread(route.parent, in: target))
        }
        .chatDestination(item: $privateChat)
    }
}

/// **The chat screen's composition** — both the live `ChatScreen` and the seeded
/// `MessageListChatScreen` use it, so the seeded UI test proves the live screen's layout.
///
/// The list fills the screen and ignores nothing; the header is a bar on its top edge and the
/// composer one on its bottom edge. The bars grow the list's safe area, so its scroll view starts
/// and ends its content clear of both yet scrolls under them — under the glass on iOS 26, which
/// is what the glass is for. The keyboard lifts the bottom bar, and the
/// composer with it.
///
/// On iOS 26 the bars are `safeAreaBar`s, which also extend the list's scroll edge effects under
/// them: the rows fade softly behind the header and the composer, over the bars' full height, in
/// the style the list sets (soft). Hosted as plain `safeAreaInset`s the effect stopped at the
/// bars' edge, a flat band behind the composer. Before iOS 26 there is no edge effect
/// and the bars are `safeAreaInset`s, as the Kit's search rail does (`SearchRailInset`).
struct ChatLayout<List: View, Header: View, Composer: View>: View {
    @ViewBuilder let list: () -> List
    @ViewBuilder let header: () -> Header
    @ViewBuilder let composer: () -> Composer

    var body: some View {
        let list = list().frame(maxWidth: .infinity, maxHeight: .infinity)
        if #available(iOS 26.0, *) {
            list
                .safeAreaBar(edge: .top, spacing: 0) { header() }
                .safeAreaBar(edge: .bottom, spacing: 0) { composer() }
        } else {
            list
                .safeAreaInset(edge: .top, spacing: 0) { header() }
                .safeAreaInset(edge: .bottom, spacing: 0) { composer() }
        }
    }
}

extension View {
    /// **The navigation bar of a screen whose bar is the Kit's header** (the chat, the thread): kept,
    /// but empty and clear. A hidden bar comes back when the pop starts and is drawn across both
    /// screens, so the list's large title and search field showed over the chat during the swipe
    /// back (ENG-58003); a bar that stays cross-fades to the list's with the transition.
    ///
    /// Before iOS 26 a bar takes every touch across its whole frame, items or not, so lying over
    /// the header it swallowed the back button's and the ⋯ menu's taps (ENG-60318). There the
    /// header starts below the bar, and the bar is the band above it, opaque, with no line under
    /// it, in the colour behind the header (ENG-58553 did the same in the UIKit apps): the list's
    /// on a chat (the header floats over it), the header's own fill on a thread.
    func chatNavigationBar(band: ChatNavigationBarBand = .header) -> some View { modifier(ChatNavigationBar(band: band)) }
}

/// What the band above the header is painted with before iOS 26.
enum ChatNavigationBarBand {
    /// The header's own fill (`background1`): a screen that paints it behind the header.
    case header
    /// The message list's background (`background3`, `background2` in dark): a chat's header floats over it.
    case list
}

private struct ChatNavigationBar: ViewModifier {
    let band: ChatNavigationBarBand
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let bar = content
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            // Asked for by name: SwiftUI drops a bar that has nothing in it.
            .toolbar(.visible, for: .navigationBar)
        if #available(iOS 26.0, *) {
            bar
                .toolbarBackground(.hidden, for: .navigationBar)
                .background(ChatNavigationBarInset().accessibilityHidden(true))
        } else {
            let c = theme.colors(for: colorScheme)
            let color: Color = switch band {
            case .header: c.background1
            case .list: colorScheme == .dark ? c.background2 : c.background3
            }
            bar.background(ChatNavigationBarBandPainter(color: color).accessibilityHidden(true))
        }
    }
}

/// Before iOS 26: paints the bar opaque in `color` with no line under it, as the UIKit apps do
/// (`clearNavigationBar()`). The appearance goes on the screen's navigation item, which is what
/// the stack's bar reads; SwiftUI's `toolbarBackground` keeps the bar's bottom line.
private struct ChatNavigationBarBandPainter: UIViewControllerRepresentable {
    let color: Color
    func makeUIViewController(context: Context) -> ChatNavigationBarBandController { ChatNavigationBarBandController() }
    func updateUIViewController(_ controller: ChatNavigationBarBandController, context: Context) {
        controller.color = UIColor(color)
    }
}

/// Nothing to draw; it finds the screen the stack shows and gives its navigation item the band.
final class ChatNavigationBarBandController: UIViewController {
    var color: UIColor = .clear { didSet { apply() } }

    override func loadView() {
        let view = UIView(frame: .zero)
        view.isUserInteractionEnabled = false
        view.isHidden = true
        self.view = view
    }

    override func didMove(toParent parent: UIViewController?) {
        super.didMove(toParent: parent)
        apply()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        apply()
    }

    private func apply() {
        guard let navigation = navigationController else { return }
        var screen: UIViewController = self
        while let parent = screen.parent, parent !== navigation { screen = parent }
        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = color
        appearance.shadowColor = .clear
        let item = screen.navigationItem
        item.standardAppearance = appearance
        item.scrollEdgeAppearance = appearance
        item.compactAppearance = appearance
        item.compactScrollEdgeAppearance = appearance
    }
}

/// iOS 26 and later: takes the clear bar's height back off the screen's safe area, so the header keeps its place
/// under the status bar and the bar lies over it. The bar has no items: every touch reaches the
/// header. The UIKit twin is `UIKitChatViewController.viewWillLayoutSubviews`.
@available(iOS 26.0, *)
private struct ChatNavigationBarInset: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> ChatNavigationBarInsetController { ChatNavigationBarInsetController() }
    func updateUIViewController(_ controller: ChatNavigationBarInsetController, context: Context) {}
}

/// Nothing to draw; it is laid out with the screen, which is when the bar's height is read.
@available(iOS 26.0, *)
final class ChatNavigationBarInsetController: UIViewController {

    override func loadView() {
        let view = UIView(frame: .zero)
        view.isUserInteractionEnabled = false
        view.isHidden = true
        self.view = view
    }

    // SwiftUI adds this controller once the screen is on its stack: the inset is in place before
    // the screen's first layout, so the header never starts under the bar.
    override func didMove(toParent parent: UIViewController?) {
        super.didMove(toParent: parent)
        apply()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        apply()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        apply()
    }

    private func apply() {
        guard let navigation = navigationController else { return }
        // The screen: the controller the stack shows, whose safe area the bar adds to.
        var screen: UIViewController = self
        while let parent = screen.parent, parent !== navigation { screen = parent }
        let barHeight = navigation.isNavigationBarHidden ? 0 : navigation.navigationBar.frame.height
        if screen.additionalSafeAreaInsets.top != -barHeight { screen.additionalSafeAreaInsets.top = -barHeight }
    }
}

/// A message for the chat's list to jump to — set by a search hit, cleared by the list when it lands.
@Observable
final class ChatJump {
    var messageID: Int?
    init(messageID: Int?) { self.messageID = messageID }
}

/// A one-to-one chat's user, for its "View details".
struct AskedUser: Identifiable, Hashable {
    let user: CometChatSDK.User
    var id: String { user.uid ?? "" }
    static func == (lhs: AskedUser, rhs: AskedUser) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

/// **The chat's bar while I have blocked the user**, in place of the composer — the Kotlin master
/// app's `unblock_layout` (`activity_app_flow_messages.xml:60-125`): "You have blocked this user" over
/// an "Unblock User" card that unblocks, with a spinner while it runs. v5's `MessagesVC.blockedView`
/// is the same idea. The UIKit twin is `ChatBlockedBarView` (UIKitChatViewController.swift).
struct ChatBlockedBar: View {
    let user: CometChatSDK.User
    @State private var isUnblocking = false
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let colors = theme.colors(for: colorScheme)
        VStack(spacing: 8) {
            Text(verbatim: UserDetailsText.blockedBarMessage)
                .font(theme.typography.bodyRegular).foregroundStyle(colors.textSecondary)
                .multilineTextAlignment(.center)
            Button(action: unblock) {
                Group {
                    if isUnblocking {
                        ProgressView().tint(colors.iconTintSecondary)
                    } else {
                        Text(verbatim: UserDetailsText.blockedBarButton)
                            .font(theme.typography.bodyMedium).foregroundStyle(colors.textPrimary)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(colors.background4, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(colors.strokeDark, lineWidth: 1))
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(isUnblocking)
            .accessibilityLabel(UserDetailsText.blockedBarButton)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(colors.background1)
    }

    /// The bar's unblock: Android's `MessagesViewModel.unblockUser`. Success puts `UserUnblocked` on
    /// the bus, which brings the composer back; a failure leaves the bar, as on Android.
    private func unblock() {
        isUnblocking = true
        Task {
            _ = await UserDetailsActions.unblock(user)
            isUnblocking = false
        }
    }
}

/// A thread reply found by the chat's own Search: the thread's root and the reply to land on.
struct ThreadHit: Identifiable, Hashable {
    let parent: CometChatSDK.BaseMessage
    let replyID: Int
    var id: Int { replyID }
    static func == (lhs: ThreadHit, rhs: ThreadHit) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
