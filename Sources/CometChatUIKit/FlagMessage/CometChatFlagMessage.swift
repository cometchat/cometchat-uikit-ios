import UIKit
import CometChatSDK
import CometChatCore

/// Callbacks from ``CometChatFlagMessage`` — v5's delegate idiom. Every method is optional.
///
/// `onReport` carries the reason id and the remark rather than the SDK's `FlagDetail`, which
/// Objective-C cannot see; the Swift closure ``CometChatFlagMessage/set(onReport:)`` hands the
/// `FlagDetail`.
@objc(CometChatFlagMessageDelegate)
public protocol CometChatFlagMessageDelegate: AnyObject {
    /// Report was tapped with a reason selected. Implementing it means **you** submit — the
    /// dialog does nothing else (KD `:244-258`).
    @objc optional func onReport(_ flagMessage: CometChatFlagMessage, reasonId: String, remark: String?)
    /// Cancel was tapped. Implementing it means you dismiss.
    @objc optional func onCancel(_ flagMessage: CometChatFlagMessage)
    /// The X was tapped. Implementing it means you dismiss.
    @objc optional func onClose(_ flagMessage: CometChatFlagMessage)
    /// The reasons fetch failed, or the dialog's own submit did.
    @objc optional func onError(_ flagMessage: CometChatFlagMessage, error: NSError)
}

/// **The flag-message dialog, natively in UIKit** — v5's `CometChatFlagMessage`, now public and
/// `open`.
///
/// A centred card over a 40 % scrim: a title with a close button, a description, the app's flag
/// reasons as single-select chips, an optional remark, Cancel and Report, and an error line.
/// Present it `.overFullScreen` and unanimated, as v5's list did:
///
/// ```swift
/// let dialog = CometChatFlagMessage()
///     .set(messageId: message.id)
/// dialog.modalPresentationStyle = .overFullScreen
/// present(dialog, animated: false)
/// ```
///
/// Behaviour is the Android View toolkit's `CometChatFlagMessageDialog` over the shared
/// ``CometChatFlagMessageStore``; the names and the look are v5's. On iOS 26 the card is Liquid
/// Glass (batch §6.1 C1); v5's opaque card is the iOS 18–25 and Reduce Transparency look.
///
/// ## Android's behaviour, bugs included
///
/// - The dialog opens **at once with no chips**; the reasons land when the SDK answers, and a
///   failed fetch leaves none and a Report that never enables (B-1).
/// - With ``set(onReport:)`` or the delegate's `onReport`, the tap hands out the detail and
///   **nothing else** happens — the host submits and drives ``startReporting()``,
///   ``stopReporting()`` and ``showError(_:)``. With neither, the dialog submits itself,
///   dismisses on success and shows its error line on failure.
/// - Report stays tappable while a submit is in flight (B-2).
/// - Cancel and the X dismiss the dialog unless a closure or the delegate handles them.
/// - A tap on the scrim dismisses (``dismissOnTapOutside``) and **tells no one** (K-11).
@objc(CometChatFlagMessage)
open class CometChatFlagMessage: UIViewController, UITextViewDelegate {

    // MARK: - Style (v5 `:57-58`)

    /// The default style for every dialog created afterwards — v5's static.
    @objc public static var style = FlagMessageStyle()

    /// This dialog's style. Applied on assignment.
    @objc public var style: FlagMessageStyle = CometChatFlagMessage.style.copyStyle() {
        didSet { if isViewLoaded { setupStyle() } }
    }

    // MARK: - Configuration

    /// The message being reported — v5's `messageId`.
    @objc public internal(set) var messageId: Int = 0
    /// The reasons, when the host already has them — v5's `reasons`. Setting them preloads the
    /// dialog's store: nothing is fetched.
    public internal(set) var reasons: [FlagReason]?
    /// Hides the "Reason (Optional)" label and the remark field — v5's spelling, before and after
    /// the dialog loads.
    @objc public var hideFlagRemarkFeild: Bool = false {
        didSet { if isViewLoaded { reasonStack.isHidden = hideFlagRemarkFeild } }
    }
    /// Localises a reason by its lower-cased id — v5's closure, the UIKit spelling of Android's
    /// localisation map. A non-empty answer wins over the built-in texts and the server's name.
    public var flagReasonLocalizer: ((String) -> String)? {
        didSet { if isViewLoaded { reloadReasons() } }
    }
    /// A tap on the scrim dismisses the dialog — the Android `Dialog`'s default. Nobody is told
    /// (K-11). `false` restores v5, where the scrim only ended editing.
    @objc public var dismissOnTapOutside: Bool = true

    /// The title; `nil` is "Report". An empty string draws an empty title.
    @objc public internal(set) var titleText: String?
    /// The line under the title; `nil` is Android's description.
    @objc public internal(set) var descriptionText: String?
    /// The remark field's placeholder; `nil` is Android's hint.
    @objc public internal(set) var remarkHint: String?
    /// Cancel's title; `nil` is "Cancel".
    @objc public internal(set) var cancelButtonText: String?
    /// Report's title; `nil` is "Report".
    @objc public internal(set) var reportButtonText: String?

    /// Callbacks — see ``CometChatFlagMessageDelegate``.
    @objc public weak var delegate: CometChatFlagMessageDelegate?

    var onReport: ((FlagDetail) -> Void)?
    var onCancel: (() -> Void)?
    var onClose: (() -> Void)?
    var onError: ((NSError) -> Void)?

    // MARK: - Views (v5's names)

    /// The card.
    public let containerView = UIView()
    /// The card's content, scrolling only when the card reaches 90 % of the screen.
    public let scrollView = UIScrollView()
    /// v5's main column.
    public let mainStack = UIStackView()
    /// The title line: ``titleLabel`` and ``closeButton``.
    public let titleStack = UIStackView()
    /// "Report".
    public let titleLabel = UILabel()
    /// Android's X (batch §6.1 A11).
    public let closeButton = UIButton(type: .system)
    /// The description.
    public let subtitleLabel = UILabel()
    /// The reason chips, one per line.
    public private(set) var collectionView: UICollectionView!
    /// "Reason (Optional)".
    public let reasonTitleLabel = UILabel()
    /// The remark.
    public let textView = UITextView()
    /// The remark's placeholder.
    public let placeholderLabel = UILabel()
    /// The remark label and field — hidden by ``hideFlagRemarkFeild``.
    public let reasonStack = UIStackView()
    /// Cancel.
    public let cancelButton = UIButton(type: .system)
    /// Report.
    public let reportButton = UIButton(type: .system)
    /// The spinner that replaces Report's title while submitting.
    public let reportLoader = UIActivityIndicatorView(style: .medium)
    /// "Failed to report message".
    public let errorLabel = UILabel()

    private var collectionViewHeightConstraint: NSLayoutConstraint!
    private var lastCollectionWidth: CGFloat = 0
    /// The card's Liquid Glass, when it is glass.
    private(set) var cardGlassView: UIVisualEffectView?
    /// Whether the card is Liquid Glass right now. For tests.
    var cardIsMaterial: Bool { cardGlassView != nil }
    private(set) var isReporting = false

    // MARK: - Store

    /// The store, created when the view loads — or injected with ``set(store:)``.
    private(set) var store: CometChatFlagMessageStore?
    private var storeIsInjected = false
    /// The reasons the chips show, as the mapper gave them.
    private(set) var renderedReasons: [FlagReasonItem] = []
    private var reportedFetchFailure = false

    /// The theme the dialog draws from — the shared one; tests swap it.
    var theme: CometChatUIKitTheme = .shared {
        didSet { if isViewLoaded { setupStyle() } }
    }

    // MARK: - Init

    /// Creates a dialog. Set the message with ``set(messageId:)`` before presenting it.
    @objc public init() {
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
    }

    /// Not supported: the dialog is built in code. Traps.
    public required init?(coder: NSCoder) {
        fatalError("CometChatFlagMessage is built in code; init(coder:) is not supported")
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Lifecycle (v5 `:83-104`)

    open override func viewDidLoad() {
        super.viewDidLoad()
        buildUI()
        setupStyle()
        NotificationCenter.default.addObserver(
            self, selector: #selector(reduceTransparencyChanged),
            name: UIAccessibility.reduceTransparencyStatusDidChangeNotification, object: nil)
        let store = self.store ?? makeStore()
        self.store = store
        observeStore()
        store.start()   // the dialog is up before the SDK answers — Kotlin's order
    }

    open override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if collectionView.bounds.width != lastCollectionWidth {
            lastCollectionWidth = collectionView.bounds.width
            collectionView.collectionViewLayout.invalidateLayout()
        }
        updateCollectionHeight()
    }

    // MARK: - Override points

    /// **Override point.** Builds the scrim, the card (its surface through Core's glass rule)
    /// and v5's main stack — v5's eight `setup*` calls. Call `super`.
    @objc open func buildUI() {
        setupKeyboardDismissGesture()
        setupContainer()
        setupMainStack()
        setupHeader()
        setupCollectionView()
        setupTextView()
        setupFooterButtons()
        setupErrorLabel()
        installCardSurface()
        applyTexts()
        render()
    }

    /// **Override point.** Applies ``style`` over the theme to every element — v5's
    /// `setupStyle`. The card's `backgroundColor` and `cornerRadius` reach it only when it is
    /// not glass. Call `super`.
    @objc open func setupStyle() {
        let s = style, t = theme
        view.backgroundColor = s.scrimColor ?? UIColor.black.withAlphaComponent(0.4)

        containerView.layer.borderColor = (s.borderColor ?? t.strokeDefault).cgColor
        containerView.layer.borderWidth = s.borderWidth
        installCardSurface()

        titleLabel.font = s.titleTextFont ?? t.heading2Bold
        titleLabel.textColor = s.titleTextColor ?? t.textPrimary
        closeButton.tintColor = s.closeIconTintColor ?? t.iconTintPrimary
        subtitleLabel.font = s.subtitleTextFont ?? t.buttonRegular
        subtitleLabel.textColor = s.subtitleTextColor ?? t.textSecondary

        reasonTitleLabel.font = s.reasonTitleTextFont ?? t.buttonRegular
        reasonTitleLabel.textColor = s.reasonTitleTextColor ?? t.textPrimary
        textView.layer.cornerRadius = 8
        textView.layer.borderWidth = 1
        textView.layer.borderColor = (s.textViewBorderColor ?? t.strokeDefault).cgColor
        textView.font = s.reasonTextFont ?? t.buttonRegular
        textView.textColor = s.reasonTextColor ?? t.textPrimary
        textView.backgroundColor = s.textViewBackgroundColor ?? t.background2
        placeholderLabel.font = s.reasonTextFont ?? t.buttonRegular
        placeholderLabel.textColor = s.placeholderTextColor ?? t.textTertiary

        for button in [cancelButton, reportButton] {
            button.layer.cornerRadius = s.buttonCornerRadius
            button.layer.borderWidth = s.buttonBorderWidth
            button.layer.borderColor = (s.buttonBorderColor ?? t.strokeDark).cgColor
        }
        cancelButton.backgroundColor = s.cancelButtonBackgroundColor ?? .clear
        let cancelTint = s.cancelButtonTintColor ?? t.textPrimary
        cancelButton.tintColor = cancelTint
        cancelButton.setTitleColor(cancelTint, for: .normal)
        cancelButton.titleLabel?.font = s.cancelButtonTextFont ?? t.buttonRegular
        reportButton.titleLabel?.font = s.reportButtonTextFont ?? t.buttonRegular
        reportLoader.color = s.progressIndicatorColor ?? t.white
        updateReportButtonState()

        errorLabel.textColor = s.errorTColor ?? t.error
        errorLabel.font = s.errorTextFont ?? t.buttonRegular

        for case let cell as FlagMessageCell in collectionView?.visibleCells ?? [] { cell.style = s }
        collectionView?.collectionViewLayout.invalidateLayout()
    }

    /// **Override point.** Shows or hides the error line — Kotlin's `onFlagMessageError()`. The
    /// list only ever shows it: once shown it stays through a retry (K-10).
    @objc open func showError(_ show: Bool) {
        errorLabel.text = FlagMessageMapper.errorText
        errorLabel.isHidden = !show
        if show { UIAccessibility.post(notification: .announcement, argument: errorLabel.text) }
    }

    /// **Override point.** Replaces Report's title with the spinner — v5's
    /// `startReportingLoader`, **without** disabling the button (B-2).
    @objc open func startReporting() {
        isReporting = true
        reportButton.setTitle("", for: .normal)
        reportButton.accessibilityLabel = resolvedReportText
        reportLoader.startAnimating()
    }

    /// **Override point.** Restores Report's title — v5's `stopReportingLoader`.
    @objc open func stopReporting() {
        isReporting = false
        reportLoader.stopAnimating()
        reportButton.setTitle(resolvedReportText, for: .normal)
    }

    // MARK: - Building (v5's layout, `:106-307`)

    private func setupKeyboardDismissGesture() {
        let tap = UITapGestureRecognizer(target: self, action: #selector(backgroundTapped(_:)))
        tap.cancelsTouchesInView = false   // buttons and cells still work
        view.addGestureRecognizer(tap)
    }

    private func setupContainer() {
        containerView.clipsToBounds = true
        containerView.accessibilityIdentifier = "cometchat.flagMessage.dialog"
        containerView.accessibilityLabel = CometChatStrings.a11yFlagMessageDialog
        containerView.accessibilityViewIsModal = true
        view.accessibilityViewIsModal = true
        view.addSubview(containerView)
        containerView.translatesAutoresizingMaskIntoConstraints = false
        let centre = containerView.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        centre.priority = .defaultHigh
        NSLayoutConstraint.activate([
            containerView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            containerView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            centre,
            containerView.heightAnchor.constraint(lessThanOrEqualTo: view.heightAnchor, multiplier: 0.90),
            // Kept clear of the keyboard and the safe area (Android's dialog window resizes for
            // the keyboard; v5's card did not move).
            containerView.bottomAnchor.constraint(lessThanOrEqualTo: view.keyboardLayoutGuide.topAnchor,
                                                  constant: -8),
            containerView.topAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.topAnchor,
                                               constant: 8),
        ])
    }

    private func setupMainStack() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.alwaysBounceVertical = false
        scrollView.showsHorizontalScrollIndicator = false
        containerView.addSubview(scrollView)

        mainStack.axis = .vertical
        mainStack.spacing = 16
        mainStack.alignment = .fill
        mainStack.distribution = .fill
        mainStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(mainStack)

        let fit = scrollView.heightAnchor.constraint(equalTo: mainStack.heightAnchor, constant: 36)
        fit.priority = .defaultHigh - 1
        let content = scrollView.contentLayoutGuide, frame = scrollView.frameLayoutGuide
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: containerView.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor),
            fit,
            mainStack.topAnchor.constraint(equalTo: content.topAnchor, constant: 16),
            mainStack.leadingAnchor.constraint(equalTo: frame.leadingAnchor, constant: 16),
            mainStack.trailingAnchor.constraint(equalTo: frame.trailingAnchor, constant: -16),
            mainStack.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -20),
        ])
    }

    private func setupHeader() {
        titleLabel.numberOfLines = 1
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.accessibilityTraits = .header
        titleLabel.accessibilityIdentifier = "cometchat.flagMessage.title"
        titleLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)

        closeButton.setImage(CometChatAsset.close.uiImage.withRenderingMode(.alwaysTemplate), for: .normal)
        closeButton.accessibilityLabel = CometChatStrings.a11yClose
        closeButton.accessibilityIdentifier = "cometchat.flagMessage.close"
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.setContentHuggingPriority(.required, for: .horizontal)
        closeButton.imageView?.contentMode = .scaleAspectFit
        NSLayoutConstraint.activate([
            closeButton.widthAnchor.constraint(equalToConstant: 24),
            closeButton.heightAnchor.constraint(equalToConstant: 24),
        ])

        titleStack.axis = .horizontal
        titleStack.alignment = .center
        titleStack.spacing = 8
        titleStack.addArrangedSubview(titleLabel)
        titleStack.addArrangedSubview(closeButton)

        subtitleLabel.numberOfLines = 0
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.accessibilityIdentifier = "cometchat.flagMessage.description"

        let headerStack = UIStackView(arrangedSubviews: [titleStack, subtitleLabel])
        headerStack.axis = .vertical
        headerStack.spacing = 8
        mainStack.addArrangedSubview(headerStack)
    }

    private func setupCollectionView() {
        let layout = LeftAlignedFlowLayout()
        layout.scrollDirection = .vertical
        layout.minimumInteritemSpacing = 9999
        layout.minimumLineSpacing = 8
        layout.sectionInset = .zero

        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.backgroundColor = .clear
        collectionView.isScrollEnabled = false
        collectionView.allowsMultipleSelection = false   // single select (KD :337-350), not v5's multi
        collectionView.register(FlagMessageCell.self, forCellWithReuseIdentifier: FlagMessageCell.reuseId)
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.accessibilityIdentifier = "cometchat.flagMessage.reasons"
        mainStack.addArrangedSubview(collectionView)

        collectionViewHeightConstraint = collectionView.heightAnchor.constraint(equalToConstant: 10)
        collectionViewHeightConstraint.isActive = true
    }

    private func setupTextView() {
        reasonTitleLabel.text = FlagMessageMapper.remarkLabel
        reasonTitleLabel.adjustsFontForContentSizeCategory = true
        reasonTitleLabel.numberOfLines = 0
        reasonTitleLabel.accessibilityIdentifier = "cometchat.flagMessage.remarkLabel"

        textView.delegate = self
        textView.adjustsFontForContentSizeCategory = true
        textView.textContainerInset = UIEdgeInsets(top: 10, left: 8, bottom: 10, right: 8)
        textView.accessibilityIdentifier = "cometchat.flagMessage.remark"
        textView.heightAnchor.constraint(equalToConstant: 90).isActive = true

        placeholderLabel.adjustsFontForContentSizeCategory = true
        placeholderLabel.numberOfLines = 0
        placeholderLabel.isAccessibilityElement = false
        textView.addSubview(placeholderLabel)
        placeholderLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            placeholderLabel.leadingAnchor.constraint(equalTo: textView.frameLayoutGuide.leadingAnchor, constant: 8),
            placeholderLabel.trailingAnchor.constraint(lessThanOrEqualTo: textView.frameLayoutGuide.trailingAnchor,
                                                       constant: -8),
            placeholderLabel.topAnchor.constraint(equalTo: textView.frameLayoutGuide.topAnchor, constant: 8),
        ])

        reasonStack.axis = .vertical
        reasonStack.spacing = 6
        reasonStack.addArrangedSubview(reasonTitleLabel)
        reasonStack.addArrangedSubview(textView)
        reasonStack.isHidden = hideFlagRemarkFeild
        mainStack.addArrangedSubview(reasonStack)
    }

    private func setupFooterButtons() {
        cancelButton.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)
        reportButton.addTarget(self, action: #selector(reportTapped), for: .touchUpInside)
        cancelButton.accessibilityIdentifier = "cometchat.flagMessage.cancel"
        reportButton.accessibilityIdentifier = "cometchat.flagMessage.report"
        for button in [cancelButton, reportButton] {
            button.titleLabel?.adjustsFontForContentSizeCategory = true
            button.titleLabel?.adjustsFontSizeToFitWidth = true
            button.titleLabel?.minimumScaleFactor = 0.5
        }

        let buttonsStack = UIStackView(arrangedSubviews: [cancelButton, reportButton])
        buttonsStack.axis = .horizontal
        buttonsStack.spacing = 12
        buttonsStack.distribution = .fillEqually
        buttonsStack.heightAnchor.constraint(equalToConstant: 44).isActive = true
        mainStack.addArrangedSubview(buttonsStack)

        reportLoader.hidesWhenStopped = true
        reportButton.addSubview(reportLoader)
        reportLoader.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            reportLoader.centerXAnchor.constraint(equalTo: reportButton.centerXAnchor),
            reportLoader.centerYAnchor.constraint(equalTo: reportButton.centerYAnchor),
        ])
    }

    private func setupErrorLabel() {
        errorLabel.numberOfLines = 0
        errorLabel.isHidden = true
        errorLabel.adjustsFontForContentSizeCategory = true
        errorLabel.text = FlagMessageMapper.errorText
        errorLabel.accessibilityIdentifier = "cometchat.flagMessage.error"
        mainStack.addArrangedSubview(errorLabel)
    }

    /// The card's surface: Liquid Glass where Core's one rule says so (batch §6.1 C1), v5's opaque
    /// card everywhere else. On glass the style's background and radius are not read.
    func installCardSurface() {
        let material = GlassRendering.isMaterial(renderPath: theme.renderPath,
                                                 reduceTransparency: UIAccessibility.isReduceTransparencyEnabled)
        cardGlassView?.removeFromSuperview()
        cardGlassView = nil
        if material, #available(iOS 26.0, *) {
            containerView.backgroundColor = .clear
            containerView.layer.cornerRadius = Metrics.cardCornerRadius
            let glass = UIVisualEffectView(effect: UIGlassEffect(style: .regular))
            glass.layer.cornerRadius = Metrics.cardCornerRadius
            glass.clipsToBounds = true
            glass.translatesAutoresizingMaskIntoConstraints = false
            containerView.insertSubview(glass, at: 0)
            NSLayoutConstraint.activate([
                glass.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
                glass.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
                glass.topAnchor.constraint(equalTo: containerView.topAnchor),
                glass.bottomAnchor.constraint(equalTo: containerView.bottomAnchor),
            ])
            cardGlassView = glass
        } else {
            containerView.backgroundColor = style.backgroundColor ?? theme.background1
            containerView.layer.cornerRadius = style.cornerRadius
        }
    }

    enum Metrics {
        /// v5's card radius — and the glass card's, whatever the style says (V5 `:120`).
        static let cardCornerRadius: CGFloat = 18
        static let reasonsMaxHeight: CGFloat = 210
        static let chipHeight: CGFloat = 34
        static let chipExtraWidth: CGFloat = 28
    }

    @objc private func reduceTransparencyChanged() {
        installCardSurface()
    }

    // MARK: - Store

    private func makeStore() -> CometChatFlagMessageStore {
        CometChatFlagMessageStore(messageID: messageId, reasons: reasons?.map(FlagReasonItem.init))
    }

    /// Replaces a store the dialog made itself after a configuration change — never one the host
    /// injected.
    func rebuildStoreIfOwned() {
        guard isViewLoaded, !storeIsInjected else { return }
        let remark = store?.remark ?? ""
        let fresh = makeStore()
        fresh.remark = remark
        store = fresh
        observeStore()
        fresh.start()
    }

    func adopt(_ store: CometChatFlagMessageStore) {
        self.store = store
        storeIsInjected = true
        if isViewLoaded {
            observeStore()
            store.start()
        }
    }

    private func observeStore() {
        guard let observed = store else { return }
        render()
        withObservationTracking {
            _ = observed.reasonsState
            _ = observed.reasons
            _ = observed.selectedReasonID
            _ = observed.flagState
        } onChange: { [weak self, weak observed] in
            Task { @MainActor in
                guard let self, let observed, self.store === observed else { return }
                self.observeStore()
            }
        }
    }

    /// Draws the store: the chips, the selection, Report's state, and — when the dialog submits
    /// itself — the submit's outcome.
    func render() {
        guard isViewLoaded, let store else { return }
        if store.reasons != renderedReasons {
            renderedReasons = store.reasons
            collectionView.reloadData()
            collectionView.layoutIfNeeded()
            updateCollectionHeight()
        }
        applySelection()
        updateReportButtonState()
        if case .failed(let error) = store.reasonsState, !reportedFetchFailure {
            reportedFetchFailure = true
            report(error)
        }
        switch store.flagState {
        case .idle: break
        case .inProgress:
            if !isReporting { startReporting() }
        case .success:
            stopReporting()
            store.resetFlagState()
            dismiss(animated: false)
        case .error(let error):
            stopReporting()
            showError(true)
            report(error)
            store.resetFlagState()
        }
    }

    private func report(_ error: CometChatError) {
        let nsError = NSError(domain: "CometChat", code: 0,
                              userInfo: [NSLocalizedDescriptionKey: error.message, "code": error.code])
        onError?(nsError)
        delegate?.onError?(self, error: nsError)
    }

    private func applySelection() {
        let selected = store?.selectedReasonID
        for (index, reason) in renderedReasons.enumerated() {
            let path = IndexPath(item: index, section: 0)
            let isSelected = reason.id == selected
            if isSelected {
                if collectionView.indexPathsForSelectedItems?.contains(path) != true {
                    collectionView.selectItem(at: path, animated: false, scrollPosition: [])
                }
            } else if collectionView.indexPathsForSelectedItems?.contains(path) == true {
                collectionView.deselectItem(at: path, animated: false)
            }
            collectionView.cellForItem(at: path)?.isSelected = isSelected
        }
    }

    // MARK: - Logic (v5 `:294-345`)

    func reloadReasons() {
        renderedReasons = []
        render()
    }

    func reasonText(_ reason: FlagReasonItem) -> String {
        FlagMessageMapper.reasonText(reason, localize: { [flagReasonLocalizer] id in flagReasonLocalizer?(id) })
    }

    /// v5's rule: content plus 10 below the 210 pt cap, the cap and scrolling above it.
    func updateCollectionHeight() {
        guard let collectionView else { return }
        collectionView.layoutIfNeeded()
        let contentHeight = collectionView.collectionViewLayout.collectionViewContentSize.height
        if contentHeight > Metrics.reasonsMaxHeight {
            collectionViewHeightConstraint.constant = Metrics.reasonsMaxHeight
            collectionView.isScrollEnabled = true
        } else {
            collectionViewHeightConstraint.constant = contentHeight + 10
            collectionView.isScrollEnabled = false
        }
    }

    var isReportEnabled: Bool { store?.isReportEnabled ?? false }

    /// Enabled exactly when a reason is selected; v5's alpha 0.4 otherwise. Never disabled for
    /// being in flight (B-2).
    func updateReportButtonState() {
        let enabled = isReportEnabled
        reportButton.isEnabled = enabled
        reportButton.alpha = enabled ? 1 : 0.4
        let fill = style.reportButtonBackgroundColor ?? theme.primary
        reportButton.backgroundColor = enabled ? fill : (style.reportButtonDisabledBackgroundColor ?? fill)
        let tint = enabled ? (style.reportButtonTintColor ?? theme.white)
                           : (style.reportButtonDisabledTintColor ?? theme.white)
        reportButton.tintColor = tint
        reportButton.setTitleColor(tint, for: .normal)
        reportButton.setTitleColor(tint, for: .disabled)
    }

    var resolvedReportText: String { FlagMessageMapper.reportButtonText(reportButtonText) }

    /// Writes the five texts into the views.
    func applyTexts() {
        guard isViewLoaded else { return }
        titleLabel.text = FlagMessageMapper.title(titleText)
        subtitleLabel.text = FlagMessageMapper.description(descriptionText)
        placeholderLabel.text = FlagMessageMapper.remarkHint(remarkHint)
        cancelButton.setTitle(FlagMessageMapper.cancelButtonText(cancelButtonText), for: .normal)
        if !isReporting { reportButton.setTitle(resolvedReportText, for: .normal) }
        reportButton.accessibilityLabel = resolvedReportText
    }

    // MARK: - Actions

    private var delegateHandlesReport: Bool {
        (delegate as? NSObjectProtocol)?.responds(to: #selector(CometChatFlagMessageDelegate.onReport(_:reasonId:remark:))) == true
    }
    private var delegateHandlesCancel: Bool {
        (delegate as? NSObjectProtocol)?.responds(to: #selector(CometChatFlagMessageDelegate.onCancel(_:))) == true
    }
    private var delegateHandlesClose: Bool {
        (delegate as? NSObjectProtocol)?.responds(to: #selector(CometChatFlagMessageDelegate.onClose(_:))) == true
    }

    /// Kotlin's Cancel (KD `:240-242`): the handler, else dismiss.
    @objc func cancelTapped() {
        if onCancel == nil && !delegateHandlesCancel { dismiss(animated: false); return }
        onCancel?()
        delegate?.onCancel?(self)
    }

    /// Kotlin's X (KD `:236-238`): the handler, else dismiss.
    @objc func closeTapped() {
        if onClose == nil && !delegateHandlesClose { dismiss(animated: false); return }
        onClose?()
        delegate?.onClose?(self)
    }

    /// Kotlin's Report (KD `:244-258`): only with a reason selected. A handler → the detail and
    /// nothing else; none → the store submits (RP-D9). Accepted in flight (B-2).
    @objc func reportTapped() {
        guard let store, let reasonID = store.selectedReasonID else { return }
        let remark = hideFlagRemarkFeild ? "" : store.remark
        if onReport != nil || delegateHandlesReport {
            onReport?(FlagDetail(messageId: messageId, reasonId: reasonID, remark: remark))
            delegate?.onReport?(self, reasonId: reasonID, remark: remark)
        } else {
            store.report()
        }
    }

    /// A tap on the card ends editing (v5); on the scrim it dismisses, telling no one (K-11).
    @objc private func backgroundTapped(_ gesture: UITapGestureRecognizer) {
        handleBackgroundTap(at: gesture.location(in: view))
    }

    func handleBackgroundTap(at point: CGPoint) {
        if containerView.frame.contains(point) {
            view.endEditing(true)
        } else if dismissOnTapOutside {
            dismiss(animated: false)
        }
    }

    // MARK: - UITextViewDelegate

    public func textViewDidChange(_ textView: UITextView) {
        placeholderLabel.isHidden = !textView.text.isEmpty
        store?.remark = textView.text
    }

    open override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.userInterfaceStyle != traitCollection.userInterfaceStyle {
            setupStyle()   // the borders are CGColors and do not follow the appearance
        }
    }
}

// MARK: - Collection view

extension CometChatFlagMessage: UICollectionViewDataSource, UICollectionViewDelegate,
                                UICollectionViewDelegateFlowLayout {

    public func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        renderedReasons.count
    }

    /// v5's size: the text's width in the chip font plus 28, at most the list's width; 34 tall.
    public func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout,
                               sizeForItemAt indexPath: IndexPath) -> CGSize {
        let text = reasonText(renderedReasons[indexPath.item])
        let font = style.chipTextFont ?? theme.bodyRegular
        let textWidth = ceil((text as NSString).size(withAttributes: [.font: font]).width)
        return CGSize(width: min(textWidth + Metrics.chipExtraWidth, collectionView.bounds.width),
                      height: Metrics.chipHeight)
    }

    public func collectionView(_ collectionView: UICollectionView,
                               cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: FlagMessageCell.reuseId,
                                                            for: indexPath) as? FlagMessageCell else {
            return UICollectionViewCell()
        }
        let reason = renderedReasons[indexPath.item]
        cell.style = style
        cell.configure(reasonText(reason))
        cell.accessibilityIdentifier = "cometchat.flagMessage.reason.\(reason.id)"
        cell.isSelected = reason.id == store?.selectedReasonID
        return cell
    }

    public func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        store?.select(reasonID: renderedReasons[indexPath.item].id)
        render()
    }
}
