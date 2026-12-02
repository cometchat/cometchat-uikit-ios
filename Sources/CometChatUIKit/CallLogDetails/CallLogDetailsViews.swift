import UIKit
import AVKit
import CometChatCore

// The pieces of the Call Log details screen the three tabs share: the resolved look, the info
// card, the tab strip and the recordings' default actions. The layout is v5's sample screen
// (`CallLogDetailsVC.swift`:95-140, 279-327, 420-510), as `CometChatUI`'s pure screen draws it;
// every word comes from Core's `CallLogsText`.

/// The tabs, in v5's order.
enum CallLogDetailsPage: Int, CaseIterable {
    case participants, recording, history

    var title: String {
        switch self {
        case .participants: CometChatStrings.callLogParticipants
        case .recording:    CometChatStrings.callLogRecording
        case .history:      CometChatStrings.callLogHistory
        }
    }

    var identifier: String {
        switch self {
        case .participants: "participants"
        case .recording:    "recording"
        case .history:      "history"
        }
    }
}

/// The style against the theme, with v5's defaults — resolved when a view draws, so a theme
/// change reaches whatever the style left alone.
@MainActor
struct CallLogDetailsLook {
    let style: CometChatCallLogDetailsStyle
    let theme: CometChatUIKitTheme

    var background: UIColor { style.backgroundColor ?? theme.background1 }                   // V5D:267
    var barItemsTint: UIColor { style.navigationBarItemsTintColor ?? theme.iconTintPrimary }  // V5D:271
    var cardBackground: UIColor { style.infoCardBackgroundColor ?? theme.background3 }       // V5D:97
    var cardCornerRadius: CGFloat { style.infoCardCornerRadius >= 0 ? style.infoCardCornerRadius : 4 }
    var cardTitleColor: UIColor { style.infoCardTitleColor ?? theme.textPrimary }
    var cardTitleFont: UIFont { style.infoCardTitleFont ?? theme.heading4Medium }
    var cardDateColor: UIColor { style.infoCardDateColor ?? theme.textSecondary }
    var cardDateFont: UIFont { style.infoCardDateFont ?? theme.bodyRegular }
    var cardDurationColor: UIColor { style.infoCardDurationColor ?? theme.textPrimary }
    var cardDurationFont: UIFont { style.infoCardDurationFont ?? theme.caption1Medium }
    var tabTextColor: UIColor { style.tabTextColor ?? theme.textPrimary }                   // V5D:432
    var tabSelectedTextColor: UIColor { style.tabSelectedTextColor ?? theme.textHighlight } // V5D:429
    var tabTextFont: UIFont { style.tabTextFont ?? theme.heading4Medium }
    var tabIndicatorColor: UIColor { style.tabIndicatorColor ?? theme.primary }
    var tabSeparatorColor: UIColor { style.tabSeparatorColor ?? theme.strokeDefault }
    var rowTitleColor: UIColor { style.rowTitleColor ?? theme.textPrimary }
    var rowTitleFont: UIFont { style.rowTitleFont ?? theme.heading4Medium }
    var rowSubtitleColor: UIColor { style.rowSubtitleColor ?? theme.textSecondary }
    var rowSubtitleFont: UIFont { style.rowSubtitleFont ?? theme.bodyRegular }
    var recordingDateFont: UIFont { style.recordingDateFont ?? theme.buttonRegular }
    var rowDurationColor: UIColor { style.rowDurationColor ?? theme.textPrimary }
    var rowDurationFont: UIFont { style.rowDurationFont ?? theme.caption1Medium }
    /// A duration v5 writes as a stand-in ("0s", "----") is in `textTertiary`.
    var rowDurationEmptyColor: UIColor { theme.textTertiary }
    var recordingActionTint: UIColor { style.recordingActionTint ?? theme.iconTintHighlight }

    // The message header as v5 dresses it on this screen alone (V5D:30-32, 42-52, 66-80, 283-284).
    var headerTitleFont: UIFont { theme.heading4Medium }
    var headerSubtitleFont: UIFont { theme.bodyRegular }
    var callButtonStroke: UIColor { theme.strokeDefault }
    static let headerAvatarSize: CGFloat = 60
    static let headerHeight: CGFloat = 65
    static let callButtonStrokeWidth: CGFloat = 1
    static let callButtonCornerRadius: CGFloat = 8
    static let callButtonPadding: CGFloat = 8
    /// v5's History row (`CallLogHistoryVC.swift` `heightForRowAt`).
    static let historyRowHeight: CGFloat = 72

    /// A direction's icon and tint. The arrows are SF Symbols drawn at the box's size; the
    /// missed icon is art and fills the box.
    func directionIcon(_ direction: ChatCallDirection, box: CGFloat) -> (image: UIImage, tint: UIColor) {
        let symbol = UIImage.SymbolConfiguration(pointSize: box)
        switch direction {
        case .incoming:
            return ((style.incomingCallIcon ?? UIImage(systemName: "arrow.down.left", withConfiguration: symbol)
                     ?? UIImage()).withRenderingMode(.alwaysTemplate),
                    style.incomingCallIconTint ?? theme.success)
        case .outgoing:
            return ((style.outgoingCallIcon ?? UIImage(systemName: "arrow.up.right", withConfiguration: symbol)
                     ?? UIImage()).withRenderingMode(.alwaysTemplate),
                    style.outgoingCallIconTint ?? theme.success)
        case .missed:
            return ((style.missedCallIcon ?? CometChatAsset.callMissed.uiImage).withRenderingMode(.alwaysTemplate),
                    style.missedCallIconTint ?? theme.error)
        }
    }

    /// The empty Recording tab, and History's empty and error screens.
    func applyState(to view: CallLogsStateUIView, error: Bool, title: String, subtitle: String) {
        if error {
            view.imageView.image = CometChatAsset.errorState.uiImage
        } else {
            view.imageView.image = UIImage(systemName: "phone.fill")?.withRenderingMode(.alwaysTemplate)
            view.imageView.tintColor = style.emptyStateIconTint ?? theme.neutral300
        }
        view.titleLabel.text = title
        view.titleLabel.font = (error ? style.errorStateTitleFont : style.emptyStateTitleFont) ?? theme.heading3Bold
        view.titleLabel.textColor = (error ? style.errorStateTitleColor : style.emptyStateTitleColor) ?? theme.textPrimary
        view.subtitleLabel.text = subtitle
        view.subtitleLabel.font = (error ? style.errorStateSubtitleFont : style.emptyStateSubtitleFont)
            ?? theme.bodyRegular
        view.subtitleLabel.textColor = (error ? style.errorStateSubtitleColor : style.emptyStateSubtitleColor)
            ?? theme.textSecondary
        let retry = view.retryButton
        retry.setTitleColor(style.retryButtonTextColor ?? theme.white, for: .normal)
        retry.titleLabel?.font = theme.buttonMedium
        retry.backgroundColor = style.retryButtonBackgroundColor ?? theme.primary
        retry.layer.cornerRadius = style.retryButtonCornerRadius >= 0 ? style.retryButtonCornerRadius : 8
    }
}

/// The date of a recording, written by the same mapper as every call date: Core's
/// `CallLogsText.date` takes a log, so the recording's start is put on a copy of this one.
func callLogRecordingDateText(_ recording: ChatCallRecording, of log: ChatCallLog) -> String {
    let moved = ChatCallLog(sessionID: log.sessionID, initiator: log.initiator, receiver: log.receiver,
                            kind: log.kind, status: log.status, category: log.category,
                            direction: log.direction, initiatedAt: recording.startedAt ?? log.initiatedAt)
    return CallLogsText.date(for: moved)
}

// MARK: - The info card

/// v5's `currentCallDetailView` (V5D:95-140, 300-327): 72 pt on `background3`, radius 4, 10 in
/// from each side; a 24-pt direction icon 20 from the leading edge, 12 to the direction and the
/// date (4 apart), the duration 16 from the trailing edge. One accessibility element.
final class CallLogInfoCardView: UIView {
    let directionImageView = UIImageView()
    let directionLabel = UILabel()
    let dateLabel = UILabel()
    let durationLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        directionImageView.contentMode = .center
        for label in [directionLabel, dateLabel, durationLabel] {
            label.adjustsFontForContentSizeCategory = true
            label.numberOfLines = 0
        }
        durationLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        durationLabel.accessibilityIdentifier = "cometchat.callLogDetails.duration"
        let text = UIStackView(arrangedSubviews: [directionLabel, dateLabel])
        text.axis = .vertical; text.spacing = 4; text.alignment = .leading
        let row = UIStackView(arrangedSubviews: [directionImageView, text, UIView(), durationLabel])
        row.axis = .horizontal; row.spacing = 12; row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        directionImageView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            directionImageView.widthAnchor.constraint(equalToConstant: 24),
            directionImageView.heightAnchor.constraint(equalToConstant: 24),
            row.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 72),
        ])
        isAccessibilityElement = true
        accessibilityIdentifier = "cometchat.callLogDetails.infoCard"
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
        directionLabel.font = look.cardTitleFont
        directionLabel.textColor = look.cardTitleColor
        dateLabel.text = CallLogsText.date(for: log)
        dateLabel.font = look.cardDateFont
        dateLabel.textColor = look.cardDateColor
        // v5 writes "0s" for a call that never connected (`CallLogDetailsVC.swift`:331).
        let duration = CallLogsText.detailsDuration(seconds: log.durationSeconds)
        durationLabel.text = duration
        durationLabel.font = look.cardDurationFont
        durationLabel.textColor = look.cardDurationColor
        backgroundColor = look.cardBackground
        layer.cornerRadius = look.cardCornerRadius
        accessibilityLabel = [directionLabel.text, dateLabel.text, duration].compactMap { $0 }.joined(separator: ", ")
    }
}

// MARK: - The tab strip

/// One tab: the label 8 above a 3-pt bar that shows on the selected tab.
final class CallLogDetailsTabButton: UIControl {
    let page: CallLogDetailsPage
    let label = UILabel()
    let indicator = UIView()

    init(page: CallLogDetailsPage) {
        self.page = page
        super.init(frame: .zero)
        label.text = page.title
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.7
        label.adjustsFontForContentSizeCategory = true
        for v in [label, indicator] as [UIView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            v.isUserInteractionEnabled = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            label.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: 8),
            label.bottomAnchor.constraint(equalTo: indicator.topAnchor, constant: -8),
            indicator.leadingAnchor.constraint(equalTo: leadingAnchor),
            indicator.trailingAnchor.constraint(equalTo: trailingAnchor),
            indicator.bottomAnchor.constraint(equalTo: bottomAnchor),
            indicator.heightAnchor.constraint(equalToConstant: 3),
        ])
        isAccessibilityElement = true
        accessibilityLabel = page.title
        accessibilityIdentifier = "cometchat.callLogDetails.tab.\(page.identifier)"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func apply(selected: Bool, look: CallLogDetailsLook) {
        label.font = look.tabTextFont
        label.textColor = selected ? look.tabSelectedTextColor : look.tabTextColor
        indicator.backgroundColor = selected ? look.tabIndicatorColor : .clear
        accessibilityTraits = selected ? [.button, .selected] : .button
    }
}

/// v5's tab strip (V5D:420-440, 485-510): three equal tabs, 50 pt tall, the label 8 above a 3-pt
/// `primary` bar on the selected one, a 1-pt line under the strip.
final class CallLogDetailsTabBar: UIView {
    let tabs: [CallLogDetailsTabButton] = CallLogDetailsPage.allCases.map { CallLogDetailsTabButton(page: $0) }
    let separator = UIView()
    private(set) var selected: CallLogDetailsPage = .participants
    private var look: CallLogDetailsLook?
    var onSelect: ((CallLogDetailsPage) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        let row = UIStackView(arrangedSubviews: tabs)
        row.axis = .horizontal; row.distribution = .fillEqually
        row.translatesAutoresizingMaskIntoConstraints = false
        separator.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        addSubview(separator)
        // v5's 50 pt, held there: "at least 50" alone left the strip free to grow, and Auto Layout
        // grew it to the bottom of the screen, which left the pager — it has no height of its own —
        // and so every tab page with none. Exactly 50 below required still grows the strip for a
        // Dynamic Type size whose label needs more.
        let height = row.heightAnchor.constraint(equalToConstant: 50)
        height.priority = .defaultHigh
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor),
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
            row.heightAnchor.constraint(greaterThanOrEqualToConstant: 50),
            height,
            separator.topAnchor.constraint(equalTo: row.bottomAnchor),
            separator.leadingAnchor.constraint(equalTo: leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: trailingAnchor),
            separator.bottomAnchor.constraint(equalTo: bottomAnchor),
            separator.heightAnchor.constraint(equalToConstant: 1),
        ])
        for tab in tabs { tab.addTarget(self, action: #selector(tapped(_:)), for: .touchUpInside) }
        accessibilityElements = tabs
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func tapped(_ sender: CallLogDetailsTabButton) {
        select(sender.page)
        onSelect?(sender.page)
    }

    func select(_ page: CallLogDetailsPage) {
        selected = page
        render()
    }

    func apply(_ look: CallLogDetailsLook) {
        self.look = look
        render()
    }

    private func render() {
        guard let look else { return }
        separator.backgroundColor = look.tabSeparatorColor
        for tab in tabs { tab.apply(selected: tab.page == selected, look: look) }
    }
}

// MARK: - The recordings' defaults

/// What the Recording tab's two buttons do: play in `AVPlayerViewController`, full screen; save
/// to `Documents/`, then the share sheet. Nothing when the recording has no URL, or the download
/// is refused or fails — the downloader logs it. The SwiftUI toolkit's `CallRecordingActions`, in
/// UIKit.
@MainActor
final class CallRecordingUIActions {
    var downloader = MediaDownloader(behavior: .uiKit)
    /// Presents the player or the share sheet. Set by the screen; replaced by tests.
    var present: (UIViewController) -> Void = { _ in }
    /// The share sheet for a saved file. Replaced by tests: a share sheet in a test host with no
    /// window scene takes the process down.
    var makeShareSheet: (URL) -> UIViewController = { file in
        UIActivityViewController(activityItems: [file], applicationActivities: nil)
    }
    /// The last download in flight, so a test can wait for it.
    private(set) var lastTask: Task<Void, Never>?

    func play(_ recording: ChatCallRecording) {
        guard let url = recording.url else { return }
        present(SystemVideoPlayer.makeController(url: url))
    }

    /// Saves the recording, then offers it to the share sheet — on a regular width a popover
    /// pointing at `source`, the button that asked (WS-13 K2). `store`, when given, hears the
    /// download start and end — the spinner in the button's place.
    func download(_ recording: ChatCallRecording, from source: UIView? = nil,
                  marking store: CallLogDetailsStore? = nil) {
        guard let url = recording.url,
              let task = downloader.download(url: url.absoluteString, fileName: Self.fileName(for: recording))
        else { return }
        store?.recordingDownloadStarted(recording.id)
        lastTask = Task { [weak self, weak source] in
            let file = await task.value
            store?.recordingDownloadEnded(recording.id)
            guard let file, let self else { return }
            let sheet = self.makeShareSheet(file)
            if let source, let popover = sheet.popoverPresentationController {
                popover.sourceView = source
                popover.sourceRect = source.bounds
            }
            self.present(sheet)
        }
    }

    /// The URL's file name, else the recording's id — the SwiftUI toolkit's rule.
    static func fileName(for recording: ChatCallRecording) -> String {
        let name = recording.url?.lastPathComponent ?? ""
        return name.isEmpty || name == "/" ? "\(recording.id).mp4" : name
    }
}
