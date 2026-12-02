import UIKit
import AppSupport
import CometChatSDK
import CometChatUIKit

/// An agent's chat — Android's `AIAssistantChatActivity`: the header (back, New Chat, History) on
/// top, the composer at the bottom pinned to the keyboard, the message list **under both**, with
/// attachments, voice and stickers hidden. History opens as the apps' bottom sheet; a row opens
/// that conversation and New Chat a fresh one, both in this chat's place.
///
/// The list spans the whole screen and the bars' heights reach it as safe area — UIKit's
/// `.safeAreaInset` is `additionalSafeAreaInsets` on the controller whose view is inset, hence
/// ``ListContainerViewController``, a child holding the list. On iOS 26 each bar is also the
/// list's scroll edge element on its edge (`UIScrollEdgeElementContainerInteraction`), so the rows
/// fade softly behind it — the twin of the SwiftUI screen's `safeAreaBar`s.
final class AIChatViewController: UIViewController {

    private let agent: CometChatSDK.User
    /// The conversation's root message — a chat-history row; `nil` is the greeting of a new one.
    private let conversation: BaseMessage?

    private let header = CometChatMessageHeader()
    private let listContainer = ListContainerViewController()
    private let composer = CometChatMessageComposer()

    init(agent: CometChatSDK.User, conversation: BaseMessage? = nil) {
        self.agent = agent
        self.conversation = conversation
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        clearNavigationBar()
        addChild(listContainer)
        let list = listContainer.view!
        [list, header, composer].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview($0)
        }
        listContainer.didMove(toParent: self)
        if #available(iOS 26.0, *) {
            header.addInteraction(listEdgeElement(.top))
            composer.addInteraction(listEdgeElement(.bottom))
        }
        NSLayoutConstraint.activate([
            list.topAnchor.constraint(equalTo: view.topAnchor),
            list.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            list.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            // To the composer's bottom, which is the keyboard's top: the rows pass under the
            // composer, never under the keyboard.
            list.bottomAnchor.constraint(equalTo: composer.bottomAnchor),

            header.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            header.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),

            composer.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            composer.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            composer.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
        ])

        listContainer.messageList.startFromUnreadMessages = true
        listContainer.messageList.set(user: agent, parentMessage: conversation)
        header.set(user: agent)
        // The UIKit header hides back by default, and never pops by itself.
        header.hideBackButton = false
        header.set(onBack: { [weak self] in self?.navigationController?.popViewController(animated: true) })
        // The two bar buttons the header shows for an agent only.
        header.onAiNewChatClicked = { [weak self] agent in self?.replaceConversation(with: nil, agent: agent) }
        header.onAiChatHistoryClicked = { [weak self] agent in self?.openChatHistory(of: agent) }
        composer.set(user: agent)
        // A conversation's replies go to its thread.
        if let conversation { composer.set(parentMessageId: conversation.id) }
        composer.hideAttachmentButton = true
        composer.hideVoiceRecordingButton = true
        composer.hideStickersButton = true
    }

    /// The AI assistant's chat history (`CometChatAIAssistantChatHistory`) as the apps' bottom
    /// sheet, in a navigation controller, which carries the history's title and close button.
    private func openChatHistory(of agent: CometChatSDK.User) {
        let history = CometChatAIAssistantChatHistory()
            .set(user: agent)
            .set(onClose: { [weak self] in self?.dismiss(animated: true) })
            .set(onNewChatClick: { [weak self] in
                self?.dismiss(animated: true) { self?.replaceConversation(with: nil, agent: agent) }
            })
            .set(onMessageClicked: { [weak self] picked in
                self?.dismiss(animated: true) { self?.replaceConversation(with: picked, agent: agent) }
            })
        presentBottomSheet(UINavigationController(rootViewController: history))
    }

    /// This chat gives way to the agent's chat at `conversation`: back still returns to the list.
    private func replaceConversation(with conversation: BaseMessage?, agent: CometChatSDK.User) {
        guard let navigation = navigationController else { return }
        let chat = AIChatViewController(agent: agent, conversation: conversation)
        navigation.setViewControllers(navigation.viewControllers.dropLast() + [chat], animated: true)
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        composer.handleWindowSizeTransition(to: size, with: coordinator)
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
        let container = listContainer.view!
        // What the container already inherits from the screen — the status bar and the home
        // indicator. Taking the additional insets back off keeps this from feeding on itself.
        let added = listContainer.additionalSafeAreaInsets
        let inherited = container.safeAreaInsets
        let headerBottom = view.convert(header.frame, to: container).maxY
        let composerTop = view.convert(composer.frame, to: container).minY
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
    /// the bar, over its full height, so the rows fade behind the header and the composer. Without
    /// it the effect stopped at the bars' edge and the rows stayed crisp under them (ENG-57779).
    /// The inset feed above stays: it keeps the first and last rows clear of the bars.
    @available(iOS 26.0, *)
    private func listEdgeElement(_ edge: UIRectEdge) -> UIScrollEdgeElementContainerInteraction {
        let element = UIScrollEdgeElementContainerInteraction()
        element.scrollView = listContainer.messageList.tableView
        element.edge = edge
        return element
    }
}

/// The list, full-bleed, in a controller of its own so the chat screen can hand it the bars'
/// heights as `additionalSafeAreaInsets`. The list turns that safe area into the table's content
/// inset, so the rows pass under the chrome and still come to rest clear of it.
final class ListContainerViewController: UIViewController {

    let messageList = CometChatMessageList()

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
