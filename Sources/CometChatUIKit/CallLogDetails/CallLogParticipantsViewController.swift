import UIKit
import CometChatCore

/// The Participants tab: v5's `CallLogParticipantsVC` (:50-82) — a 48-pt avatar, the name, the
/// call's date under it, and the participant's time in the call at the trailing edge. The
/// participants come from the log itself; nothing is fetched.
final class CallLogParticipantsViewController: UIViewController, UITableViewDataSource {
    let tableView = UITableView(frame: .zero, style: .plain)
    private(set) var participants: [ChatCallParticipant] = []
    private var dateText = ""
    private var look: CallLogDetailsLook

    init(look: CallLogDetailsLook) {
        self.look = look
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        tableView.separatorStyle = .none
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 72
        tableView.sectionHeaderTopPadding = 0
        tableView.backgroundColor = .clear
        tableView.dataSource = self
        tableView.allowsSelection = false
        tableView.accessibilityIdentifier = "cometchat.callLogDetails.participants"
        tableView.register(CallLogParticipantCell.self, forCellReuseIdentifier: CallLogParticipantCell.reuseIdentifier)
        view.cometChatEmbed(tableView)
    }

    func show(_ log: ChatCallLog, look: CallLogDetailsLook) {
        self.look = look
        participants = log.participants
        // v5 shows the call's date on every participant's row.
        dateText = CallLogsText.date(for: log)
        if isViewLoaded { tableView.reloadData() }
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { participants.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let dequeued = tableView.dequeueReusableCell(withIdentifier: CallLogParticipantCell.reuseIdentifier,
                                                     for: indexPath)
        (dequeued as? CallLogParticipantCell)?.configure(participants[indexPath.row], dateText: dateText, look: look)
        return dequeued
    }
}

/// One participant, one accessibility element.
final class CallLogParticipantCell: UITableViewCell {
    static let reuseIdentifier = "CometChatCallLogParticipant"
    let avatarView = CallAvatarView()
    let nameLabel = UILabel()
    let dateLabel = UILabel()
    let durationLabel = UILabel()
    private var avatarWidth: NSLayoutConstraint!

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        selectionStyle = .none
        backgroundColor = .clear
        for label in [nameLabel, dateLabel, durationLabel] {
            label.adjustsFontForContentSizeCategory = true
            label.numberOfLines = 0
        }
        durationLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        let text = UIStackView(arrangedSubviews: [nameLabel, dateLabel])
        text.axis = .vertical; text.spacing = 5; text.alignment = .leading
        let row = UIStackView(arrangedSubviews: [avatarView, text, UIView(), durationLabel])
        row.axis = .horizontal; row.spacing = 12; row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        avatarView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(row)
        avatarWidth = avatarView.widthAnchor.constraint(equalToConstant: 48)
        let bottom = row.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12)
        bottom.priority = .init(999)
        NSLayoutConstraint.activate([
            avatarWidth,
            avatarView.heightAnchor.constraint(equalTo: avatarView.widthAnchor),
            row.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            bottom,
            row.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            row.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
        ])
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func configure(_ participant: ChatCallParticipant, dateText: String, look: CallLogDetailsLook) {
        let avatar = look.style.rowAvatarStyle
        avatarWidth.constant = avatar.size > 0 ? avatar.size : 48                       // V5D:58-59
        avatarView.configure(name: participant.name, url: participant.avatarURL,
                             background: avatar.backgroundColor ?? look.theme.extendedPrimary500,
                             textColor: avatar.textColor ?? look.theme.white,
                             font: avatar.textFont ?? look.theme.heading2Bold)
        nameLabel.text = participant.name
        nameLabel.font = look.rowTitleFont
        nameLabel.textColor = look.rowTitleColor
        dateLabel.text = dateText
        dateLabel.font = look.rowSubtitleFont
        dateLabel.textColor = look.rowSubtitleColor
        // A participant who never connected: v5's "0s" in `textTertiary` (`CallLogParticipantsVC.swift`:76-81).
        let duration = CallLogsText.detailsDuration(seconds: participant.durationSeconds)
        durationLabel.text = duration
        durationLabel.font = look.rowDurationFont
        durationLabel.textColor = CallLogsText.hasDuration(seconds: participant.durationSeconds)
            ? look.rowDurationColor : look.rowDurationEmptyColor
        accessibilityLabel = [participant.name, dateText, duration].joined(separator: ", ")
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        avatarView.reset()
    }
}
