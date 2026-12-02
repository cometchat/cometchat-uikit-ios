import UIKit
import AppSupport
import CometChatSDK
import CometChatUIKit
import CometChatCore

/// A thread, in UIKit — the Sample's, not the Kit's (batch plan §6.1 A7). v5's `ThreadedMessagesVC`
/// and the Kotlin master app's `ThreadMessageActivity`: "Thread" over the conversation name in the bar
/// with the Sample's own bell, the parent above the replies, the composer on the thread. Pushed by
/// `UIKitChatViewController` on `onThreadRepliesClick`. The SwiftUI twin is `ThreadScreen`.
///
/// The parent is `parentMessage`, not `parent` as threadheader/CometChatUIKit.md §9 sketches it:
/// `UIViewController.parent` is taken.
final class ThreadViewController: UIKitChatLayoutViewController {

    let parentMessage: BaseMessage
    let user: CometChatSDK.User?
    let group: CometChatSDK.Group?
    /// A message inside the thread to land on — a search hit (TVC `:162-167`).
    let goToMessageID: Int?
    /// The strip — under the header, above the replies (the layout base's `topStack`).
    let threadHeader = CometChatUIKit.CometChatThreadHeader()
    /// The Sample's bar bell — no Kit bell (§6.1 A7).
    let bell = ThreadBarBellButton()
    /// While I have blocked the other person, in place of the composer — the main chat's bar.
    private lazy var blockedBar = ChatBlockedBarView()
    /// Whether I have blocked the other person, now: the opening state, the SDK again, and every
    /// block and unblock after (``ThreadBlock``). A group thread has no user and is never blocked.
    private let block: ThreadBlock
    /// Stores for the seeded route (`--threadheader-uikit`); the live screen makes its own.
    private let seeded: ((ThreadViewController) -> Void)?

    init(parentMessage: BaseMessage, user: CometChatSDK.User?, group: CometChatSDK.Group?, goToMessageID: Int? = nil,
         seeded: ((ThreadViewController) -> Void)? = nil) {
        self.parentMessage = parentMessage
        self.user = user
        self.group = group
        self.goToMessageID = goToMessageID
        self.seeded = seeded
        block = ThreadBlock(user: user)
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = CometChatUIKitTheme.shared.background1
        seeded?(self)

        // The bar — TVC `:30-43`: "Thread" over the name; calls off; back pops.
        let theme = CometChatUIKitTheme.shared
        header.set(titleView: { _, _ in Self.label("Thread", font: theme.heading4Bold, color: theme.textPrimary) })
        header.set(subtitleView: { user, group in
            Self.label(user?.name ?? group?.name ?? "", font: theme.caption1Regular, color: theme.textSecondary)
        })
        header.set(trailView: { [bell] _, _ in bell })
        header.hideVoiceCallButton = true
        header.hideVideoCallButton = true
        header.hideBackButton = !showsSplitBack
        header.set(onBack: { [weak self] in self?.navigationController?.popViewController(animated: true) })
        bell.configure(parent: parentMessage, presenter: self)

        // The strip — TVC `:79-90`, MAK `:233-235`: the bell is in the bar, so the strip's stays hidden.
        threadHeader.set(parentMessage: parentMessage).set(controller: self)
        threadHeader.set(hideThreadSubscriptionButton: true)
        topStack.addArrangedSubview(threadHeader)

        // The list and the composer — TVC `:92-131`: the thread, then the chat.
        if let user {
            header.set(user: user)
            messageList.set(user: user, parentMessage: parentMessage)
            composer.set(user: user)
        } else if let group {
            header.set(group: group)
            messageList.set(group: group, parentMessage: parentMessage)
            composer.set(group: group)
        }
        composer.set(parentMessageId: parentMessage.id)
        // "Message Privately": the sender's one-to-one chat, pushed over the thread, as the chat
        // pushes it (UIKitChatViewController.swift).
        messageList.set(onMessagePrivately: { [weak self] user in
            self?.navigationController?.pushViewController(UIKitChatViewController(user: user, group: nil), animated: true)
        })
        if let goToMessageID { messageList.goToMessage(withId: goToMessageID) }
        if let user { followBlock(of: user) }
    }

    /// The main chat's blocked bar in place of the composer, while I have blocked the other person
    /// (TVC `:231-235`) — and back to the composer on an unblock, as the chat does. The bar sits where
    /// the composer does, over the keyboard, and is what the list's bottom inset follows.
    private func followBlock(of user: CometChatSDK.User) {
        blockedBar.user = user
        blockedBar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(blockedBar)
        NSLayoutConstraint.activate([
            blockedBar.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            blockedBar.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            blockedBar.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
        ])
        applyBlock(block.isBlockedByMe)
        block.onChange = { [weak self] in self?.applyBlock($0) }
        block.start()
    }

    private func applyBlock(_ blockedByMe: Bool) {
        blockedBar.isHidden = !blockedByMe
        composer.isHidden = blockedByMe
        view.setNeedsLayout()
    }

    override var bottomBar: UIView { composer.isHidden ? blockedBar : composer }

    private static func label(_ text: String, font: UIFont, color: UIColor) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = font
        label.textColor = color
        label.adjustsFontForContentSizeCategory = true
        return label
    }
}

/// The thread screen's top-bar bell — **the Sample's own**, as every Kotlin app builds its own (MAK
/// `:300-350`). Over Core's public `CometChatThreadSubscription` and `CometChatEvents.threadEvents`,
/// with v5's look (the strip's glyphs, tints and 24 pt box) and a 44 pt hit area. Nothing here is Kit
/// API; the SwiftUI twin is `ThreadBarBell`.
final class ThreadBarBellButton: UIButton {
    private var parent: BaseMessage?
    private weak var presenter: UIViewController?
    private var events: Task<Void, Never>?

    convenience init() {
        self.init(type: .system)
        // The strip's glyph: an unconfigured symbol at the system's 17 pt, in a 24 pt box.
        setPreferredSymbolConfiguration(UIImage.SymbolConfiguration(pointSize: 17), forImageIn: .normal)
        addTarget(self, action: #selector(tapped), for: .touchUpInside)
    }

    func configure(parent: BaseMessage, presenter: UIViewController) {
        self.parent = parent
        self.presenter = presenter
        isHidden = !CometChatThreadSubscription.isAvailableForThread(parent)    // MAK :303-306
        guard !isHidden else { return }
        render(subscribed: parent.threadSubscribed)                            // MAK :308-309
        events?.cancel()
        let stream = CometChatEvents.shared.threadEvents
        events = Task { @MainActor [weak self] in                              // MAK :328-338
            for await event in stream {
                guard case let .subscriptionChanged(id, value) = event, id == parent.id else { continue }
                parent.threadSubscribed = value                                // stamp the held parent
                self?.render(subscribed: value)
            }
        }
    }

    deinit { events?.cancel() }

    /// Core owns the debounce, in-flight lock, optimistic publish and revert; the optimistic flip
    /// reaches this bell through the bus above (MAK :312-313).
    @objc private func tapped() {
        guard let parent else { return }
        Task { @MainActor [weak self] in
            guard let result = await CometChatThreadSubscription.toggle(parent,
                                                                        currentlySubscribed: parent.threadSubscribed)
            else { return }                                                    // refused — nothing
            let text: String
            switch result {
            case .success(_, let now): text = now ? CometChatStrings.threadSubscribedToast
                                                  : CometChatStrings.threadUnsubscribedToast
            case .failure: text = CometChatStrings.threadSubscriptionFailed
            }
            CometChatToast.show(CometChatToastMessage(text), on: self?.presenter)
        }
    }

    private func render(subscribed: Bool) {                                   // MAK :341-350, v5's look
        let theme = CometChatUIKitTheme.shared
        setImage(UIImage(systemName: subscribed ? "bell.slash" : "bell")?.withRenderingMode(.alwaysTemplate),
                 for: .normal)
        tintColor = subscribed ? theme.iconTintHighlight : theme.iconTintPrimary
        accessibilityLabel = subscribed ? CometChatStrings.threadMute : CometChatStrings.threadUnmute
    }

    override var intrinsicContentSize: CGSize { CGSize(width: 24, height: 24) }
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {   // 44 × 44 hit area
        bounds.insetBy(dx: -10, dy: -10).contains(point)
    }
}
