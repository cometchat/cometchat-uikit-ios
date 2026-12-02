import UIKit
import CometChatSDK
import CometChatCore

/// **The Call Log details screen, natively in UIKit** — pushed from `CometChatCallLogs`'
/// `set(goToCallLogDetail:)`. Android's Kit has none (plan D11); the layout is v5's sample screen
/// (`CallLogDetailsVC.swift`): the header 7 below the safe area, 20 · the call's info card, 12 ·
/// the Participants / Recording / History tabs, swipeable, over the tab's page.
///
/// Owns a `CallLogDetailsStore` — the counterpart's lookup and the History tab's paging, the same
/// store the SwiftUI screen renders:
///
/// * **The header** is the UIKit `CometChatMessageHeader` for the log's user or group, with its
///   call buttons; `set(onVoiceCallClick:)` / `set(onVideoCallClick:)` go to them, as on the
///   chat's header. Until the lookup lands it is drawn from the log's own name and avatar.
/// * **Play** opens the recording in `AVPlayerViewController`, full screen.
/// * **Download** saves the recording to `Documents/`, then offers it in the share sheet.
///
/// `set(onError:)` hears a failed lookup and a failed History page.
///
/// ```swift
/// calls.set(goToCallLogDetail: { log, _, _ in
///     navigationController?.pushViewController(CometChatCallLogDetails(callLog: log), animated: true)
/// })
/// ```
@objc(CometChatCallLogDetails)
open class CometChatCallLogDetails: UIViewController {

    // MARK: - Style

    /// The default every new screen copies.
    @objc public static var style = CometChatCallLogDetailsStyle()
    @objc public var style = CometChatCallLogDetails.style.copied() { didSet { if isViewLoaded { setupStyle() } } }
    @objc public var theme = CometChatUIKitTheme.shared { didSet { if isViewLoaded { setupStyle() } } }

    // MARK: - Data

    public let callLogDetailsStore: CallLogDetailsStore
    /// The log the screen shows.
    public var callLog: ChatCallLog { callLogDetailsStore.callLog }

    // MARK: - Visibility (v5's names)

    @objc open var hideNavigationBar = false
    /// Shown by default — the screen is pushed (surface.md §5.1).
    @objc open var hideBackButton = false { didSet { if isViewLoaded { applyBackButton() } } }

    // MARK: - Views

    /// The counterpart's header, with its call buttons.
    @objc public let messageHeader = CometChatMessageHeader(frame: .zero)
    let infoCard = CallLogInfoCardView()
    let tabBar = CallLogDetailsTabBar()
    let pager = UIScrollView()
    private let pages = UIStackView()
    let participants: CallLogParticipantsViewController
    let recordingsTab: CallLogRecordingsViewController
    let historyTab: CallLogHistoryViewController
    /// Play and download — the recording's player and the share sheet.
    let recordings = CallRecordingUIActions()
    private(set) var selectedPage: CallLogDetailsPage = .participants

    private var onBackHandler: (() -> Void)?
    private var onErrorHandler: ((NSError) -> Void)?
    private var laidOutPagerWidth: CGFloat = 0

    private var look: CallLogDetailsLook { CallLogDetailsLook(style: style, theme: theme) }

    // MARK: - Init

    /// - Parameters:
    ///   - callLog: the row the screen is about.
    ///   - callLogDetailsStore: inject one to seed state or share it. By default the screen's own,
    ///     for `callLog`.
    public init(callLog: ChatCallLog, callLogDetailsStore: CallLogDetailsStore? = nil) {
        let store = callLogDetailsStore ?? CallLogDetailsStore(callLog: callLog)
        self.callLogDetailsStore = store
        let look = CallLogDetailsLook(style: CometChatCallLogDetails.style, theme: .shared)
        participants = CallLogParticipantsViewController(look: look)
        recordingsTab = CallLogRecordingsViewController(look: look)
        historyTab = CallLogHistoryViewController(history: store.history, look: look)
        super.init(nibName: nil, bundle: nil)
    }

    /// Not supported: the screen needs a log.
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported; use init(callLog:)") }

    // MARK: - Lifecycle

    open override func viewDidLoad() {
        super.viewDidLoad()
        title = title ?? CometChatStrings.callLogDetailTitle
        // v5's large title (`CallLogDetailsVC.swift`:269-270); the bar shows it inline in compact
        // height by itself, as v5 does in landscape.
        navigationItem.largeTitleDisplayMode = .always
        buildUI()
        setupStyle()
        applyBackButton()
        recordings.present = { [weak self] controller in
            // A popover the action did not anchor still needs a source on iPad.
            if let popover = controller.popoverPresentationController, popover.sourceView == nil {
                popover.sourceView = self?.view
            }
            self?.present(controller, animated: true)
        }
        recordingsTab.onPlay = { [weak self] in self?.recordings.play($0) }
        recordingsTab.onDownload = { [weak self] in
            guard let self else { return }
            recordings.download($0, from: $1, marking: callLogDetailsStore)
        }
        callLogDetailsStore.onError = { [weak self] in self?.report($0) }
        callLogDetailsStore.history.onError = { [weak self] in self?.report($0) }
        showPages()
        observeStore()
        callLogDetailsStore.start()
    }

    open override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if hideNavigationBar { navigationController?.setNavigationBarHidden(true, animated: false) }
        // v5 turns large titles on in its host's bar too (`CallLogDetailsVC.swift`:269).
        navigationController?.navigationBar.prefersLargeTitles = true
    }

    /// Keeps the selected tab's page in view when the width changes — and puts it there at first,
    /// which a right-to-left layout needs: its first page is at the far end.
    open override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard pager.bounds.width > 0, pager.bounds.width != laidOutPagerWidth else { return }
        laidOutPagerWidth = pager.bounds.width
        pager.layoutIfNeeded()
        pager.contentOffset = CGPoint(x: pageView(selectedPage).frame.minX, y: 0)
    }

    /// **Override point**: the header, the info card, the tabs and the paged tab content.
    @objc open func buildUI() {
        messageHeader.hideBackButton = true
        // Page content here, not the screen's bar: v5's one row, not the chat screen's three
        // floating elements (ENG-57382, decision 4) — set first, so the dressing below lands on it.
        messageHeader.usesRowLayout = true
        // v5's flat header, never a glass band (CLD-14).
        messageHeader.chromeRenderPath = .fallback
        messageHeader.hideVideoCallButton = false
        messageHeader.hideVoiceCallButton = false
        dressHeader()
        messageHeader.accessibilityIdentifier = "cometchat.callLogDetails.header"
        messageHeader.set(onError: { [weak self] exception in
            self?.report(CometChatError(code: exception.errorCode, message: exception.errorDescription))
        })
        pager.isPagingEnabled = true
        pager.showsHorizontalScrollIndicator = false
        pager.alwaysBounceVertical = false
        pager.delegate = self
        pages.axis = .horizontal
        pages.distribution = .fillEqually
        tabBar.onSelect = { [weak self] page in self?.scroll(to: page, animated: true) }

        for v in [messageHeader, infoCard, tabBar, pager, pages] as [UIView] {
            v.translatesAutoresizingMaskIntoConstraints = false
        }
        view.addSubview(messageHeader)
        view.addSubview(infoCard)
        view.addSubview(tabBar)
        view.addSubview(pager)
        pager.addSubview(pages)
        NSLayoutConstraint.activate([
            messageHeader.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 7),
            messageHeader.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            messageHeader.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            messageHeader.heightAnchor.constraint(greaterThanOrEqualToConstant: 65),
            infoCard.topAnchor.constraint(equalTo: messageHeader.bottomAnchor, constant: 20),
            infoCard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 10),
            infoCard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -10),
            tabBar.topAnchor.constraint(equalTo: infoCard.bottomAnchor, constant: 12),
            tabBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            pager.topAnchor.constraint(equalTo: tabBar.bottomAnchor),
            pager.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pager.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            pager.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            pages.topAnchor.constraint(equalTo: pager.contentLayoutGuide.topAnchor),
            pages.bottomAnchor.constraint(equalTo: pager.contentLayoutGuide.bottomAnchor),
            pages.leadingAnchor.constraint(equalTo: pager.contentLayoutGuide.leadingAnchor),
            pages.trailingAnchor.constraint(equalTo: pager.contentLayoutGuide.trailingAnchor),
            pages.heightAnchor.constraint(equalTo: pager.frameLayoutGuide.heightAnchor),
        ])
        for tab in [participants, recordingsTab, historyTab] as [UIViewController] {
            addChild(tab)
            tab.view.translatesAutoresizingMaskIntoConstraints = false
            pages.addArrangedSubview(tab.view)
            tab.view.widthAnchor.constraint(equalTo: pager.frameLayoutGuide.widthAnchor).isActive = true
            tab.didMove(toParent: self)
        }
    }

    /// The header as v5 dresses it on this screen (`CallLogDetailsVC.swift`:27-91): the status
    /// line shown, a 60-pt avatar, the name in Heading4 medium, the status in Body regular, and
    /// each call button boxed — a 1-pt `strokeDefault` stroke, radius 8, 8 inside. Fills only
    /// what `messageHeader.style` leaves unset, so a host's own header style still wins.
    private func dressHeader() {
        let header = messageHeader.style, look = self.look
        if header.titleTextFont == nil { header.titleTextFont = look.headerTitleFont }
        if header.subtitleTextFont == nil { header.subtitleTextFont = look.headerSubtitleFont }
        if header.avatarStyle.size <= 0 { header.avatarStyle.size = CallLogDetailsLook.headerAvatarSize }
        // v5 seats its 60-pt avatar in the 65-pt row: 2.5 above and below, not the header's 5.
        messageHeader.verticalInset = max(0, (CallLogDetailsLook.headerHeight - header.avatarStyle.size) / 2)
        let buttons = messageHeader.callButtons.style
        for button in [buttons.voiceCallButtonStyle, buttons.videoCallButtonStyle] {
            if button.strokeWidth <= 0 { button.strokeWidth = CallLogDetailsLook.callButtonStrokeWidth }
            if button.strokeColor == nil { button.strokeColor = look.callButtonStroke }
            if button.cornerRadius <= 0 { button.cornerRadius = CallLogDetailsLook.callButtonCornerRadius }
            if button.buttonPadding <= 0 { button.buttonPadding = CallLogDetailsLook.callButtonPadding }
        }
        messageHeader.style = header
    }

    /// **Override point**: applies the style.
    @objc open func setupStyle() {
        let look = self.look
        view.backgroundColor = look.background
        pager.backgroundColor = look.background
        tabBar.apply(look)
        infoCard.configure(callLog, look: look)
        participants.show(callLog, look: look)
        recordingsTab.show(callLog, look: look)
        historyTab.apply(look)
        navigationItem.leftBarButtonItems?.forEach { $0.tintColor = look.barItemsTint }
    }

    private func showPages() {
        infoCard.configure(callLog, look: look)
        participants.show(callLog, look: look)
        recordingsTab.show(callLog, look: look)
        tabBar.select(selectedPage)
        renderHeader()
    }

    /// The Kit draws the back button when it is shown, so `onBack` can replace it; the system's is
    /// then hidden — the list screens' rule.
    private func applyBackButton() {
        navigationItem.hidesBackButton = true
        guard !hideBackButton else { navigationItem.leftBarButtonItems = nil; return }
        let item = UIBarButtonItem(image: UIImage(systemName: "chevron.backward"), style: .plain,
                                   target: self, action: #selector(backTapped))
        item.tintColor = look.barItemsTint
        item.accessibilityLabel = CometChatStrings.goBack
        item.accessibilityIdentifier = "cometchat.callLogDetails.back"
        navigationItem.leftBarButtonItems = [item]
    }

    /// `onBack`, else pop — or dismiss, when the screen is the first of a presented stack.
    @objc private func backTapped() {
        if let onBackHandler { onBackHandler(); return }
        if let navigationController, navigationController.viewControllers.first !== self {
            navigationController.popViewController(animated: true)
        } else {
            dismiss(animated: true)
        }
    }

    // MARK: - The header

    /// Bridges `@Observable` into UIKit — re-armed after every change, because
    /// `withObservationTracking` fires once.
    private func observeStore() {
        renderHeader()
        recordingsTab.showDownloading(callLogDetailsStore.downloadingRecordings)
        withObservationTracking {
            _ = callLogDetailsStore.user
            _ = callLogDetailsStore.group
            _ = callLogDetailsStore.downloadingRecordings
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeStore() }
        }
    }

    /// The header's subject: the looked-up user or group, or — until it lands — one built from
    /// the log, which is all a call needs (a uid or a guid). v5's details row is the avatar, the
    /// name and the call buttons (`CallLogDetailsVC.swift`:279-298).
    private func renderHeader() {
        let party = callLog.counterpart
        if party.isGroup {
            if let group = callLogDetailsStore.group {
                if messageHeader.group !== group { messageHeader.set(group: group) }
            } else if messageHeader.group == nil {
                messageHeader.set(group: Self.group(party))
            }
        } else {
            if let user = callLogDetailsStore.user {
                if messageHeader.user !== user { messageHeader.set(user: user) }
            } else if messageHeader.user == nil {
                messageHeader.set(user: Self.user(party))
            }
        }
        // Until the lookup lands the subject is built from the log, which knows no member count or
        // presence: its subtitle would read "0 Member" or a stale status, so none is drawn. v5 and
        // Android look the subject up before opening the screen and never show one.
        let placeholder = party.isGroup ? callLogDetailsStore.group == nil : callLogDetailsStore.user == nil
        if messageHeader.hidesSubtitle != placeholder { messageHeader.hidesSubtitle = placeholder }
        let hideCalls = Self.hidesCallButtons(for: callLogDetailsStore.user)
        if messageHeader.hideVoiceCallButton != hideCalls { messageHeader.hideVoiceCallButton = hideCalls }
        if messageHeader.hideVideoCallButton != hideCalls { messageHeader.hideVideoCallButton = hideCalls }
    }

    /// Android's details screen drops both call buttons when either side has blocked the other
    /// (`CallDetailsActivity.kt`:83-87); v5 drops them when the user is blocked by me.
    static func hidesCallButtons(for user: CometChatSDK.User?) -> Bool {
        guard let user else { return false }
        return user.blockedByMe || user.hasBlockedMe
    }

    static func user(_ party: ChatCallParty) -> CometChatSDK.User {
        let user = CometChatSDK.User(uid: party.id, name: party.name)
        user.avatar = party.avatarURL?.absoluteString
        return user
    }

    static func group(_ party: ChatCallParty) -> CometChatSDK.Group {
        let group = CometChatSDK.Group(guid: party.id, name: party.name, groupType: .public, password: nil)
        group.icon = party.avatarURL?.absoluteString
        return group
    }

    // MARK: - Tabs

    /// Scrolls the pager to `page`'s view — by its frame, so a right-to-left layout's reversed
    /// order is followed.
    func scroll(to page: CallLogDetailsPage, animated: Bool) {
        selectedPage = page
        tabBar.select(page)
        view.layoutIfNeeded()
        pager.setContentOffset(CGPoint(x: pageView(page).frame.minX, y: 0), animated: animated)
    }

    private func pageView(_ page: CallLogDetailsPage) -> UIView {
        [participants, recordingsTab, historyTab][page.rawValue].view
    }

    private func report(_ error: CometChatError) {
        onErrorHandler?(error.callNSError)
    }
}

extension CometChatCallLogDetails: UIScrollViewDelegate {
    /// A swipe settles on a page: its tab is selected.
    public func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        guard scrollView === pager else { return }
        let x = scrollView.contentOffset.x
        guard let page = CallLogDetailsPage.allCases.first(where: { abs(pageView($0).frame.minX - x) < 1 })
        else { return }
        selectedPage = page
        tabBar.select(page)
    }
}

// MARK: - Fluent configuration (v5's names)

extension CometChatCallLogDetails {

    /// The back button. Unset, the screen pops — or dismisses, when it was presented.
    @discardableResult
    @objc public func set(onBack: @escaping () -> Void) -> Self {
        self.onBackHandler = onBack; return self
    }

    /// A failed lookup of the counterpart, a failed History page, a header failure.
    @discardableResult
    @objc public func set(onError: @escaping (NSError) -> Void) -> Self {
        self.onErrorHandler = onError; return self
    }

    /// The header's voice button. Unset, the header's call buttons start the call themselves.
    @discardableResult
    @objc public func set(onVoiceCallClick: @escaping (CometChatSDK.User?, CometChatSDK.Group?) -> Void) -> Self {
        messageHeader.set(onVoiceCallClick: onVoiceCallClick)
        return self
    }

    /// The header's video button. Unset, the header's call buttons start the call themselves.
    @discardableResult
    @objc public func set(onVideoCallClick: @escaping (CometChatSDK.User?, CometChatSDK.Group?) -> Void) -> Self {
        messageHeader.set(onVideoCallClick: onVideoCallClick)
        return self
    }

    @discardableResult
    @objc public func set(style: CometChatCallLogDetailsStyle) -> Self {
        self.style = style; return self
    }
}
