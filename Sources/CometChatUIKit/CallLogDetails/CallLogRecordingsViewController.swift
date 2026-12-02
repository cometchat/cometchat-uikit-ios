import UIKit
import CometChatCore

/// The Recording tab: v5's `CallLogRecordingsVC` and `CallRecordingTVC` — the recording's id,
/// its start date, then a 24-pt play and a 24-pt download in `iconTintHighlight`, 24 apart, 20
/// from each edge. With no recordings, v5's empty state: `phone.fill`, "No Call Recordings",
/// "Record a call to see call recordings listed here."
final class CallLogRecordingsViewController: UIViewController, UITableViewDataSource {
    let tableView = UITableView(frame: .zero, style: .plain)
    let emptyStateView = CallLogsStateUIView(showsRetry: false)
    private(set) var recordings: [ChatCallRecording] = []
    /// The recordings, by id, whose download is running — the store's, pushed by the screen.
    private(set) var downloading: Set<String> = []
    private var log: ChatCallLog?
    private var look: CallLogDetailsLook
    var onPlay: ((ChatCallRecording) -> Void)?
    /// The recording, and the button that asked — what the share sheet's popover points at.
    var onDownload: ((ChatCallRecording, UIView) -> Void)?

    init(look: CallLogDetailsLook) {
        self.look = look
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.separatorStyle = .none
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 65
        tableView.sectionHeaderTopPadding = 0
        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.allowsSelection = false
        tableView.accessibilityIdentifier = "cometchat.callLogDetails.recordings"
        tableView.register(CallLogRecordingCell.self, forCellReuseIdentifier: CallLogRecordingCell.reuseIdentifier)
        view.cometChatEmbed(tableView)
        emptyStateView.translatesAutoresizingMaskIntoConstraints = false
        emptyStateView.accessibilityIdentifier = "cometchat.callLogDetails.noRecordings"
        view.addSubview(emptyStateView)
        NSLayoutConstraint.activate([
            emptyStateView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyStateView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            emptyStateView.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 1 / 1.5),
        ])
        render()
    }

    func show(_ log: ChatCallLog, look: CallLogDetailsLook) {
        self.log = log
        self.look = look
        recordings = log.recordings
        if isViewLoaded { render() }
    }

    /// v5 swaps the download button for a spinner while a download runs (`CallLogRecordingsVC.swift`
    /// `updateDownloadingStatus`).
    func showDownloading(_ ids: Set<String>) {
        guard ids != downloading else { return }
        downloading = ids
        if isViewLoaded { tableView.reloadData() }
    }

    private func render() {
        look.applyState(to: emptyStateView, error: false, title: CometChatStrings.callLogNoRecordingsTitle,
                        subtitle: CometChatStrings.callLogNoRecordingsSubtitle)
        emptyStateView.isHidden = !recordings.isEmpty
        tableView.isHidden = recordings.isEmpty
        tableView.reloadData()
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { recordings.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let dequeued = tableView.dequeueReusableCell(withIdentifier: CallLogRecordingCell.reuseIdentifier,
                                                     for: indexPath)
        guard let cell = dequeued as? CallLogRecordingCell, let log else { return dequeued }
        let recording = recordings[indexPath.row]
        cell.configure(recording, dateText: callLogRecordingDateText(recording, of: log), look: look)
        cell.showDownloading(downloading.contains(recording.id))
        cell.onPlay = { [weak self] in self?.onPlay?(recording) }
        cell.onDownload = { [weak self, weak cell] in
            guard let cell else { return }
            self?.onDownload?(recording, cell.downloadButton)
        }
        return cell
    }
}

/// One recording: the id and the date as one element, then the two buttons.
final class CallLogRecordingCell: UITableViewCell {
    static let reuseIdentifier = "CometChatCallLogRecording"
    let idLabel = UILabel()
    let dateLabel = UILabel()
    let playButton: UIButton = HitAreaButton(type: .system)
    let downloadButton: UIButton = HitAreaButton(type: .system)
    let downloadingIndicator = UIActivityIndicatorView(style: .medium)
    private let text = UIStackView()
    var onPlay: (() -> Void)?
    var onDownload: (() -> Void)?

    /// v5 sets unconfigured symbols on 24-pt buttons, which draws them at their natural 17 pt.
    static let actionGlyphPointSize: CGFloat = 17

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        for label in [idLabel, dateLabel] {
            label.adjustsFontForContentSizeCategory = true
            label.numberOfLines = 0
        }
        text.addArrangedSubview(idLabel)
        text.addArrangedSubview(dateLabel)
        text.axis = .vertical; text.spacing = 4; text.alignment = .leading
        text.isAccessibilityElement = true
        let symbol = UIImage.SymbolConfiguration(pointSize: Self.actionGlyphPointSize)
        playButton.setImage(UIImage(systemName: "play", withConfiguration: symbol), for: .normal)
        playButton.accessibilityLabel = CometChatStrings.a11yPlayRecording
        playButton.accessibilityIdentifier = "cometchat.callLogDetails.recording.play"
        playButton.addTarget(self, action: #selector(playTapped), for: .touchUpInside)
        downloadButton.setImage(UIImage(systemName: "arrow.down.circle", withConfiguration: symbol), for: .normal)
        downloadButton.accessibilityLabel = CometChatStrings.downloadAccessibility
        downloadButton.accessibilityIdentifier = "cometchat.callLogDetails.recording.download"
        downloadButton.addTarget(self, action: #selector(downloadTapped), for: .touchUpInside)
        downloadingIndicator.hidesWhenStopped = true
        downloadingIndicator.accessibilityIdentifier = "cometchat.callLogDetails.recording.downloading"
        for v in [text, playButton, downloadButton, downloadingIndicator] as [UIView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            contentView.addSubview(v)
        }
        let bottom = text.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8)
        bottom.priority = .init(999)
        NSLayoutConstraint.activate([
            text.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 8),
            bottom,
            text.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            text.trailingAnchor.constraint(lessThanOrEqualTo: playButton.leadingAnchor, constant: -8),
            playButton.widthAnchor.constraint(equalToConstant: 24),
            playButton.heightAnchor.constraint(equalToConstant: 24),
            playButton.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            downloadButton.leadingAnchor.constraint(equalTo: playButton.trailingAnchor, constant: 24),
            downloadButton.widthAnchor.constraint(equalToConstant: 24),
            downloadButton.heightAnchor.constraint(equalToConstant: 24),
            downloadButton.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            downloadButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            downloadingIndicator.centerXAnchor.constraint(equalTo: downloadButton.centerXAnchor),
            downloadingIndicator.centerYAnchor.constraint(equalTo: downloadButton.centerYAnchor),
        ])
        accessibilityElements = [text, playButton, downloadButton]
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func configure(_ recording: ChatCallRecording, dateText: String, look: CallLogDetailsLook) {
        idLabel.text = recording.id
        idLabel.font = look.rowTitleFont
        idLabel.textColor = look.rowTitleColor
        dateLabel.text = dateText
        dateLabel.font = look.recordingDateFont
        dateLabel.textColor = look.rowSubtitleColor
        text.accessibilityLabel = "\(recording.id), \(dateText)"
        playButton.tintColor = look.recordingActionTint
        downloadButton.tintColor = look.recordingActionTint
        downloadingIndicator.color = look.recordingActionTint
    }

    /// The spinner in the download button's place, as v5's `configure(with:)`.
    func showDownloading(_ on: Bool) {
        downloadButton.isHidden = on
        if on { downloadingIndicator.startAnimating() } else { downloadingIndicator.stopAnimating() }
        accessibilityElements = on ? [text, playButton, downloadingIndicator] : [text, playButton, downloadButton]
    }

    @objc private func playTapped() { onPlay?() }
    @objc private func downloadTapped() { onDownload?() }

    override func prepareForReuse() {
        super.prepareForReuse()
        onPlay = nil
        onDownload = nil
    }
}
