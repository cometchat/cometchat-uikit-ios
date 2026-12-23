import UIKit
import AppSupport
import CometChatSDK
import CometChatUIKit
import CometChatCore

/// The UIKit toolkit's User Details — v5's `UserDetailsViewController` (`uikit-ios@0ae93423b`,
/// master-app `DetailsPage/`), with the Kotlin master app's behaviour (`UserDetailsActivity`,
/// `uikit-android@fd4ae7b16`). Pushed from the chat header's "View details" on a one-to-one chat.
/// Real UIKit — no SwiftUI below this point. The SwiftUI twin is `UserDetailsScreen`
/// (UserDetailsScreen.swift); both draw UserDetailsViewModel.swift, and what both say and call is
/// UserDetailsSDK.swift.
final class UserDetailsViewController: UIViewController {

    private let model: UserDetailsViewModel
    var user: CometChatSDK.User { model.user }
    /// The conversation Delete Chat deletes; no row while there is none.
    var conversation: CometChatSDK.Conversation? { model.conversation }
    /// A tapped pinned message: back to the chat underneath, at the message (v5 `:305-321`).
    var onPinnedMessage: ((CometChatSDK.BaseMessage) -> Void)?

    private let theme = CometChatUIKitTheme.shared

    private let scrollView = UIScrollView()
    private let stack = UIStackView()
    private let banner = UIView()
    private let bannerLabel = UILabel()
    private let avatar = CometChatAvatar()
    private let nameLabel = UILabel()
    private let statusLabel = UILabel()
    private let callStack = UIStackView()
    private lazy var voiceTile = callTile(UserDetailsText.voice, symbol: "phone", kind: .voice, id: "voice")
    private lazy var videoTile = callTile(UserDetailsText.video, symbol: "video", kind: .video, id: "video")
    private let separator = UIView()
    private let optionsStack = UIStackView()
    private lazy var pinnedRow = row(id: "pinned") { [weak self] in self?.openPinnedMessages() }
    private lazy var blockRow = row(id: "block") { [weak self] in
        guard let self else { return }
        self.confirm(self.user.blockedByMe ? .unblock : .block)
    }
    private lazy var deleteRow = row(id: "deleteChat") { [weak self] in self?.confirm(.deleteChat) }
    private let spinner = UIActivityIndicatorView(style: .large)

    /// - Parameters:
    ///   - conversation: the chat with the user, when the caller already has it. Fetched on opening
    ///     otherwise.
    ///   - seeded: a fixture screen for the UI tests — no fetch, no listener, no SDK.
    init(user: CometChatSDK.User, conversation: CometChatSDK.Conversation? = nil, seeded: Bool = false,
         now: @escaping () -> Date = Date.init) {
        model = UserDetailsViewModel(user: user, conversation: conversation, seeded: seeded, now: now)
        super.init(nibName: nil, bundle: nil)
        hidesBottomBarWhenPushed = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = UserDetailsText.title
        navigationItem.largeTitleDisplayMode = .always
        view.backgroundColor = theme.background1
        buildUI()
        render()
        model.onChange = { [weak self] in self?.render() }
        Task { [model] in await model.start() }
    }

    // v5 asks for large titles on this screen (`:213-217`); the chat underneath hides the bar.
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setNavigationBarHidden(false, animated: animated)
        navigationController?.navigationBar.prefersLargeTitles = true
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.navigationBar.prefersLargeTitles = false
    }

    deinit {
        MainActor.assumeIsolated { model.stop() }
    }

    // MARK: - Layout (v5 `:220-300`)

    private func buildUI() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = true
        view.addSubview(scrollView)
        stack.axis = .vertical
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            stack.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -20),
            stack.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
        ])

        // Android's blocked banner (`activity_user_details.xml:62-88`); v5 has none.
        let info = UIImageView(image: UIImage(systemName: "info.circle"))
        info.tintColor = theme.textPrimary
        info.setContentHuggingPriority(.required, for: .horizontal)
        bannerLabel.font = theme.bodyRegular
        bannerLabel.textColor = theme.textPrimary
        bannerLabel.numberOfLines = 0
        let bannerRow = UIStackView(arrangedSubviews: [info, bannerLabel])
        bannerRow.spacing = 16
        bannerRow.alignment = .center
        bannerRow.translatesAutoresizingMaskIntoConstraints = false
        banner.backgroundColor = theme.warning
        banner.addSubview(bannerRow)
        NSLayoutConstraint.activate([
            bannerRow.topAnchor.constraint(equalTo: banner.topAnchor, constant: 8),
            bannerRow.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 8),
            bannerRow.trailingAnchor.constraint(equalTo: banner.trailingAnchor, constant: -8),
            bannerRow.bottomAnchor.constraint(equalTo: banner.bottomAnchor, constant: -8),
        ])

        let avatarStyle = AvatarStyle()
        avatarStyle.textFont = theme.titleBold
        avatar.style = avatarStyle

        nameLabel.font = theme.heading2Medium
        nameLabel.textColor = theme.textPrimary
        nameLabel.textAlignment = .center
        nameLabel.numberOfLines = 3
        statusLabel.font = theme.caption1Regular
        statusLabel.textColor = theme.textSecondary
        statusLabel.textAlignment = .center

        callStack.axis = .horizontal
        callStack.distribution = .fillEqually
        callStack.spacing = 8
        callStack.addArrangedSubview(voiceTile)
        callStack.addArrangedSubview(videoTile)

        separator.backgroundColor = theme.strokeLight

        optionsStack.axis = .vertical
        optionsStack.alignment = .fill
        optionsStack.spacing = 20
        [pinnedRow, blockRow, deleteRow].forEach(optionsStack.addArrangedSubview)

        for view in [banner, avatar, nameLabel, statusLabel, callStack, separator, optionsStack] {
            stack.addArrangedSubview(view)
        }
        stack.setCustomSpacing(25, after: banner)
        stack.setCustomSpacing(12, after: avatar)
        stack.setCustomSpacing(3, after: nameLabel)
        stack.setCustomSpacing(20, after: statusLabel)
        stack.setCustomSpacing(20, after: callStack)
        stack.setCustomSpacing(20, after: separator)
        NSLayoutConstraint.activate([
            banner.widthAnchor.constraint(equalTo: stack.widthAnchor),
            // v5's 120 × 120 (`UserDetailsViewController.swift:19-30`).
            avatar.widthAnchor.constraint(equalToConstant: 120),
            avatar.heightAnchor.constraint(equalToConstant: 120),
            nameLabel.widthAnchor.constraint(lessThanOrEqualTo: stack.widthAnchor, constant: -40),
            callStack.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -120),
            callStack.heightAnchor.constraint(equalToConstant: 75),
            separator.widthAnchor.constraint(equalTo: stack.widthAnchor),
            separator.heightAnchor.constraint(equalToConstant: 2),
            optionsStack.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -40),
        ])
        // With no banner the avatar still starts 25 below the top, as v5's does.
        stack.isLayoutMarginsRelativeArrangement = true

        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        view.addSubview(spinner)
        NSLayoutConstraint.activate([
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])
    }

    /// Everything that follows the user and the conversation, in one place.
    private func render() {
        let bannerText = model.banner
        banner.isHidden = bannerText == nil
        bannerLabel.text = bannerText
        stack.directionalLayoutMargins = NSDirectionalEdgeInsets(top: bannerText == nil ? 25 : 0,
                                                                 leading: 0, bottom: 0, trailing: 0)
        avatar.setAvatar(avatarUrl: user.avatar, with: user.name)
        nameLabel.text = user.name
        let status = model.status
        statusLabel.text = status
        statusLabel.isHidden = status == nil
        callStack.isHidden = !model.showsCallButtons
        // A hidden view's spacing is skipped: with no status line the name keeps v5's 20 to what follows.
        stack.setCustomSpacing(status == nil ? 20 : 3, after: nameLabel)

        style(pinnedRow, UserDetailsText.pinnedMessages, symbol: "pin", color: theme.textPrimary,
              tint: theme.iconTintPrimary)
        if user.blockedByMe {
            style(blockRow, UserDetailsText.unblock, symbol: "nosign", color: theme.success)
        } else {
            style(blockRow, UserDetailsText.block, symbol: "nosign", color: theme.error)
        }
        style(deleteRow, UserDetailsText.deleteChat, symbol: "trash", color: theme.error)
        deleteRow.isHidden = conversation == nil
        if model.isActing { spinner.startAnimating() } else { spinner.stopAnimating() }
        view.isUserInteractionEnabled = !model.isActing
    }

    /// v5's bordered tile (`:72-105`): the icon over its label. A tap places the call
    /// (``UserDetailsViewModel/call(_:)``) — through the `CometChatCallPresenter` the Sample's UIKit
    /// home installs.
    private func callTile(_ title: String, symbol: String, kind: CallKind, id: String) -> CallTile {
        let tile = CallTile()
        tile.icon.image = UIImage(systemName: symbol,
                                  withConfiguration: UIImage.SymbolConfiguration(pointSize: UserDetailsText.tileIconSize))
        tile.icon.tintColor = theme.primary
        tile.title.text = title
        tile.title.font = theme.bodyRegular
        tile.title.textColor = theme.textSecondary
        tile.borderColor = theme.strokeDefault
        tile.accessibilityLabel = title
        tile.addAction(UIAction { [weak self] _ in
            self?.model.call(kind)
        }, for: .touchUpInside)
        return tile
    }

    private func row(id: String, action: @escaping () -> Void) -> OptionRow {
        let row = OptionRow()
        row.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return row
    }

    /// v5's option row (`:110-179`): the icon, 8 pt, the title, in Body regular.
    private func style(_ row: OptionRow, _ title: String, symbol: String, color: UIColor, tint: UIColor? = nil) {
        row.icon.image = UIImage(systemName: symbol,
                                 withConfiguration: UIImage.SymbolConfiguration(pointSize: UserDetailsText.rowIconSize))
        row.icon.tintColor = tint ?? color
        row.title.text = title
        row.title.font = theme.bodyRegular
        row.title.textColor = color
        row.accessibilityLabel = title
    }

    // MARK: - Actions

    private func openPinnedMessages() {
        let pinned = CometChatUIKit.CometChatPinnedMessages(user: user, group: nil)
        pinned.set(onMessageClicked: { [weak self] message in self?.onPinnedMessage?(message) })
        navigationController?.pushViewController(pinned, animated: true)
    }

    /// v5's system alert with the Kotlin master app's words (`strings.xml:100-116`).
    private func confirm(_ what: UserDetailsText.Confirmation) {
        let alert = UIAlertController(title: what.title, message: what.message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: AppStrings.cancel, style: .cancel))
        alert.addAction(UIAlertAction(title: what.confirm, style: .destructive) { [weak self] _ in self?.act(what) })
        present(alert, animated: true)
    }

    /// Block, unblock or delete (``UserDetailsViewModel/act(_:)``); then Android's toast.
    private func act(_ what: UserDetailsText.Confirmation) {
        Task { [weak self, model] in
            let toast = await model.act(what)
            guard let self, let toast else { return }
            CometChatToast.show(message: toast, on: self)
        }
    }
}

/// One option row: the icon, 8 pt, the title — drawn in the theme's own font and glyph size. A
/// configured `UIButton` sizes its title and image its own way, and drew these a tenth larger than
/// the SwiftUI screen's.
final class OptionRow: UIControl {
    let icon = UIImageView()
    let title = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isAccessibilityElement = true
        accessibilityTraits = .button
        icon.contentMode = .center
        icon.setContentHuggingPriority(.required, for: .horizontal)
        let stack = UIStackView(arrangedSubviews: [icon, title])
        stack.spacing = 8
        stack.alignment = .center
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 24),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var isHighlighted: Bool { didSet { alpha = isHighlighted ? 0.5 : 1 } }
}

/// v5's call tile: the icon over its label, 6 pt apart, in a 1 pt bordered, 8 pt-rounded box — in the
/// theme's own font and glyph size, as ``OptionRow`` is.
final class CallTile: UIControl {
    let icon = UIImageView()
    let title = UILabel()
    /// Kept as a `UIColor` so the border follows light and dark: a `CGColor` does not.
    var borderColor: UIColor = .clear { didSet { layer.borderColor = borderColor.resolvedColor(with: traitCollection).cgColor } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isAccessibilityElement = true
        accessibilityTraits = .button
        layer.borderWidth = 1
        layer.cornerRadius = 8
        let stack = UIStackView(arrangedSubviews: [icon, title])
        stack.axis = .vertical
        stack.spacing = 6
        stack.alignment = .center
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: CallTile, _: UITraitCollection) in
            self.layer.borderColor = self.borderColor.resolvedColor(with: self.traitCollection).cgColor
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override var isHighlighted: Bool { didSet { alpha = isHighlighted ? 0.5 : 1 } }
}
