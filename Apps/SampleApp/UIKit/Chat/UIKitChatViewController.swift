import UIKit
import AppSupport
import SwiftUI
import CometChatSDK
import CometChatUIKit
import CometChatCore

/// The UIKit toolkit's chat screen — v5's `MessagesVC`, the Kotlin master app's
/// `MessagesActivity`: header on top, composer at the bottom pinned to the keyboard, the
/// message list **under both**. Reached from a plain launch: the "UIKit" tab → tap a
/// conversation. Real UIKit — no SwiftUI below this point. The SwiftUI twin is `ChatScreen`
/// (ChatScreen.swift).
///
/// The list spans the whole screen and the bars' heights reach it as safe area, exactly as
/// `ChatLayout`'s two bars do for the SwiftUI screen (plan §7 "Contracts with the
/// siblings" 5, D7): the rows travel under the header's and the composer's glass, which is what
/// gives that glass something to refract, while the first and last rows still come to rest clear
/// of them. UIKit's way of saying `.safeAreaInset` is `additionalSafeAreaInsets` on the view
/// controller whose view is the one being inset — hence ``ListContainerViewController``, a child
/// holding the list: setting the insets on *this* controller would move the header, which is
/// positioned from the safe area, which would move the insets again.
final class UIKitChatViewController: UIKitChatLayoutViewController {

    let user: CometChatSDK.User?
    let group: CometChatSDK.Group?
    /// A message to open the chat at — a search hit.
    let goToMessageID: Int?
    /// While I have blocked the user, in place of the composer (``ChatBlockedBarView``).
    private lazy var blockedBar = ChatBlockedBarView()
    private let watcher = ChatBlockWatcher()

    /// `conversationWith` is an SDK `User` or `Group`; both components take them as they are.
    init(conversation: CometChatSDK.Conversation) {
        user = conversation.conversationWith as? CometChatSDK.User
        group = conversation.conversationWith as? CometChatSDK.Group
        goToMessageID = nil
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    /// From a search hit: the chat the message belongs to, opened at the message.
    init(user: CometChatSDK.User?, group: CometChatSDK.Group?, goToMessageID: Int?) {
        self.user = user; self.group = group; self.goToMessageID = goToMessageID
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    /// A chat opened from the users list or the groups list, which have no conversation.
    init(user: CometChatSDK.User?, group: CometChatSDK.Group?) {
        self.user = user
        self.group = group
        goToMessageID = nil
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// The conversation's pinned messages; a tapped row pops back and jumps to the message.
    private func openPinnedMessages() {
        let pinned = CometChatUIKit.CometChatPinnedMessages(user: group == nil ? user : nil, group: group)
        pinned.set(onMessageClicked: { [weak self] message in
            guard let self else { return }
            self.navigationController?.popToViewController(self, animated: true)
            self.messageList.goToMessage(withId: message.id)
        })
        navigationController?.setNavigationBarHidden(false, animated: false)
        navigationController?.pushViewController(pinned, animated: true)
    }

    /// A one-to-one chat's "View details": the Sample's User Details (UserDetailsViewController.swift).
    /// A tapped pinned message there comes back here and the list jumps to it.
    private func openUserDetails(_ user: CometChatSDK.User) {
        let details = UserDetailsViewController(user: user)
        details.onPinnedMessage = { [weak self] message in
            guard let self else { return }
            self.navigationController?.popToViewController(self, animated: true)
            self.messageList.goToMessage(withId: message.id)
        }
        navigationController?.pushViewController(details, animated: true)
    }

    /// I blocked or unblocked the user, from anywhere: the bar or the composer, and the call buttons —
    /// the Kotlin master app's `updateUserBlockStatus` (`MessagesActivity.kt:523-535`).
    private func applyBlock(_ user: CometChatSDK.User) {
        // Unblocked, the header's own default: shown while calling is on.
        let hideCalls = UserDetailsText.isBlocked(user) || !CallingAvailability.isCallingEnabled
        header.hideVoiceCallButton = hideCalls
        header.hideVideoCallButton = hideCalls
        blockedBar.user = user
        blockedBar.isHidden = !user.blockedByMe
        composer.isHidden = user.blockedByMe
        view.setNeedsLayout()
    }

    /// This chat's conversation was deleted, or its group deleted or left: close it, and anything
    /// pushed over it, landing where the chat was opened from — Android's chat finishes on
    /// `ConversationDeleted`, `GroupDeleted` and `GroupLeft` (`MessagesViewModel.kt:115-165`).
    private func closeAfterDelete() {
        guard let navigationController, let index = navigationController.viewControllers.firstIndex(of: self),
              index > 0 else { return }
        navigationController.popToViewController(navigationController.viewControllers[index - 1], animated: true)
    }

    override var bottomBar: UIView { composer.isHidden ? blockedBar : composer }

    /// The thread rooted at `parent`: the group, or the other party of the one-to-one — the receiver
    /// when I sent the root, the sender otherwise (TVC `:70-77`; MAK `:205-213`).
    private func openThread(_ parent: BaseMessage, goToMessageID: Int? = nil) {
        let thread: ThreadViewController
        if let group {
            thread = ThreadViewController(parentMessage: parent, user: nil, group: group,
                                          goToMessageID: goToMessageID)
        } else {
            let me = CometChat.getLoggedInUser()?.uid
            let other = (parent.sender?.uid == me ? parent.receiver as? CometChatSDK.User : parent.sender) ?? user
            thread = ThreadViewController(parentMessage: parent, user: other ?? user, group: nil,
                                          goToMessageID: goToMessageID)
        }
        navigationController?.pushViewController(thread, animated: true)
    }

    /// Search, scoped to this chat — v5 `MessagesVC.swift:29-76`, the Kotlin master app
    /// `MessagesActivity.kt:398-405`. A hit in this chat comes back here and jumps to the message in
    /// place (`handleSameChatNavigation` → `gotoMessage`, `:137-143`).
    private func pushSearch() {
        let search = CometChatSearch()
        if let user { search.user = user } else if let group { search.group = group }
        search.set(onMessageClick: { [weak self] message in
            guard let self else { return }
            self.navigationController?.popToViewController(self, animated: true)
            // A thread reply opens its thread over this chat, at the reply (the Kotlin master
            // app's same-chat `navigateToThread`); anything else jumps here in place.
            let hit = ChatTarget.MessageHit(message)
            guard let parentID = hit.parentID else {
                self.messageList.goToMessage(withId: hit.id)
                return
            }
            Task { @MainActor in
                if let parent = await ChatTarget.fetchMessage(parentID) {
                    self.openThread(parent, goToMessageID: hit.id)
                } else {
                    self.messageList.goToMessage(withId: hit.id)
                }
            }
        })
        search.set(onError: { error in print("uikit search error:", error.localizedDescription) })
        search.hidesBottomBarWhenPushed = true
        navigationController?.pushViewController(search, animated: true)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        // As the Kotlin master app (`MessagesActivity.kt:566-567`): open at the first unread
        // message, Mark as unread on. Set before the chat, which starts the fetch. "N replies" and
        // Reply in thread push the Sample's thread screen (ThreadViewController.swift).
        messageList.startFromUnreadMessages = true
        messageList.showMarkAsUnreadOption = true
        messageList.set(onThreadRepliesClick: { [weak self] message, _ in self?.openThread(message) })
        // "Message Privately": the sender's one-to-one chat, pushed over this one as the thread is —
        // back returns here.
        messageList.set(onMessagePrivately: { [weak self] user in
            self?.navigationController?.pushViewController(UIKitChatViewController(user: user, group: nil), animated: true)
        })
        if let user {
            header.set(user: user)
            messageList.set(user: user)
            composer.set(user: user)
        } else if let group {
            header.set(group: group)
            messageList.set(group: group)
            composer.set(group: group)
        }
        // A search hit: jump to the message and highlight it (Kotlin `gotoMessage`).
        if let goToMessageID { messageList.goToMessage(withId: goToMessageID) }
        // The UIKit header hides back by default, and never pops by itself. Beside an iPad split's
        // sidebar there is nothing to go back to (`showsSplitBack`).
        header.hideBackButton = !showsSplitBack
        header.set(onBack: { [weak self] in self?.navigationController?.popViewController(animated: true) })
        // Configured like Android's master app: the ⋯ menu, every format, every attachment
        // option. The call buttons are the Kit's own: a tap rings, on the Kit's call screen —
        // the UIKit app's `CometChatCallPresenter` (SceneDelegate) shows it.
        header.set(options: ChatScreenConfig.headerOptions.map { option in
            UIAction(title: option.title, image: option.systemImage.flatMap { UIImage(systemName: $0) }) { [weak self] _ in
                guard let self else { return }
                switch option.id {
                case "search": self.pushSearch()
                // "View details" opens the group's or the user's details, as Android's sample app does.
                case "details":
                    if let group = self.group {
                        let details = UIHostingController(rootView: GroupDetailsScreen(group: group, openChat: {
                            [weak self] target in
                            self?.navigationController?.pushViewController(
                                UIKitChatViewController(user: target.user, group: target.group,
                                                        goToMessageID: target.messageID), animated: true)
                        }))
                        self.navigationController?.setNavigationBarHidden(false, animated: false)
                        self.navigationController?.pushViewController(details, animated: true)
                    } else if let user = self.user {
                        self.openUserDetails(user)
                    }
                default: print("header option:", option.id)
                }
            }
        })
        // Pinned messages from the header's own entry, as Android's master app opens
        // PinnedMessagesActivity; a tapped row comes back and the list jumps to it.
        header.showPinnedMessagesOption = true
        header.set(onPinnedMessagesClick: { [weak self] in self?.openPinnedMessages() })
        composer.set(richTextConfiguration: RichTextConfiguration(
            enableBold: true, enableItalic: true, enableUnderline: true, enableStrikethrough: true,
            enableInlineCode: true, enableCodeBlock: true, enableLink: true,
            enableBulletList: true, enableOrderedList: true, enableBlockquote: true))
        // KT's setRichTextToolbarVisibility(VISIBLE), as the Kotlin master app does.
        composer.showRichTextFormattingOptions = true
        composer.hidePollsOption = false
        composer.hideCollaborativeDocumentOption = false
        composer.hideCollaborativeWhiteboardOption = false
        // A one-to-one chat follows the block, from here or from the details; a deleted
        // conversation closes it. Listening for the chat's lifetime, not while it shows: the
        // details pushed over it is where the block happens.
        if let user, let uid = user.uid {
            blockedBar.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(blockedBar)
            NSLayoutConstraint.activate([
                blockedBar.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
                blockedBar.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
                blockedBar.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
            ])
            applyBlock(user)
            watcher.start(uid: uid, onBlockChange: { [weak self] in self?.applyBlock($0) },
                          onDeleted: { [weak self] in self?.closeAfterDelete() })
        } else if let group {
            // A group chat closes when Group Details, pushed over it, deletes or leaves the group
            // or deletes its conversation (Android `MessagesViewModel.kt:115-165`).
            watcher.start(guid: group.guid, onClosed: { [weak self] in self?.closeAfterDelete() })
        }
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        composer.handleWindowSizeTransition(to: size, with: coordinator)
    }
}

/// **The chat screen's composition, in UIKit** — the twin of SwiftUI's `ChatLayout`, and the
/// only place either the live screen or the seeded one says how the three components meet.
/// Subclass it and configure the three in `viewDidLoad`.
///
/// The list spans the screen with the bars over it, and the bars' heights are handed to the list
/// as safe area once they are laid out — the composer's grows with the keyboard, which is how the
/// list keeps clearing it. On iOS 26 each bar is also the list's scroll edge element on its edge
/// (`UIScrollEdgeElementContainerInteraction`), so the rows fade softly behind it — the twin of
/// `ChatLayout`'s `safeAreaBar`s.
class UIKitChatLayoutViewController: UIViewController, SplitDetail {

    /// Whether the header shows its back button — false beside an iPad split's sidebar, set by
    /// `AppSplitViewController` before the screen loads and on collapse / expand.
    var showsSplitBack = true {
        didSet { if isViewLoaded { header.hideBackButton = !showsSplitBack } }
    }

    let header = CometChatUIKit.CometChatMessageHeader()

    /// The bars on top: the header, then whatever a subclass appends — the thread screen's strip
    /// (ThreadViewController.swift). The list's top inset is the stack's height, so a strip added
    /// here sits between the header and the rows.
    let topStack: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 0
        return stack
    }()

    /// **The message-list slot.** Spans the whole screen, behind the header and the composer;
    /// holds `messageList`.
    let listContainer = ListContainerViewController()

    var messageListContainer: UIView { listContainer.view }

    var messageList: CometChatUIKit.CometChatMessageList { listContainer.messageList }

    let composer = CometChatUIKit.CometChatMessageComposer()

    /// What sits at the bottom: the composer, or what a subclass shows in its place — the chat's
    /// blocked bar. The list's bottom inset is its height.
    var bottomBar: UIView { composer }

    /// iOS 26: the bottom bar's edge element (``listEdgeElement(_:)``), kept on whichever bar
    /// ``bottomBar`` is — the composer, or what a subclass shows in its place.
    private var bottomEdgeElement: (any UIInteraction)?

    override func viewDidLoad() {
        super.viewDidLoad()
        // The chat's background, not the system's: the list ends at the composer, so below it — the
        // home-indicator strip while the keyboard is down — only the screen itself draws
        // (ENG-58532). The list's colour is adaptive, so it follows light and dark on its own.
        view.backgroundColor = messageList.backgroundColor
        clearNavigationBar()
        // The list first and full-bleed, the bars over it.
        addChild(listContainer)
        topStack.addArrangedSubview(header)
        [messageListContainer, topStack, composer].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview($0)
        }
        listContainer.didMove(toParent: self)
        if #available(iOS 26.0, *) {
            topStack.addInteraction(listEdgeElement(.top))
            bottomEdgeElement = listEdgeElement(.bottom)
        }
        NSLayoutConstraint.activate([
            messageListContainer.topAnchor.constraint(equalTo: view.topAnchor),
            messageListContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            messageListContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            // To the composer's bottom, which is the keyboard's top: the rows pass under the
            // composer, never under the keyboard — `.safeAreaInset(edge: .bottom)` keeps the
            // SwiftUI list clear of it the same way.
            messageListContainer.bottomAnchor.constraint(equalTo: composer.bottomAnchor),

            topStack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            // The bars inside the safe area: in an iOS 26 split the detail column runs under the
            // floating sidebar, and in iPhone landscape under the notch. v5 pinned them to the edges
            // (`MessagesVC.swift:446-455`) — deviation, sample-apps status.md. The list stays
            // full-bleed: the table insets its rows by the safe area itself.
            topStack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            topStack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),

            composer.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            composer.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            composer.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
        ])
    }

    /// The clear navigation bar adds its height to this screen's safe area, which is where the
    /// header starts. Taken back off, the header keeps its place under the status bar and the bar
    /// lies over it; it has no items, so every touch reaches the header.
    ///
    /// iOS 26 and later only. Before iOS 26 the bar takes the touches across its whole frame, items
    /// or not, so lying over the header it swallowed the back button's tap (ENG-58553). There the
    /// safe area keeps the bar's height: the header starts below the bar, which
    /// ``clearNavigationBar()`` paints in the header's colour.
    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        guard #available(iOS 26.0, *) else { return }
        var barHeight: CGFloat = 0
        if let navigation = navigationController, !navigation.isNavigationBarHidden {
            barHeight = navigation.navigationBar.frame.height
        }
        if additionalSafeAreaInsets.top != -barHeight { additionalSafeAreaInsets.top = -barHeight }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let element = bottomEdgeElement, element.view !== bottomBar {
            element.view?.removeInteraction(element)
            bottomBar.addInteraction(element)
        }
        let container = messageListContainer
        // What the container already inherits from the screen — the status bar and the home
        // indicator. Taking the additional insets back off is what keeps this from feeding on
        // itself: `safeAreaInsets` is the sum of the two.
        let added = listContainer.additionalSafeAreaInsets
        let inherited = container.safeAreaInsets
        let headerBottom = view.convert(topStack.frame, to: container).maxY
        let composerTop = view.convert(bottomBar.frame, to: container).minY
        let insets = UIEdgeInsets(
            top: max(0, headerBottom - (inherited.top - added.top)),
            left: 0,
            bottom: max(0, container.bounds.maxY - composerTop - (inherited.bottom - added.bottom)),
            right: 0)
        guard added != insets else { return }
        listContainer.additionalSafeAreaInsets = insets
    }

    /// The header is the bar. The navigation bar stays, empty and clear: a hidden bar comes back
    /// when the pop starts and is drawn across both screens, so the list's search field showed over
    /// the chat during the swipe back (ENG-58003). A bar that stays cross-fades to the list's with
    /// the transition.
    ///
    /// Before iOS 26 the header starts below the bar (``viewWillLayoutSubviews()``), so the bar is
    /// the band above it: opaque, in the header's own background, with no hairline between the two
    /// (ENG-58553).
    private func clearNavigationBar() {
        let appearance = UINavigationBarAppearance()
        if #available(iOS 26.0, *) {
            appearance.configureWithTransparentBackground()
        } else {
            appearance.configureWithOpaqueBackground()
            appearance.backgroundColor = header.style.backgroundColor ?? header.theme.background1
            appearance.shadowColor = .clear
        }
        navigationItem.standardAppearance = appearance
        navigationItem.scrollEdgeAppearance = appearance
        navigationItem.compactAppearance = appearance
        navigationItem.compactScrollEdgeAppearance = appearance
        navigationItem.title = ""
        navigationItem.largeTitleDisplayMode = .never
        navigationItem.hidesBackButton = true
    }

    /// Makes a bar the list's scroll edge element on `edge`: the table's edge effect reaches under
    /// the bar, over its full height, in the style the list sets (soft), so the rows fade behind
    /// the header and the composer. Without it the effect stopped at the bars' edge and the rows
    /// stayed crisp under them (ENG-57718). The inset feed above stays: it keeps the first and
    /// last rows clear of the bars.
    @available(iOS 26.0, *)
    private func listEdgeElement(_ edge: UIRectEdge) -> UIScrollEdgeElementContainerInteraction {
        let element = UIScrollEdgeElementContainerInteraction()
        element.scrollView = messageList.tableView
        element.edge = edge
        return element
    }
}

/// The list, full-bleed, in a controller of its own so the chat screen can hand it the bars'
/// heights as `additionalSafeAreaInsets` — UIKit's `.safeAreaInset`. The list turns that safe
/// area into the table's content inset, so the rows pass under the chrome and still come to rest
/// clear of it, and pins its sticky date and new-message indicator to the same edges.
/// An integrator composing their own screen does the same two things: span the screen, and give
/// the controller holding the list the bars' heights.
final class ListContainerViewController: UIViewController {

    let messageList = CometChatUIKit.CometChatMessageList()

    override func viewDidLoad() {
        super.viewDidLoad()
        messageList.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(messageList)
        NSLayoutConstraint.activate([
            messageList.topAnchor.constraint(equalTo: view.topAnchor),
            messageList.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            messageList.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            messageList.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }
}

/// **The chat's bar while I have blocked the user**, in place of the composer — the Kotlin master
/// app's `unblock_layout` (`activity_app_flow_messages.xml:60-125`) and v5's `MessagesVC.blockedView`:
/// "You have blocked this user" over an "Unblock User" card, with a spinner while it runs. The SwiftUI
/// twin is `ChatBlockedBar` (ChatScreen.swift).
final class ChatBlockedBarView: UIView {
    var user: CometChatSDK.User?

    private let theme = CometChatUIKitTheme.shared
    private let messageLabel = UILabel()
    private let button = UIButton(type: .system)
    private let spinner = UIActivityIndicatorView(style: .medium)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = theme.background1
        messageLabel.text = UserDetailsText.blockedBarMessage
        messageLabel.font = theme.bodyRegular
        messageLabel.textColor = theme.textSecondary
        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0
        var config = UIButton.Configuration.plain()
        var title = AttributedString(UserDetailsText.blockedBarButton)
        title.font = theme.bodyMedium
        title.foregroundColor = theme.textPrimary
        config.attributedTitle = title
        config.background.backgroundColor = theme.background4
        config.background.strokeColor = theme.strokeDark
        config.background.strokeWidth = 1
        config.background.cornerRadius = 8
        button.configuration = config
        button.addAction(UIAction { [weak self] _ in self?.unblock() }, for: .primaryActionTriggered)
        spinner.color = theme.iconTintSecondary
        spinner.hidesWhenStopped = true
        let stack = UIStackView(arrangedSubviews: [messageLabel, button])
        stack.axis = .vertical
        stack.spacing = 8
        [stack, spinner].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            addSubview($0)
        }
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            button.heightAnchor.constraint(greaterThanOrEqualToConstant: 40),
            spinner.centerXAnchor.constraint(equalTo: button.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: button.centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Android's `MessagesViewModel.unblockUser`: success puts `UserUnblocked` on the bus, which
    /// brings the composer back; a failure leaves the bar, as on Android.
    private func unblock() {
        guard let user else { return }
        button.isEnabled = false
        button.configuration?.attributedTitle?.foregroundColor = .clear
        spinner.startAnimating()
        Task { [weak self] in
            _ = await UserDetailsActions.unblock(user)
            guard let self else { return }
            self.spinner.stopAnimating()
            self.button.isEnabled = true
            self.button.configuration?.attributedTitle?.foregroundColor = self.theme.textPrimary
        }
    }
}
