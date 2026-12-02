import UIKit
import CometChatCore

/// **The create-poll form, natively in UIKit.**
///
/// Behaviour is the Android View toolkit's `CometChatCreatePoll` (`ff3d94b42`,
/// `chatuikit-kotlin/…/polls/`) — bugs included, each pinned by a test and listed
/// in the composer's `android-bugs.md`. Appearance and structure are v5's: a view
/// controller shown in a `UINavigationController`, **Cancel** and **Send** in the
/// navigation bar, then an inset-grouped table with a QUESTION and an OPTIONS
/// section, v5's error banner under it and v5's "Creating Poll…" alert while
/// submitting.
///
/// A **form**, not a connected component: it makes no network call. It hands the
/// question and options back through ``set(onSubmitClick:)`` and the host — the
/// composer — creates the poll and feeds the progress and the error back in:
///
/// ```swift
/// let form = CometChatCreatePoll()
/// form.set(onSubmitClick: { question, options in
///     form.set(progressVisible: true).set(errorStateVisible: false)
///     store.createPoll(question: question, options: options, onSuccess: {
///         form.set(progressVisible: false); form.dismiss(animated: true)
///     }, onError: { error in
///         form.set(progressVisible: false).set(errorStateVisible: true)
///             .set(errorMessage: error.errorDescription)
///     })
/// })
/// .set(onBack: { form.dismiss(animated: true) })
/// present(UINavigationController(rootViewController: form), animated: true)
/// ```
///
/// Not carried from v5, because the View toolkit's form has no such capability:
/// `set(user:)` / `set(group:)`, `onDismiss`, the row delete ✕, the exit
/// confirmation, the "fill in all fields" banner and the Try Again dialog.
@objc(CometChatCreatePoll)
open class CometChatCreatePoll: UIViewController {

    /// `PollOptionsAdapter.MAX_OPTIONS` (CPA:29).
    public static let maxOptions = 12

    // MARK: - Views (v5's)

    /// v5's inset-grouped table: the QUESTION section, then the OPTIONS section.
    @objc public let tableView = UITableView(frame: .zero, style: .insetGrouped)
    /// **Send**, on the right of the navigation bar — the form's submit.
    @objc public let sendButton = UIButton(type: .custom)
    /// **Cancel**, on the left of the navigation bar; runs ``onBack``.
    @objc public let cancelButton = UIButton(type: .custom)
    /// The navigation bar's title. The View toolkit's `tvTitle`.
    @objc public let titleLabel = UILabel()
    /// v5's error banner: `errorView` holding the icon and `messageLabel`.
    /// Starts hidden — the View toolkit's error text starts GONE
    /// (`cometchat_create_poll.xml:115`).
    @objc public let errorView: UIView = {
        let v = UIView()
        v.isHidden = true
        return v
    }()
    /// The error banner's row: ``iconImageView`` beside ``messageLabel``.
    @objc public let errorStackView = UIStackView()
    /// The error banner's `exclamationmark.circle` icon, tinted with the theme's
    /// `error`.
    @objc public let iconImageView = UIImageView()
    /// Starts with the View toolkit's placeholder error text
    /// (`cometchat_create_poll.xml:113`).
    @objc public let messageLabel: UILabel = {
        let l = UILabel()
        l.text = CometChatStrings.CreatePoll.somethingWentWrongPleaseTryAgain
        return l
    }()

    /// The bar button item that holds ``cancelButton``; removed while the toolbar
    /// is hidden.
    public private(set) lazy var cancelBarButtonItem = UIBarButtonItem(customView: cancelButton)
    /// The bar button item that holds ``sendButton``.
    public private(set) lazy var sendBarButtonItem = UIBarButtonItem(customView: sendButton)

    // MARK: - Configuration

    /// The theme ``style`` falls back to; setting it re-applies the style.
    @objc public var theme = CometChatUIKitTheme.shared {
        didSet { if isViewLoaded { setupStyle() } }
    }

    /// The default style for every form created afterwards — v5's static
    /// (`CometChatCreatePoll.style`), as the composer's and the sticker keyboard's.
    @objc public static var style = CreatePollStyle()

    /// Replaces the style and re-applies it — the View toolkit's `setStyle`. Starts as a
    /// copy of ``CometChatCreatePoll/style``.
    @objc public var style: CreatePollStyle = CometChatCreatePoll.style.copyStyle() {
        didSet { if isViewLoaded { setupStyle() } }
    }

    /// The submit callback: the question **trimmed**, and each **non-empty**
    /// option trimmed **at its row index** — a gap left by an empty row between
    /// filled ones is `nil`, as `JSONArray.put(index, …)` pads with null
    /// (CPK:364-380). Emptiness is `isEmpty`, not blank: a whitespace-only row
    /// is sent as `""` (android-bugs.md #37).
    public private(set) var onSubmitClick: ((String, [String?]) -> Void)?

    /// Called by **Cancel**. The View toolkit's back listener.
    public private(set) var onBack: (() -> Void)?

    /// The question as typed — untrimmed. The View toolkit's `getQuestion()`.
    @objc public var question: String { questionText }

    /// Every row as typed, empty ones included. The View toolkit's `getOptions()`.
    @objc public var options: [String] { optionRows }

    // MARK: - State

    private var questionText = ""
    private(set) var optionRows = ["", ""]
    /// `PollOptionsAdapter`'s `isOptionsFilled` LiveData (CPA:89-93): rows 0 and 1
    /// trimmed non-empty, recomputed **only** when an option's text changes and on
    /// reset — not when a row is removed or moved (android-bugs.md #56).
    private(set) var isOptionsFilled = false
    private(set) var hideToolbar = false
    private(set) var isProgressVisible = false
    private(set) var isSendTextVisible = true
    private var didRequestInitialFocus = false

    /// v5's "Creating Poll…" alert while ``set(progressVisible:)`` is `true`.
    private(set) var progressAlert: UIAlertController?
    private(set) var progressIndicator: UIActivityIndicatorView?
    private var isPresentingProgressAlert = false
    /// Run once an alert hidden mid-presentation has gone.
    private var afterProgressAlert: (() -> Void)?

    // MARK: - Lifecycle

    /// Builds the table and the error banner, sets up the navigation bar, applies
    /// the style and sets Send's state.
    open override func viewDidLoad() {
        super.viewDidLoad()
        buildUI()
        setupTapGesture()
        registerCells()
        setupNavigation()
        setupStyle()
        if !isProgressVisible { setSendButtonState() }
        tableView.reloadData()

        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillShow(_:)),
                                               name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(keyboardWillHide(_:)),
                                               name: UIResponder.keyboardWillHideNotification, object: nil)
    }

    /// Re-applies the style.
    open override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        setupStyle()
    }

    /// Focuses the question the first time, and presents the progress alert if
    /// ``set(progressVisible:)`` asked for it before the form was on screen.
    open override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // The question takes focus at once (CPK:184-187).
        if !didRequestInitialFocus {
            tableView.layoutIfNeeded()
            didRequestInitialFocus = focusQuestion()
        }
        if isProgressVisible, progressAlert?.presentingViewController == nil {
            presentProgressAlert()
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Override points (v5's)

    /// **Override point** (v5): lays out the table and the error banner under it.
    @objc open func buildUI() {
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.delegate = self
        tableView.dataSource = self
        tableView.dragDelegate = self
        tableView.dragInteractionEnabled = true
        // v5's hairlines between the options are the option cells' own `divider`s, coloured and
        // inset from `separatorColor` and `separatorInset`: iOS 26's separators are 1 pt thick
        // and lengthen every row by that point (appearance spec 20.5).
        tableView.separatorStyle = .none
        // The dividers start 16 in, at the handle's edge — v5's on the sheet's phone. v5 left the
        // system's inset, which is the cell's layout margin (20 on a 390-pt phone); both toolkits
        // pin v5's 16 so they agree on every width (appearance spec 20.5).
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 0)
        tableView.backgroundColor = .clear
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 52
        tableView.sectionHeaderHeight = UITableView.automaticDimension
        tableView.estimatedSectionHeaderHeight = 40

        errorView.translatesAutoresizingMaskIntoConstraints = false
        errorView.accessibilityIdentifier = CreatePollAccessibilityID.error
        errorStackView.translatesAutoresizingMaskIntoConstraints = false
        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        errorStackView.axis = .horizontal
        errorStackView.distribution = .fill
        errorStackView.alignment = .top
        errorStackView.spacing = 4
        messageLabel.numberOfLines = 0

        view.addSubview(tableView)
        view.addSubview(errorView)
        errorView.addSubview(errorStackView)
        errorStackView.addArrangedSubview(iconImageView)
        errorStackView.addArrangedSubview(messageLabel)

        NSLayoutConstraint.activate([
            iconImageView.heightAnchor.constraint(equalToConstant: 16),
            iconImageView.widthAnchor.constraint(equalToConstant: 16),

            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            errorStackView.topAnchor.constraint(equalTo: errorView.topAnchor, constant: 4),
            errorStackView.leadingAnchor.constraint(equalTo: errorView.leadingAnchor, constant: 8),
            errorStackView.trailingAnchor.constraint(equalTo: errorView.trailingAnchor, constant: -8),
            errorStackView.bottomAnchor.constraint(greaterThanOrEqualTo: errorView.bottomAnchor, constant: -4),

            errorView.topAnchor.constraint(equalTo: tableView.bottomAnchor, constant: -20),
            errorView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            errorView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            errorView.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -40),
        ])
    }

    /// **Override point** (v5): registers the question and option cells.
    @objc open func registerCells() {
        tableView.register(CometChatCreatePollQuestionCell.self,
                           forCellReuseIdentifier: CometChatCreatePollQuestionCell.reuseIdentifier)
        tableView.register(CometChatCreatePollOptionCell.self,
                           forCellReuseIdentifier: CometChatCreatePollOptionCell.reuseIdentifier)
    }

    /// **Override point** (v5): the title between Cancel and Send.
    @objc open func setupNavigation() {
        if titleLabel.text == nil { titleLabel.text = CometChatStrings.CreatePoll.title }
        titleLabel.accessibilityTraits.insert(.header)
        navigationItem.titleView = titleLabel
        cancelButton.setTitle(CometChatStrings.CreatePoll.cancel, for: .normal)
        cancelButton.accessibilityLabel = CometChatStrings.CreatePoll.a11yGoBackFromCreatePoll
        // The SwiftUI form's identifiers, so a UI test drives either toolkit by them.
        cancelButton.accessibilityIdentifier = CreatePollAccessibilityID.cancel
        sendButton.accessibilityIdentifier = CreatePollAccessibilityID.send
        cancelButton.removeTarget(self, action: #selector(didCancelPressed), for: .touchUpInside)
        cancelButton.addTarget(self, action: #selector(didCancelPressed), for: .touchUpInside)
        sendButton.removeTarget(self, action: #selector(didSendPressed), for: .touchUpInside)
        sendButton.addTarget(self, action: #selector(didSendPressed), for: .touchUpInside)
        applySendTitle()
        navigationItem.rightBarButtonItem = sendBarButtonItem
        updateToolbarVisibility()
    }

    /// **Override point** (v5): applies ``style`` over ``theme``.
    @objc open func setupStyle() {
        let r = resolved
        view.backgroundColor = r.background
        view.layer.borderWidth = style.borderWidth
        view.layer.borderColor = r.border.cgColor
        view.layer.cornerRadius = style.cornerRadius
        view.layer.masksToBounds = true

        tableView.separatorColor = r.separator

        titleLabel.textColor = r.titleColor
        titleLabel.font = r.titleFont
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.sizeToFit()

        cancelButton.setTitleColor(r.cancelColor, for: .normal)
        cancelButton.titleLabel?.font = theme.heading4Medium
        cancelButton.titleLabel?.adjustsFontForContentSizeCategory = true

        sendButton.layer.cornerRadius = style.sendButtonCornerRadius
        sendButton.layer.borderWidth = style.sendButtonBorderWidth
        sendButton.layer.borderColor = r.sendBorder.cgColor
        sendButton.layer.masksToBounds = true
        sendButton.titleLabel?.font = r.sendFont
        sendButton.titleLabel?.adjustsFontForContentSizeCategory = true
        applySendLook()
        // The View toolkit paints the submit button with the DISABLED background
        // whenever a style is applied, whatever its state (CPK:305-306) — kept
        // (android-bugs.md #57). The next edit repaints it.
        sendButton.backgroundColor = r.disabledSendBackground

        errorView.backgroundColor = theme.error.withAlphaComponent(0.1)
        errorView.layer.cornerRadius = 8
        errorView.layer.masksToBounds = true
        messageLabel.textColor = r.errorColor
        messageLabel.font = r.errorFont
        messageLabel.adjustsFontForContentSizeCategory = true
        iconImageView.image = UIImage(systemName: "exclamationmark.circle")?.withRenderingMode(.alwaysTemplate)
        iconImageView.tintColor = theme.error

        progressIndicator?.color = r.progressColor

        for cell in tableView.visibleCells {
            guard let ip = tableView.indexPath(for: cell) else { continue }
            if let q = cell as? CometChatCreatePollQuestionCell { styleQuestionCell(q) }
            if let o = cell as? CometChatCreatePollOptionCell { styleOptionCell(o, row: ip.row) }
        }
    }

    // MARK: - Public API (the View toolkit's)

    /// Sets the submit callback. `nil` is **ignored** and keeps the previous one;
    /// until one is set, Send does nothing (CPK:361-382).
    @discardableResult
    public func set(onSubmitClick: ((String, [String?]) -> Void)?) -> Self {
        if let onSubmitClick { self.onSubmitClick = onSubmitClick }
        return self
    }

    /// Objective-C form of ``set(onSubmitClick:)``. A gap in the options is
    /// `NSNull`, as Android's `JSONArray` holds `JSONObject.NULL`.
    @discardableResult
    @objc(setOnSubmitClick:)
    public func set(objcOnSubmitClick: ((String, [Any]) -> Void)?) -> Self {
        guard let objcOnSubmitClick else { return self }
        return set(onSubmitClick: { question, options in
            objcOnSubmitClick(question, options.map { $0.map { $0 as Any } ?? NSNull() })
        })
    }

    /// Sets what **Cancel** does. `nil` is ignored (CPK:394-399).
    @discardableResult
    @objc public func set(onBack: (() -> Void)?) -> Self {
        if let onBack { self.onBack = onBack }
        return self
    }

    /// Shows or hides v5's "Creating Poll…" alert. Showing it disables Send and
    /// hides Send's title; hiding it shows the title and **re-enables Send
    /// unconditionally**, valid form or not (CPK:220-229; android-bugs.md #38).
    @discardableResult
    @objc(setProgressVisible:)
    public func set(progressVisible: Bool) -> Self {
        set(progressVisible: progressVisible, completion: nil)
    }

    /// ``set(progressVisible:)``, with `completion` run once the alert is gone — or at
    /// once when there is none. The composer dismisses the form from it: a dismissal
    /// started while the alert animates out lands on the alert and leaves the form up.
    @discardableResult
    func set(progressVisible: Bool, completion: (() -> Void)?) -> Self {
        isProgressVisible = progressVisible
        isSendTextVisible = !progressVisible
        sendButton.isEnabled = !progressVisible
        applySendTitle()
        applySendLook()
        if progressVisible {
            presentProgressAlert()
            completion?()
        } else {
            dismissProgressAlert(completion: completion)
        }
        return self
    }

    /// Shows or hides Send's title (CPK:212-214).
    @discardableResult
    @objc(setSendButtonTextVisible:)
    public func set(sendButtonTextVisible: Bool) -> Self {
        isSendTextVisible = sendButtonTextVisible
        applySendTitle()
        return self
    }

    /// Shows or hides the error banner under the table (CPK:234-236).
    @discardableResult
    @objc(setErrorStateVisible:)
    public func set(errorStateVisible: Bool) -> Self {
        errorView.isHidden = !errorStateVisible
        return self
    }

    /// The error banner's text; `nil` clears it (CPK:241-243).
    @discardableResult
    @objc(setErrorMessage:)
    public func set(errorMessage: String?) -> Self {
        messageLabel.text = errorMessage ?? ""
        return self
    }

    /// Hides the title and **Cancel** — Android's title row — and keeps **Send**,
    /// which is the form's submit, not part of that row (CPK:340-345).
    @discardableResult
    @objc(setHideToolbar:)
    public func set(hideToolbar: Bool) -> Self {
        self.hideToolbar = hideToolbar
        updateToolbarVisibility()
        return self
    }

    /// The navigation bar's title. Default: `cometchat_poll` (CPK:436-438).
    ///
    /// `setWithTitle:` in Objective-C, not `setTitle:` — that selector is
    /// `UIViewController.title`'s setter, which this would override with a different
    /// return type and meaning.
    @discardableResult
    @objc(setWithTitle:)
    public func set(title: String) -> Self {
        titleLabel.text = title
        titleLabel.sizeToFit()
        return self
    }

    /// Back to the initial state: an empty question, two empty options, the
    /// error banner hidden (CPK:443-448). The progress alert is left as it is.
    @objc public func resetForm() {
        questionText = ""
        optionRows = ["", ""]
        tableView.reloadData()
        updateOptionsFilled()
        set(errorStateVisible: false)
        setSendButtonState()
    }

    // MARK: - Actions

    @objc func didCancelPressed() {
        onBack?()
    }

    /// Does nothing until ``set(onSubmitClick:)`` has been given a callback.
    @objc func didSendPressed() {
        guard let onSubmitClick else { return }
        onSubmitClick(questionText.kotlinTrimmed, Self.submittedOptions(optionRows))
    }

    /// CPK:364-380: each non-empty row trimmed at its index; `put(index, …)`
    /// pads skipped indices with null.
    static func submittedOptions(_ rows: [String]) -> [String?] {
        var out: [String?] = []
        for (index, row) in rows.enumerated() where !row.isEmpty {
            while out.count < index { out.append(nil) }
            out.append(row.kotlinTrimmed)
        }
        return out
    }

    // MARK: - Send

    /// CPK:194-207: the trimmed question non-empty and `isOptionsFilled`.
    func setSendButtonState() {
        sendButton.isEnabled = !questionText.kotlinTrimmed.isEmpty && isOptionsFilled
        applySendLook()
    }

    private func applySendTitle() {
        sendButton.setTitle(isSendTextVisible ? CometChatStrings.CreatePoll.send : nil, for: .normal)
        sendButton.sizeToFit()
    }

    /// v5's enabled and disabled title colours (V5P:319-327) and the View
    /// toolkit's enabled and disabled backgrounds (CPK:197-204).
    private func applySendLook() {
        let r = resolved
        let enabled = sendButton.isEnabled
        sendButton.setTitleColor(enabled ? r.sendText : theme.neutral400, for: .normal)
        sendButton.setTitleColor(theme.neutral400, for: .disabled)
        sendButton.backgroundColor = enabled ? r.sendBackground : r.disabledSendBackground
        // Compose's labels (plan.md E5).
        sendButton.accessibilityLabel = isProgressVisible ? CometChatStrings.CreatePoll.a11yCreatingPoll
            : enabled ? CometChatStrings.CreatePoll.a11ySendPoll
            : CometChatStrings.CreatePoll.a11ySendPollDisabled
    }

    private func updateToolbarVisibility() {
        titleLabel.isHidden = hideToolbar
        cancelButton.isHidden = hideToolbar
        navigationItem.leftBarButtonItem = hideToolbar ? nil : cancelBarButtonItem
    }

    // MARK: - Progress alert (V5P:263-272)

    private func presentProgressAlert() {
        if progressAlert == nil {
            let alert = UIAlertController(title: nil, message: CometChatStrings.CreatePoll.creatingPoll,
                                          preferredStyle: .alert)
            let indicator = UIActivityIndicatorView(frame: CGRect(x: 10, y: 5, width: 50, height: 50))
            indicator.hidesWhenStopped = true
            indicator.style = .medium
            indicator.color = resolved.progressColor
            indicator.accessibilityLabel = CometChatStrings.CreatePoll.a11yCreatingPoll
            indicator.accessibilityIdentifier = CreatePollAccessibilityID.progress
            indicator.startAnimating()
            alert.view.addSubview(indicator)
            progressAlert = alert
            progressIndicator = indicator
        }
        guard let alert = progressAlert, viewIfLoaded?.window != nil,
              alert.presentingViewController == nil, presentedViewController == nil else { return }
        isPresentingProgressAlert = true
        present(alert, animated: true) { [weak self] in
            self?.isPresentingProgressAlert = false
            // Hidden again while it was animating in.
            if self?.progressAlert !== alert {
                let after = self?.afterProgressAlert
                self?.afterProgressAlert = nil
                alert.dismiss(animated: true, completion: after)
            }
        }
    }

    private func dismissProgressAlert(completion: (() -> Void)? = nil) {
        guard let alert = progressAlert else {
            completion?()
            return
        }
        progressAlert = nil
        progressIndicator = nil
        if isPresentingProgressAlert {
            // The presentation's completion takes it down, then runs this.
            afterProgressAlert = completion
        } else if alert.presentingViewController != nil {
            alert.dismiss(animated: true, completion: completion)
        } else {
            completion?()
        }
    }

    // MARK: - Rows

    /// `true` once the request was made — a first appearance before the rows
    /// exist tries again on the next.
    private func focusQuestion() -> Bool {
        let ip = IndexPath(row: 0, section: Section.question.rawValue)
        guard let cell = tableView.cellForRow(at: ip) as? CometChatCreatePollQuestionCell else { return false }
        cell.question.becomeFirstResponder()
        return true
    }

    /// CPA:89-93.
    private func updateOptionsFilled() {
        isOptionsFilled = !(optionRows.first ?? "").kotlinTrimmed.isEmpty
            && optionRows.count > 1 && !optionRows[1].kotlinTrimmed.isEmpty
        setSendButtonState()
    }

    /// An option row's text changed — `PollOptionsAdapter`'s `onTextChanged`
    /// (CPA:140-172).
    func optionTextDidChange(in cell: CometChatCreatePollOptionCell, text: String) {
        guard let position = tableView.indexPath(for: cell)?.row, position < optionRows.count else { return }
        optionRows[position] = text
        updateOptionsFilled()

        cell.setDragHandleVisible(forText: text)
        guard !text.isEmpty, cell.isAddOperationPending else { return }
        if position == 0 || position == 1 {
            // A third row once both of the first two are filled (CPA:154-162).
            if !optionRows[0].kotlinTrimmed.isEmpty, !optionRows[1].kotlinTrimmed.isEmpty,
               optionRows.count == 2 {
                cell.isAddOperationPending = false
                appendOption()
            }
        } else if position == optionRows.count - 1, optionRows.count < Self.maxOptions {
            // Typing into the last row adds one, up to 12 (CPA:163-167).
            cell.isAddOperationPending = false
            appendOption()
        }
    }

    private func appendOption() {
        optionRows.append("")
        let ip = IndexPath(row: optionRows.count - 1, section: Section.options.rawValue)
        tableView.insertRows(at: [ip], with: .automatic)
        tableView.scrollToRow(at: ip, at: .none, animated: true)
        refreshOptionCorners()
    }

    /// Re-rounds the visible option rows after a row is added, removed or moved — only the
    /// card's first and last rows keep corners — and re-hangs the hairlines between them
    /// (appearance spec 20.5). A row that gains or loses its hairline changes height, so the
    /// rows are re-measured.
    private func refreshOptionCorners() {
        var dividersMoved = false
        for case let c as CometChatCreatePollOptionCell in tableView.visibleCells {
            guard let row = tableView.indexPath(for: c)?.row else { continue }
            c.cardCorners = CometChatCreatePollOptionCell.cardCorners(row: row, count: optionRows.count)
            dividersMoved = dividersMoved || c.showsDivider != (row > 0)
            c.showsDivider = row > 0
        }
        if dividersMoved { refreshRowHeights() }
    }

    /// An option lost focus: an **empty** — not blank — row is removed while
    /// there are more than two and it is not the last (CPA:95-108).
    func optionDidEndEditing(in cell: CometChatCreatePollOptionCell) {
        guard let position = tableView.indexPath(for: cell)?.row,
              position < optionRows.count, optionRows[position].isEmpty,
              optionRows.count != 2, position != optionRows.count - 1 else { return }
        optionRows.remove(at: position)
        tableView.deleteRows(at: [IndexPath(row: position, section: Section.options.rawValue)], with: .automatic)
        // `notifyItemRangeChanged` rebinds the rows after it (CPA:85): their
        // add-once flags reset. The Send state is NOT recomputed (#56).
        for case let c as CometChatCreatePollOptionCell in tableView.visibleCells {
            guard let row = tableView.indexPath(for: c)?.row, row >= position else { continue }
            c.isAddOperationPending = true
            c.setAccessibility(position: row + 1)
        }
        refreshOptionCorners()
    }

    private func questionTextDidChange(_ text: String) {
        questionText = text
        setSendButtonState()
    }

    private func refreshRowHeights() {
        UIView.performWithoutAnimation {
            tableView.performBatchUpdates(nil)
        }
    }

    // MARK: - Cell styling

    private func styleQuestionCell(_ cell: CometChatCreatePollQuestionCell) {
        let r = resolved
        // v5's `questionInputBoxBackground` (V5P:461), not the container's
        // background the View toolkit uses (CPK:275; #39, superseded by
        // appearance spec 20.2).
        cell.containerView.backgroundColor = r.questionBackground
        cell.containerView.layer.borderWidth = style.questionInputBoxBorderWidth
        cell.containerView.layer.borderColor = r.questionBoxBorder.cgColor
        cell.containerView.layer.cornerRadius = style.questionInputBoxCornerRadius
        cell.containerView.layer.masksToBounds = true
        cell.question.textColor = r.questionText
        cell.question.font = r.questionFont
        cell.question.tintColor = r.questionText
        cell.question.placeholderLabel.text = CometChatStrings.CreatePoll.askQuestion
        cell.question.placeholderLabel.textColor = r.questionPlaceholder
        cell.question.placeholderLabel.font = r.questionFont
        cell.question.accessibilityLabel = CometChatStrings.CreatePoll.a11yPollQuestionInput
        cell.question.accessibilityIdentifier = CreatePollAccessibilityID.question
    }

    private func styleOptionCell(_ cell: CometChatCreatePollOptionCell, row: Int) {
        let r = resolved
        // v5 styles the option box on the cell itself (V5P:562-568).
        cell.backgroundColor = r.optionBackground
        cell.layer.borderWidth = style.optionsInputBoxBorderWidth
        cell.layer.borderColor = r.optionBoxBorder.cgColor
        cell.boxCornerRadius = style.optionsInputBoxCornerRadius
        cell.layer.cornerRadius = style.optionsInputBoxCornerRadius
        cell.cardCorners = CometChatCreatePollOptionCell.cardCorners(row: row, count: optionRows.count)
        cell.layer.masksToBounds = true
        // v5's hairline above every option but the first (spec 20.5), drawn as the table's
        // separator would be.
        cell.divider.backgroundColor = tableView.separatorColor ?? r.separator
        cell.dividerInset = tableView.separatorInset.left
        cell.showsDivider = row > 0
        cell.reorderButton.setImage(r.dragImage, for: .normal)
        cell.reorderButton.tintColor = r.dragTint
        cell.option.textColor = r.optionText
        cell.option.font = r.optionFont
        cell.option.tintColor = r.optionText
        cell.option.placeholderLabel.text = CometChatStrings.CreatePoll.add
        cell.option.placeholderLabel.textColor = r.optionPlaceholder
        cell.option.placeholderLabel.font = r.optionFont
        cell.setAccessibility(position: row + 1)
    }

    // MARK: - Keyboard (V5P:99-111)

    @objc private func keyboardWillShow(_ notification: Notification) {
        guard let frame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let height: CGFloat
        if let window = view.window {
            let top = window.convert(frame, from: nil).origin.y
            height = top >= window.bounds.height ? 0 : max(0, window.bounds.height - top)
        } else {
            height = frame.height
        }
        tableView.contentInset = UIEdgeInsets(top: 0, left: 0, bottom: height, right: 0)
        tableView.verticalScrollIndicatorInsets = tableView.contentInset
    }

    @objc private func keyboardWillHide(_ notification: Notification) {
        tableView.contentInset = .zero
        tableView.verticalScrollIndicatorInsets = .zero
    }

    // MARK: - Tap to dismiss the keyboard (V5P:155-162)

    private func setupTapGesture() {
        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissKeyboard))
        tap.cancelsTouchesInView = false
        tap.delegate = self
        view.addGestureRecognizer(tap)
    }

    @objc private func dismissKeyboard() {
        view.endEditing(true)
    }

    // MARK: - Resolved style

    enum Section: Int, CaseIterable { case question, options }

    struct Resolved {
        var background, border, separator, titleColor, cancelColor: UIColor
        var titleFont: UIFont
        var sendText, sendBackground, disabledSendBackground, sendBorder: UIColor
        var sendFont: UIFont
        var progressColor, errorColor: UIColor
        var errorFont: UIFont
        var questionTitleColor, questionText, questionPlaceholder, questionBackground, questionBoxBorder: UIColor
        var questionTitleFont, questionFont: UIFont
        var optionsTitleColor, optionText, optionPlaceholder, optionBackground, optionBoxBorder: UIColor
        var optionsTitleFont, optionFont: UIFont
        var dragTint: UIColor
        var dragImage: UIImage?
    }

    /// ``style`` over ``theme``, with v5's defaults (`CreatePollStyle.swift:12-63`).
    var resolved: Resolved {
        let s = style, t = theme
        return Resolved(
            background: s.backgroundColor ?? t.background1,
            border: s.borderColor ?? t.strokeLight,
            // The options' dividers: v5's inset-grouped table sets no separator colour, so they
            // are the system's `UIColor.separator` — Core's `pollOptionDivider` (spec 20.5).
            separator: s.separatorColor ?? t.composerConstant(.pollOptionDivider),
            titleColor: s.titleColor ?? t.textPrimary,
            cancelColor: s.cancelButtonTextColor ?? t.textSecondary,
            // v5 declared Heading2 bold and never applied it — its title was the
            // navigation bar's own. The default keeps that look.
            titleFont: s.titleFont ?? UIFont.preferredFont(forTextStyle: .headline),
            sendText: s.sendButtonTextColor ?? t.textHighlight,   // v5 textColorHighlight
            sendBackground: s.sendButtonBackgroundColor ?? .clear,
            disabledSendBackground: s.disabledSubmitButtonBackgroundColor ?? .clear,
            sendBorder: s.sendButtonBorderColor ?? .clear,
            sendFont: s.sendButtonTextFont ?? t.heading4Medium,
            progressColor: s.progressIndicatorColor ?? t.iconTintSecondary,
            errorColor: s.errorTextColor ?? t.error,
            errorFont: s.errorTextFont ?? t.bodyRegular,
            questionTitleColor: s.questionTitleTextColor ?? t.textPrimary,
            questionText: s.questionTextColor ?? t.textPrimary,
            questionPlaceholder: s.questionPlaceholderColor ?? t.textTertiary,
            // v5 `questionInputBoxBackground` (CPS5:32) — no style field: the View
            // toolkit has none (createpoll.md §5.1), so it follows the theme.
            questionBackground: t.background3,
            questionBoxBorder: s.questionInputBoxBorderColor ?? t.strokeDefault,
            questionTitleFont: s.questionTitleTextFont ?? t.heading4Regular,
            questionFont: s.questionTextFont ?? t.bodyMedium,
            optionsTitleColor: s.optionsTitleTextColor ?? t.textPrimary,
            optionText: s.optionsTextColor ?? t.textPrimary,
            optionPlaceholder: s.optionsPlaceholderColor ?? t.textTertiary,
            // v5 `optionsInputBoxBackground` (CPS5:36). The View toolkit reads the
            // container's attribute here (CPKS:223-227; #39) — superseded by
            // appearance spec 20.2 ("v5 wins").
            optionBackground: s.optionsInputBoxBackground ?? t.background3,
            optionBoxBorder: s.optionsInputBoxBorderColor ?? t.strokeDefault,
            optionsTitleFont: s.optionsTitleTextFont ?? t.heading4Regular,
            optionFont: s.optionsTextFont ?? t.bodyMedium,
            dragTint: s.dragButtonTintColor ?? t.iconTintSecondary,
            // v5 `drag-options-icon` (CPS5:55), template in the catalog.
            dragImage: s.dragButtonImage ?? CometChatAsset.dragHandle.uiImage)
    }
}

// MARK: - Table

extension CometChatCreatePoll: UITableViewDataSource, UITableViewDelegate {

    /// Two sections: QUESTION and OPTIONS.
    open func numberOfSections(in tableView: UITableView) -> Int { Section.allCases.count }

    /// One row for the question; one per option row.
    open func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == Section.question.rawValue ? 1 : optionRows.count
    }

    /// The question cell, or an option cell with its text, drag handle and style.
    open func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        if indexPath.section == Section.question.rawValue {
            let cell = tableView.dequeueReusableCell(withIdentifier: CometChatCreatePollQuestionCell.reuseIdentifier,
                                                     for: indexPath) as! CometChatCreatePollQuestionCell
            cell.question.delegate = self
            cell.question.text = questionText
            styleQuestionCell(cell)
            return cell
        }
        let cell = tableView.dequeueReusableCell(withIdentifier: CometChatCreatePollOptionCell.reuseIdentifier,
                                                 for: indexPath) as! CometChatCreatePollOptionCell
        let text = optionRows[indexPath.row]
        cell.option.delegate = self
        cell.option.text = text
        cell.setDragHandleVisible(forText: text)
        // `bindView` resets the add-once flag (CPA:201).
        cell.isAddOperationPending = true
        styleOptionCell(cell, row: indexPath.row)
        return cell
    }

    /// v5's section headers, QUESTION and OPTIONS (V5P:420-447).
    open func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let r = resolved
        let header = UIView()
        header.backgroundColor = .clear
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        label.accessibilityTraits.insert(.header)
        header.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            label.trailingAnchor.constraint(equalTo: header.trailingAnchor),
            label.topAnchor.constraint(equalTo: header.topAnchor, constant: 8),
            label.bottomAnchor.constraint(equalTo: header.bottomAnchor, constant: -8),
        ])
        if section == Section.question.rawValue {
            label.text = CometChatStrings.CreatePoll.question
            label.textColor = r.questionTitleColor
            label.font = r.questionTitleFont
        } else {
            label.text = CometChatStrings.CreatePoll.options
            label.textColor = r.optionsTitleColor
            label.font = r.optionsTitleFont
        }
        return header
    }

    /// Self-sizing section headers.
    public func tableView(_ tableView: UITableView, heightForHeaderInSection section: Int) -> CGFloat {
        UITableView.automaticDimension
    }

    // Reordering — long-press drag. A move from or onto an EMPTY row is refused
    // (CPK:102-107); whitespace-only rows are not empty (#37).

    /// Only a non-empty option row can be dragged.
    public func tableView(_ tableView: UITableView, canMoveRowAt indexPath: IndexPath) -> Bool {
        indexPath.section == Section.options.rawValue
            && indexPath.row < optionRows.count && !optionRows[indexPath.row].isEmpty
    }

    /// A move onto an empty row, or out of OPTIONS, is refused: the row stays
    /// where it was.
    public func tableView(_ tableView: UITableView,
                          targetIndexPathForMoveFromRowAt sourceIndexPath: IndexPath,
                          toProposedIndexPath proposed: IndexPath) -> IndexPath {
        guard proposed.section == Section.options.rawValue, proposed.row < optionRows.count,
              !optionRows[proposed.row].isEmpty else { return sourceIndexPath }
        return proposed
    }

    /// `PollOptionsAdapter.moveItem` (CPA:66-73). The Send state is not
    /// recomputed (android-bugs.md #56).
    public func tableView(_ tableView: UITableView, moveRowAt sourceIndexPath: IndexPath,
                          to destinationIndexPath: IndexPath) {
        let from = sourceIndexPath.row, to = destinationIndexPath.row
        guard optionRows.indices.contains(from), optionRows.indices.contains(to) else { return }
        let item = optionRows.remove(at: from)
        optionRows.insert(item, at: to)
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            for case let c as CometChatCreatePollOptionCell in self.tableView.visibleCells {
                if let row = self.tableView.indexPath(for: c)?.row { c.setAccessibility(position: row + 1) }
            }
            self.refreshOptionCorners()
        }
    }

    /// No delete or insert control on any row — rows are removed on losing focus.
    public func tableView(_ tableView: UITableView, editingStyleForRowAt indexPath: IndexPath)
        -> UITableViewCell.EditingStyle { .none }

    /// Rows never indent.
    public func tableView(_ tableView: UITableView, shouldIndentWhileEditingRowAt indexPath: IndexPath) -> Bool {
        false
    }
}

extension CometChatCreatePoll: UITableViewDragDelegate {
    /// Starts a drag only on a row that ``tableView(_:canMoveRowAt:)`` allows.
    public func tableView(_ tableView: UITableView, itemsForBeginning session: UIDragSession,
                          at indexPath: IndexPath) -> [UIDragItem] {
        guard self.tableView(tableView, canMoveRowAt: indexPath) else { return [] }
        let item = UIDragItem(itemProvider: NSItemProvider())
        item.localObject = optionRows[indexPath.row]
        return [item]
    }
}

// MARK: - Text

extension CometChatCreatePoll: UITextViewDelegate {

    /// Records the question's or an option's new text: re-checks Send, and for an
    /// option shows its drag handle and may append a row.
    public func textViewDidChange(_ textView: UITextView) {
        (textView as? CreatePollTextView)?.refreshPlaceholder()
        if let cell = textView.enclosingCell as? CometChatCreatePollOptionCell {
            optionTextDidChange(in: cell, text: textView.text ?? "")
        } else {
            questionTextDidChange(textView.text ?? "")
        }
        refreshRowHeights()
    }

    /// An option that loses focus while empty is removed, unless there are only
    /// two rows or it is the last.
    public func textViewDidEndEditing(_ textView: UITextView) {
        if let cell = textView.enclosingCell as? CometChatCreatePollOptionCell {
            optionDidEndEditing(in: cell)
        }
    }
}

extension CometChatCreatePoll: UIGestureRecognizerDelegate {
    /// Taps inside an input keep going to the input.
    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        !(touch.view is UITextView) && !(touch.view?.superview is UITextView)
    }
}

private extension UIView {
    var enclosingCell: UITableViewCell? {
        var v = superview
        while let current = v {
            if let cell = current as? UITableViewCell { return cell }
            v = current.superview
        }
        return nil
    }
}

fileprivate extension String {
    /// Kotlin's `String.trim()`: strips leading and trailing whitespace.
    var kotlinTrimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
