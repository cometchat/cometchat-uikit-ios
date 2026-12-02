import UIKit
import CometChatCore

/// The History tab: the calls with this log's counterpart — the details store's second
/// `CallLogsStore` — as v5's `CallHistoyTVC` draws them: a 24-pt direction icon 20 from the
/// leading edge, 12 to the direction and the date, the duration 16 from the trailing edge, 65 pt
/// a row (:79-87). Unlike v5's sample, it pages: the last row asks for more, and v5's 44-pt
/// footer spins while it comes. A spinner while page one loads, v5's empty state, and the error
/// state with Retry.
final class CallLogHistoryViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    let tableView = UITableView(frame: .zero, style: .plain)
    let loadingIndicator = UIActivityIndicatorView(style: .medium)
    let emptyStateView = CallLogsStateUIView(showsRetry: false)
    let errorStateView = CallLogsStateUIView(showsRetry: true)
    let footerSpinner = UIActivityIndicatorView(style: .medium)
    private let footerView = UIView(frame: CGRect(x: 0, y: 0, width: 0, height: 44))
    let history: CallLogsStore
    private(set) var logs: [ChatCallLog] = []
    private var hasMore = false
    private var look: CallLogDetailsLook

    init(history: CallLogsStore, look: CallLogDetailsLook) {
        self.history = history
        self.look = look
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.separatorStyle = .none
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = CallLogDetailsLook.historyRowHeight
        tableView.sectionHeaderTopPadding = 0
        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.delegate = self
        tableView.allowsSelection = false
        tableView.accessibilityIdentifier = "cometchat.callLogDetails.history"
        tableView.register(CallLogHistoryCell.self, forCellReuseIdentifier: CallLogHistoryCell.reuseIdentifier)
        view.cometChatEmbed(tableView)

        footerSpinner.translatesAutoresizingMaskIntoConstraints = false
        footerSpinner.hidesWhenStopped = true
        footerSpinner.accessibilityLabel = CometChatStrings.loadingMore
        footerSpinner.accessibilityIdentifier = "cometchat.callLogDetails.history.pagingFooter"
        footerView.addSubview(footerSpinner)
        NSLayoutConstraint.activate([
            footerSpinner.centerXAnchor.constraint(equalTo: footerView.centerXAnchor),
            footerSpinner.centerYAnchor.constraint(equalTo: footerView.centerYAnchor),
        ])

        loadingIndicator.hidesWhenStopped = true
        loadingIndicator.accessibilityLabel = CometChatStrings.a11yLoadingCallLogs
        loadingIndicator.accessibilityIdentifier = "cometchat.callLogDetails.history.loading"
        emptyStateView.accessibilityIdentifier = "cometchat.callLogDetails.history.empty"
        errorStateView.accessibilityIdentifier = "cometchat.callLogDetails.history.error"
        errorStateView.onRetry = { [weak self] in self?.history.retry() }
        for v in [loadingIndicator, emptyStateView, errorStateView] as [UIView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(v)
            NSLayoutConstraint.activate([
                v.centerXAnchor.constraint(equalTo: view.centerXAnchor),
                v.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            ])
        }
        NSLayoutConstraint.activate([
            emptyStateView.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 1 / 1.5),
            errorStateView.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 1 / 1.5),
        ])
        applyLook()
        observe()
    }

    func apply(_ look: CallLogDetailsLook) {
        self.look = look
        if isViewLoaded { applyLook(); tableView.reloadData() }
    }

    private func applyLook() {
        loadingIndicator.color = look.theme.iconTintSecondary
        look.applyState(to: emptyStateView, error: false, title: CometChatStrings.callLogsEmptyTitle,
                        subtitle: CometChatStrings.callLogsEmptySubtitle)
        look.applyState(to: errorStateView, error: true, title: CometChatStrings.callLogsErrorTitle,
                        subtitle: CometChatStrings.callLogsErrorSubtitle)
    }

    /// Bridges `@Observable` into UIKit — re-armed after every change, because
    /// `withObservationTracking` fires once.
    private func observe() {
        render()
        withObservationTracking {
            _ = history.state
        } onChange: { [weak self] in
            Task { @MainActor in self?.observe() }
        }
    }

    private func render() {
        let state = history.state
        loadingIndicator.stopAnimating()
        emptyStateView.isHidden = true
        errorStateView.isHidden = true
        var paginating = false
        switch state {
        case .loading:
            logs = []; hasMore = false
            loadingIndicator.startAnimating()
        case .populated(let list, let more):
            logs = list; hasMore = more
        case .paginating(let list):
            logs = list; hasMore = false; paginating = true
        case .empty:
            logs = []; hasMore = false
            emptyStateView.isHidden = false
        case .error:
            logs = []; hasMore = false
            errorStateView.isHidden = false
        }
        if paginating { footerSpinner.startAnimating() } else { footerSpinner.stopAnimating() }
        tableView.tableFooterView = paginating ? footerView : UIView(frame: .zero)
        tableView.reloadData()
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { logs.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let dequeued = tableView.dequeueReusableCell(withIdentifier: CallLogHistoryCell.reuseIdentifier, for: indexPath)
        (dequeued as? CallLogHistoryCell)?.configure(logs[indexPath.row], look: look)
        return dequeued
    }

    /// The next page when the last row is about to show, while there is more.
    func tableView(_ tableView: UITableView, willDisplay cell: UITableViewCell, forRowAt indexPath: IndexPath) {
        guard hasMore, indexPath.row == logs.count - 1 else { return }
        Task { @MainActor [history] in await history.fetchNext() }
    }
}

/// One past call with the counterpart, one accessibility element.
final class CallLogHistoryCell: UITableViewCell {
    static let reuseIdentifier = "CometChatCallLogHistory"
    let directionImageView = UIImageView()
    let directionLabel = UILabel()
    let dateLabel = UILabel()
    let durationLabel = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        directionImageView.contentMode = .center
        for label in [directionLabel, dateLabel, durationLabel] {
            label.adjustsFontForContentSizeCategory = true
            label.numberOfLines = 0
        }
        durationLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        let text = UIStackView(arrangedSubviews: [directionLabel, dateLabel])
        text.axis = .vertical; text.spacing = 4; text.alignment = .leading
        let row = UIStackView(arrangedSubviews: [directionImageView, text, UIView(), durationLabel])
        row.axis = .horizontal; row.spacing = 12; row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        directionImageView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(row)
        let bottom = row.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8)
        bottom.priority = .init(999)
        NSLayoutConstraint.activate([
            directionImageView.widthAnchor.constraint(equalToConstant: 24),
            directionImageView.heightAnchor.constraint(equalToConstant: 24),
            row.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            bottom,
            row.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            row.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: CallLogDetailsLook.historyRowHeight),
        ])
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func configure(_ log: ChatCallLog, look: CallLogDetailsLook) {
        let icon = look.directionIcon(log.direction, box: 24)
        directionImageView.image = icon.image.imageFlippedForRightToLeftLayoutDirection()
        directionImageView.tintColor = icon.tint
        // A symbol is configured at the box's size and centred; art fills the box, as v5's image view
        // stretched its `missed_call_image` (default `.scaleToFill`, `CallHistoyTVC.swift`:17-21).
        directionImageView.contentMode = icon.image.isSymbolImage ? .center : .scaleToFill
        directionLabel.text = CallLogsText.direction(log.direction)
        directionLabel.font = look.rowTitleFont
        directionLabel.textColor = look.rowTitleColor
        let date = CallLogsText.date(for: log)
        dateLabel.text = date
        dateLabel.font = look.rowSubtitleFont
        dateLabel.textColor = look.rowSubtitleColor
        // A call that never connected: v5's "----" in `textTertiary` (`CallLogHistoryVC.swift`).
        let duration = CallLogsText.historyDuration(seconds: log.durationSeconds)
        durationLabel.text = duration
        durationLabel.font = look.rowDurationFont
        durationLabel.textColor = CallLogsText.hasDuration(seconds: log.durationSeconds)
            ? look.rowDurationColor : look.rowDurationEmptyColor
        accessibilityLabel = [directionLabel.text, date, duration].compactMap { $0 }.joined(separator: ", ")
    }
}
