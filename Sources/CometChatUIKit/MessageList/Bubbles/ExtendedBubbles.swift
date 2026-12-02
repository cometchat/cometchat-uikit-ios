import UIKit
import CometChatSDK
import CometChatCore
import CometChatCardsSwift

// The built-in bubbles beyond the core six (bubbles.md §4.9-§4.13, §4.15). Behaviour is the Kotlin
// toolkit's at ff3d94b42 (`shared/messagebubble/meetcallbubble/`, `stickerbubble/`, `pollbubble/`,
// `collaborativebubble/`, `cardbubble/`, `aiassistantbubble/`); the rules are Core's (`MeetCall`,
// `StickerMessage`, `PollMessage` / `PollVoteState(rule: .kotlin)`, `CollaborativeMessage`, `ChatCard`,
// `AIAssistantReply`); the look is v5's, measured as the SwiftUI toolkit measures it.

// MARK: - Meeting (§4.9)

/// v5's `CometChatCallBubble` (`CometChatCallBubble.swift:106-148`, 240 wide): a 40 pt icon circle and
/// the title over the date, a hairline, Join. The Kotlin bubble draws the pinned / saved glyphs beside
/// the date (`meetcallbubble/CometChatMeetCallBubble.kt:337-360`) — the status line is hidden for a
/// meeting (`MessageStatusLine.isHidden`). Join opens the conference on Android
/// (`InternalContentRenderer.kt:639-645`); here Join raises the list's services hook, which opens
/// `CometChatOngoingCall` (`CometChatMessageList.joinMeeting(_:)`).
@MainActor
final class MeetingBubbleView: UIView, MessageBubbleContent {
    let iconCircle = UIView()
    let glyph = UIImageView()
    let titleLabel = UILabel()
    let dateLabel = UILabel()
    let pinView = UIImageView(image: UIImage(systemName: "pin.fill"))
    let saveView = UIImageView(image: UIImage(systemName: "bookmark.fill"))
    let separator = UIView()
    let joinButton = UIButton(type: .system)
    private var message: ChatMessage?
    private weak var services: MessageBubbleServices?

    override init(frame: CGRect) {
        super.init(frame: frame)
        iconCircle.layer.cornerRadius = 20
        iconCircle.translatesAutoresizingMaskIntoConstraints = false
        glyph.translatesAutoresizingMaskIntoConstraints = false
        glyph.contentMode = .scaleAspectFit
        iconCircle.addSubview(glyph)
        let dateRow = UIStackView(arrangedSubviews: [dateLabel, pinView, saveView])
        dateRow.spacing = 4
        dateRow.alignment = .center
        let texts = UIStackView(arrangedSubviews: [titleLabel, dateRow])
        texts.axis = .vertical
        texts.spacing = 4                                                     // p1
        let row = UIStackView(arrangedSubviews: [iconCircle, texts])
        row.spacing = 8                                                       // p2
        row.alignment = .center
        row.isLayoutMarginsRelativeArrangement = true
        row.layoutMargins = UIEdgeInsets(top: 0, left: 4, bottom: 0, right: 4)
        let stack = UIStackView(arrangedSubviews: [row, separator, joinButton])
        stack.axis = .vertical
        stack.spacing = 8
        cometChatEmbed(stack, insets: UIEdgeInsets(top: 12, left: 4, bottom: 8, right: 4))
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 240),
            iconCircle.widthAnchor.constraint(equalToConstant: 40), iconCircle.heightAnchor.constraint(equalToConstant: 40),
            glyph.centerXAnchor.constraint(equalTo: iconCircle.centerXAnchor),
            glyph.centerYAnchor.constraint(equalTo: iconCircle.centerYAnchor),
            glyph.widthAnchor.constraint(equalToConstant: 20), glyph.heightAnchor.constraint(equalToConstant: 20),
            separator.heightAnchor.constraint(equalToConstant: 1),
            pinView.widthAnchor.constraint(equalToConstant: 12), pinView.heightAnchor.constraint(equalToConstant: 12),
            saveView.widthAnchor.constraint(equalToConstant: 12), saveView.heightAnchor.constraint(equalToConstant: 12),
        ])
        pinView.contentMode = .scaleAspectFit
        saveView.contentMode = .scaleAspectFit
        joinButton.setTitle(CometChatStrings.meetingJoin, for: .normal)
        joinButton.accessibilityIdentifier = "cometchat.message.meeting.join"
        joinButton.addAction(UIAction { [weak self] _ in
            guard let self, let message = self.message else { return }
            self.services?.onMeetingJoin?(message, MeetCall.sessionID(message.custom))
        }, for: .touchUpInside)
        accessibilityIdentifier = "cometchat.message.meeting"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ message: ChatMessage, _ context: MessageBubbleContext) {
        self.message = message
        services = context.services
        let t = context.theme, out = context.alignment == .right
        let type = message.meetCallType ?? .voiceIncoming
        glyph.image = UIImage(systemName: Self.symbol(type))
        glyph.tintColor = t.iconTintHighlight
        iconCircle.backgroundColor = t.white
        titleLabel.text = message.strings.meetingTitle
        titleLabel.font = t.bodyMedium
        titleLabel.textColor = out ? t.white : t.neutral900
        dateLabel.text = message.strings.meetingDate
        dateLabel.font = t.caption1Regular
        dateLabel.textColor = out ? t.white : t.neutral600
        let indicators = MessageStatusLine.indicators(message)
        pinView.isHidden = !indicators.contains(.pinned)
        saveView.isHidden = !indicators.contains(.saved)
        pinView.tintColor = dateLabel.textColor
        saveView.tintColor = dateLabel.textColor
        separator.backgroundColor = out ? t.composerConstant(.bubbleMeetingSeparatorOutgoing) : t.strokeDark
        joinButton.setTitleColor(out ? t.white : t.textHighlight, for: .normal)
        joinButton.titleLabel?.font = t.buttonMedium
    }

    /// v5's filled symbols (`CallBubbleStyle.swift:47-78`).
    static func symbol(_ type: MeetCallType) -> String {
        switch type {
        case .voiceIncoming: "phone.arrow.down.left.fill"
        case .videoIncoming: "arrow.down.left.video.fill"
        case .voiceOutgoing: "phone.arrow.up.right.fill"
        case .videoOutgoing: "arrow.up.right.video.fill"
        }
    }
}

// MARK: - Sticker (§4.10)

/// v5's 160 × 160 sticker (`StickersExtensionDecorator.swift:119-127`), aspect-fit, over no container;
/// the Kotlin bubble loads with Glide, which **animates** a GIF, and shows nothing when the load fails
/// (`stickerbubble/CometChatStickerBubble.kt:177-188`; the Compose failed box, L162, is not the View
/// toolkit's).
@MainActor
final class StickerBubbleView: UIView, MessageBubbleContent {
    let imageView = UIImageView()
    let spinner = UIActivityIndicatorView(style: .medium)
    private var task: Task<Void, Never>?
    private var loaded: String?

    override init(frame: CGRect) {
        super.init(frame: frame)
        imageView.contentMode = .scaleAspectFit
        cometChatEmbed(imageView, insets: UIEdgeInsets(top: 4, left: 4, bottom: 8, right: 4))
        spinner.translatesAutoresizingMaskIntoConstraints = false
        addSubview(spinner)
        NSLayoutConstraint.activate([
            imageView.widthAnchor.constraint(equalToConstant: 160 - 8),
            imageView.heightAnchor.constraint(equalToConstant: 160 - 12),
            spinner.centerXAnchor.constraint(equalTo: centerXAnchor), spinner.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        isAccessibilityElement = true
        accessibilityTraits = .image
        accessibilityIdentifier = "cometchat.message.sticker"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ message: ChatMessage, _ context: MessageBubbleContext) {
        let url = StickerMessage.url(message.custom)
        accessibilityLabel = StickerMessage.accessibilityLabel(message.custom)
        spinner.color = context.theme.iconTintSecondary
        guard url != loaded else { return }
        loaded = url
        task?.cancel()
        imageView.image = nil
        guard let remote = URL(string: url), !url.isEmpty else { spinner.stopAnimating(); return }
        spinner.startAnimating()
        task = Task { [weak self] in
            let image = await Self.animatedImage(remote)
            guard !Task.isCancelled, let self else { return }
            self.spinner.stopAnimating()
            // Under Reduce Motion an animated sticker shows its first frame (ENG-57503).
            self.imageView.image = image?.respectingReduceMotion(UIAccessibility.isReduceMotionEnabled)
        }
    }

    /// Every frame of a GIF, else the still image — Glide's animated drawable — through the Kit's
    /// shared loader and its GIF decoder (`AnimatedImageDecoder`, ENG-57503), cached as the SwiftUI
    /// toolkit's sticker is.
    nonisolated static func animatedImage(_ url: URL) async -> UIImage? {
        await CometChatImageLoader.shared.animatedImage(for: url)
    }
}

// MARK: - Poll (§4.11)

/// v5's poll (`CometChatPollsBubble.swift:143-173`, `PollsOptionView.swift:110-196`), 240 wide: the
/// question, then each option — the indicator, the text, the voters and count, the bar. The Kotlin rule
/// for a tap (`PollAnswerAdapter.kt:218-258`, Core's `PollVoteState(rule: .kotlin)`): the tapped option
/// counts as chosen at once, its spinner stays until the row is bound again, and every other option
/// stays tappable (android-bugs.md L11). "Unable to load poll" when it cannot be read.
@MainActor
final class PollBubbleView: UIView, MessageBubbleContent {
    let questionLabel = UILabel()
    let optionsStack = UIStackView()
    let unavailableLabel = UILabel()
    private(set) var state = PollVoteState(rule: .kotlin)
    private var poll: PollData?
    private var message: ChatMessage?
    private var context: MessageBubbleContext?

    override init(frame: CGRect) {
        super.init(frame: frame)
        questionLabel.numberOfLines = 3
        optionsStack.axis = .vertical
        optionsStack.spacing = 20
        let stack = UIStackView(arrangedSubviews: [questionLabel, optionsStack, unavailableLabel])
        stack.axis = .vertical
        stack.spacing = 16
        cometChatEmbed(stack, insets: UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12))
        widthAnchor.constraint(equalToConstant: 240).isActive = true
        accessibilityIdentifier = "cometchat.message.poll"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ message: ChatMessage, _ context: MessageBubbleContext) {
        self.message = message
        self.context = context
        poll = PollMessage.extract(message, loggedInUserID: context.currentUserID)
        // A bind starts from the poll's own choice — the Kotlin adapter's rebind.
        state = PollVoteState(rule: .kotlin, poll: poll)
        render()
    }

    func render() {
        guard let context else { return }
        let t = context.theme, out = context.alignment == .right
        optionsStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        guard let poll else {
            questionLabel.isHidden = true
            optionsStack.isHidden = true
            unavailableLabel.isHidden = false
            unavailableLabel.text = CometChatStrings.pollUnavailable
            unavailableLabel.font = t.bodyRegular
            unavailableLabel.textColor = out ? t.white : t.neutral900
            return
        }
        unavailableLabel.isHidden = true
        questionLabel.isHidden = false
        optionsStack.isHidden = false
        questionLabel.text = poll.question
        questionLabel.font = t.heading4Bold
        questionLabel.textColor = out ? t.white : t.neutral900
        accessibilityLabel = PollMessage.accessibilityLabel(poll)
        for (index, option) in poll.options.enumerated() {
            let row = PollOptionView()
            row.accessibilityIdentifier = "cometchat.message.poll.option.\(index)"
            row.configure(option, poll: poll, chosen: state.chosenIndex == index, voting: state.isVoting(index),
                          outgoing: out, theme: t)
            row.addAction(UIAction { [weak self] _ in self?.tap(index) }, for: .touchUpInside)
            optionsStack.addArrangedSubview(row)
        }
    }

    /// A tap — the vote goes to the list, which sends it through the polls extension.
    func tap(_ index: Int) {
        guard let poll, let message, let vote = state.tap(index, of: poll, in: message) else { return }
        context?.services.onPollVote?(message, vote)
        render()
    }
}

@MainActor
final class PollOptionView: UIControl {
    let indicator = UIImageView()
    let spinner = UIActivityIndicatorView(style: .medium)
    let textLabel = UILabel()
    let countLabel = UILabel()
    let avatars = UIStackView()
    let track = UIView()
    let fill = UIView()
    private var fillWidth: NSLayoutConstraint?

    func configure(_ option: PollOption, poll: PollData, chosen: Bool, voting: Bool, outgoing: Bool,
                   theme t: CometChatUIKitTheme) {
        subviews.forEach { $0.removeFromSuperview() }
        indicator.image = UIImage(systemName: chosen ? "checkmark.circle.fill" : "circle")
        indicator.tintColor = chosen ? (outgoing ? t.white : t.primary) : (outgoing ? t.white : t.neutral500)
        indicator.isHidden = voting
        spinner.color = outgoing ? t.white : t.primary
        voting ? spinner.startAnimating() : spinner.stopAnimating()
        textLabel.text = option.text
        textLabel.numberOfLines = 2
        textLabel.font = t.bodyRegular
        textLabel.textColor = outgoing ? t.white : t.neutral900
        avatars.arrangedSubviews.forEach { $0.removeFromSuperview() }
        avatars.spacing = -8
        for voter in option.voters.prefix(PollMessage.maxVoters) {
            let avatar = MessageAvatarView()
            avatar.layer.cornerRadius = 10
            avatar.configure(name: voter.name, url: voter.avatarURL.flatMap(URL.init(string:)), theme: t)
            avatar.initialsLabel.font = t.caption2Regular
            avatar.widthAnchor.constraint(equalToConstant: 20).isActive = true
            avatar.heightAnchor.constraint(equalToConstant: 20).isActive = true
            avatars.addArrangedSubview(avatar)
        }
        countLabel.text = option.voteCount > 0 ? "\(option.voteCount)" : nil
        countLabel.font = t.bodyRegular
        countLabel.textColor = outgoing ? t.white : t.neutral900
        avatars.isHidden = option.voteCount == 0
        countLabel.isHidden = option.voteCount == 0
        track.backgroundColor = t.neutral400
        fill.backgroundColor = outgoing ? t.white : t.primary
        track.layer.cornerRadius = 4
        fill.layer.cornerRadius = 4

        let indicatorBox = UIView()
        indicatorBox.translatesAutoresizingMaskIntoConstraints = false
        for v in [indicator, spinner] as [UIView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            indicatorBox.addSubview(v)
            NSLayoutConstraint.activate([v.centerXAnchor.constraint(equalTo: indicatorBox.centerXAnchor),
                                         v.centerYAnchor.constraint(equalTo: indicatorBox.centerYAnchor)])
        }
        let top = UIStackView(arrangedSubviews: [indicatorBox, textLabel, avatars, countLabel])
        top.spacing = 8
        top.setCustomSpacing(4, after: avatars)
        top.alignment = .center
        top.isUserInteractionEnabled = false
        top.translatesAutoresizingMaskIntoConstraints = false
        track.translatesAutoresizingMaskIntoConstraints = false
        fill.translatesAutoresizingMaskIntoConstraints = false
        addSubview(top)
        addSubview(track)
        track.addSubview(fill)
        let share = CGFloat(PollMessage.percentage(option.voteCount, of: poll.totalVotes)) / 100
        fillWidth = fill.widthAnchor.constraint(equalTo: track.widthAnchor, multiplier: max(share, 0.0001))
        NSLayoutConstraint.activate([
            indicatorBox.widthAnchor.constraint(equalToConstant: 20), indicatorBox.heightAnchor.constraint(equalToConstant: 20),
            indicator.widthAnchor.constraint(equalToConstant: 20), indicator.heightAnchor.constraint(equalToConstant: 20),
            top.topAnchor.constraint(equalTo: topAnchor), top.leadingAnchor.constraint(equalTo: leadingAnchor),
            top.trailingAnchor.constraint(equalTo: trailingAnchor),
            track.topAnchor.constraint(equalTo: top.bottomAnchor, constant: 6),
            track.leadingAnchor.constraint(equalTo: textLabel.leadingAnchor),
            track.trailingAnchor.constraint(equalTo: trailingAnchor),
            track.heightAnchor.constraint(equalToConstant: 8),
            track.bottomAnchor.constraint(equalTo: bottomAnchor),
            fill.leadingAnchor.constraint(equalTo: track.leadingAnchor),
            fill.topAnchor.constraint(equalTo: track.topAnchor), fill.bottomAnchor.constraint(equalTo: track.bottomAnchor),
            fillWidth!,
        ])
        fill.isHidden = share == 0
        isAccessibilityElement = true
        accessibilityTraits = chosen ? [.button, .selected] : .button
        accessibilityLabel = PollMessage.optionAccessibilityLabel(option, in: poll)
    }
}

// MARK: - Collaborative (§4.12)

/// v5's `CometChatCollaborativeBubble` (`:13-157`), 228 wide: the type's banner, the glyph with the
/// title and subtitle, a hairline, the button. Open raises the list's hook with the link the bubble
/// read, and the list opens it in the Kit's web view, as v5 does (`CollaborativeDocumentViewModel.swift:110-120`).
/// Kotlin's View list never gives the bubble a click, so its Open does nothing
/// (`InternalContentRenderer.kt:582-595`) — not taken here (android-bugs.md L174, L308).
@MainActor
final class CollaborativeBubbleView: UIView, MessageBubbleContent {
    let banner = UIImageView()
    let glyph = UIImageView(image: CometChatAsset.collaborativeMessageIcon.uiImage.withRenderingMode(.alwaysTemplate))
    let titleLabel = UILabel()
    let subtitleLabel = UILabel()
    let divider = UIView()
    let openButton = UIButton(type: .system)
    private var message: ChatMessage?
    private var url = ""
    private weak var services: MessageBubbleServices?

    override init(frame: CGRect) {
        super.init(frame: frame)
        banner.contentMode = .scaleAspectFill
        banner.clipsToBounds = true
        banner.layer.cornerRadius = 8                                          // r2
        let texts = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        texts.axis = .vertical
        let row = UIStackView(arrangedSubviews: [glyph, texts])
        row.spacing = 4
        row.alignment = .center
        row.isLayoutMarginsRelativeArrangement = true
        row.layoutMargins = UIEdgeInsets(top: 0, left: 4, bottom: 0, right: 4)
        let stack = UIStackView(arrangedSubviews: [banner, row, divider, openButton])
        stack.axis = .vertical
        stack.spacing = 8
        stack.setCustomSpacing(12, after: row)
        stack.setCustomSpacing(4, after: divider)
        cometChatEmbed(stack, insets: UIEdgeInsets(top: 4, left: 4, bottom: 0, right: 4))
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 228),
            banner.heightAnchor.constraint(equalToConstant: 140),
            glyph.widthAnchor.constraint(equalToConstant: 32), glyph.heightAnchor.constraint(equalToConstant: 32),
            divider.heightAnchor.constraint(equalToConstant: 0.3),
            openButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 25),
        ])
        titleLabel.numberOfLines = 1
        subtitleLabel.numberOfLines = 1
        openButton.accessibilityIdentifier = "cometchat.message.collaborative.open"
        openButton.addAction(UIAction { [weak self] _ in
            guard let self, let message = self.message else { return }
            self.services?.onCollaborativeOpen?(message, self.url)
        }, for: .touchUpInside)
        accessibilityIdentifier = "cometchat.message.collaborative"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ message: ChatMessage, _ context: MessageBubbleContext) {
        let t = context.theme, out = context.alignment == .right
        let type = message.collaborative?.type ?? .document
        self.message = message
        services = context.services
        url = message.collaborative?.url ?? ""
        banner.image = (type == .whiteboard ? CometChatAsset.collaborativeWhiteboardBanner
                                            : CometChatAsset.collaborativeDocumentBanner).uiImage
        glyph.tintColor = out ? t.white : t.primary
        titleLabel.text = message.strings.collaborativeTitle
        titleLabel.font = t.bodyMedium
        titleLabel.textColor = out ? t.white : t.neutral900
        let subtitle = message.strings.collaborativeSubtitle ?? ""
        subtitleLabel.text = subtitle
        subtitleLabel.isHidden = subtitle.isEmpty
        subtitleLabel.font = t.caption2Regular
        subtitleLabel.textColor = out ? t.white : t.neutral600
        divider.backgroundColor = t.composerConstant(.bubbleCollaborativeSeparator)
        openButton.setTitle(message.strings.collaborativeButton, for: .normal)
        openButton.setTitleColor(out ? t.white : t.primary, for: .normal)
        openButton.titleLabel?.font = t.bodyMedium
    }
}

// MARK: - Card (§4.13)

/// The Kotlin card bubble (`cardbubble/CometChatCardBubble.kt:63-110`): the schema handed to the
/// cards renderer in `AUTO` theme at **exactly 75 %** of the list's width (Kotlin: the screen's), the
/// action callback before the schema; an action goes out only as the Kit's `CardActionClicked` UI event
/// (android-bugs.md L9). No card: the fallback text (Core's `ChatCard.fallbackText`), `textPrimary` on
/// both sides (L176) in v5's Body regular, p2 in (Kotlin's 14 sp and 12 dp padding give way to v5's look).
@MainActor
final class CardBubbleView: UIView, MessageBubbleContent {
    let fallbackLabel = UILabel()
    private(set) var cardView: CometChatCardView?
    private var cardWidth: NSLayoutConstraint?
    private var sizeObserver: NSObjectProtocol?

    override init(frame: CGRect) {
        super.init(frame: frame)
        fallbackLabel.numberOfLines = 0
        accessibilityIdentifier = "cometchat.message.card"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    isolated deinit {
        if let sizeObserver { NotificationCenter.default.removeObserver(sizeObserver) }
    }

    func configure(_ message: ChatMessage, _ context: MessageBubbleContext) {
        let schema = ChatCard.schemaJSON(message.custom)
        subviews.forEach { $0.removeFromSuperview() }
        guard !schema.isEmpty else {
            fallbackLabel.text = ChatCard.fallbackText(message)
            fallbackLabel.font = context.theme.bodyRegular
            fallbackLabel.textColor = context.theme.textPrimary
            fallbackLabel.preferredMaxLayoutWidth = context.maxBubbleWidth - 16
            cometChatEmbed(fallbackLabel, insets: UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8))
            return
        }
        let view = cardView ?? CometChatCardView()
        cardView = view
        view.themeMode = .auto
        let raw = context.sdkMessage
        view.actionCallback = { event in
            MainActor.assumeIsolated {
                guard let raw else { return }
                CometChatEvents.emitUIEvent(.cardActionClicked(message: raw, actionEvent: event))
            }
        }
        if view.cardJson != schema { view.cardJson = schema }
        cometChatEmbed(view, insets: UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8))
        let listWidth = context.maxBubbleWidth * MessageListMetrics.bubbleWidthDivisor + 2 * MessageListMetrics.p4
        cardWidth = view.widthAnchor.constraint(equalToConstant: (listWidth * 0.75).rounded())
        cardWidth?.isActive = true
        if sizeObserver == nil {
            sizeObserver = NotificationCenter.default.addObserver(
                forName: CometChatCardView.contentSizeDidChangeNotification, object: view, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.invalidateRow() }
            }
        }
    }

    private func invalidateRow() {
        var view: UIView? = superview
        while let v = view, !(v is UITableView) { view = v.superview }
        UIView.performWithoutAnimation {
            (view as? UITableView)?.beginUpdates()
            (view as? UITableView)?.endUpdates()
        }
    }
}

// MARK: - AI assistant (§4.15)

/// The Kotlin `CometChatAIAssistantBubble` over Core's `AIAssistantReply`: a final reply's elements —
/// text as markdown, cards through the renderer — or its text; the streaming placeholder's blocks, the
/// thinking label, the interrupted box. Always the default incoming look — no list style reaches it
/// (android-bugs.md L13). v5's measurements (`CometChatAIAssistantBubble.swift`, `CometChatStreamBubble.swift`).
@MainActor
final class AIAssistantBubbleView: UIView, MessageBubbleContent {
    let stack = UIStackView()
    private var shimmer: UILabel?

    override init(frame: CGRect) {
        super.init(frame: frame)
        stack.axis = .vertical
        stack.alignment = .leading
        cometChatEmbed(stack)
        accessibilityIdentifier = "cometchat.message.ai"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ message: ChatMessage, _ context: MessageBubbleContext) {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let t = context.theme
        var s = ResolvedBubbleStyle(nil, alignment: .left, theme: t)
        s.textColor = t.textPrimary
        s.linkColor = t.primary
        let listWidth = context.maxBubbleWidth * MessageListMetrics.bubbleWidthDivisor
        let width = listWidth * 0.65
        if let stream = message.assistant?.stream {
            stack.spacing = 6
            stack.isLayoutMarginsRelativeArrangement = true
            stack.layoutMargins = UIEdgeInsets(top: 3, left: 8, bottom: 10, right: 8)
            switch stream.display(fallbackText: message.text) {
            case .thinking:
                let label = UILabel()
                label.text = CometChatStrings.aiThinking
                label.font = t.heading4Regular
                label.textColor = t.textTertiary
                label.accessibilityIdentifier = "cometchat.message.ai.thinking"
                stack.addArrangedSubview(label)
                pulse(label)
            case .streaming(let blocks, let fallback):
                add(blocks, fallback: fallback, style: s, theme: t, width: width)
            case .interrupted(let blocks, let fallback):
                add(blocks, fallback: fallback, style: s, theme: t, width: width)
                stack.addArrangedSubview(errorBox(t))
            }
            return
        }
        stack.spacing = 10
        stack.isLayoutMarginsRelativeArrangement = true
        stack.layoutMargins = UIEdgeInsets(top: 0, left: 12, bottom: 0, right: 12)
        let elements = message.assistant?.elements ?? []
        if elements.isEmpty {
            markdown(message.text ?? "", style: s, theme: t, width: width)
        }
        for element in elements {
            switch element {
            case .text(let text) where !text.isEmpty: markdown(text, style: s, theme: t, width: width)
            case .card(let json) where !json.isEmpty: card(json, width: width, raw: context.sdkMessage)
            default: continue
            }
        }
    }

    private func add(_ blocks: [AIAssistantStream.Block], fallback: String, style: ResolvedBubbleStyle,
                     theme t: CometChatUIKitTheme, width: CGFloat) {
        if blocks.isEmpty, !fallback.isEmpty { markdown(fallback, style: style, theme: t, width: width) }
        for block in blocks {
            switch block {
            case .text(_, let text): markdown(text, style: style, theme: t, width: width)
            case .cardLoading(_, let label):
                let spinner = UIActivityIndicatorView(style: .medium)
                spinner.startAnimating()
                let text = UILabel()
                text.text = label
                text.font = t.caption1Regular
                text.textColor = t.textSecondary
                let row = UIStackView(arrangedSubviews: [spinner, text])
                row.spacing = 8
                row.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
                stack.addArrangedSubview(row)
            case .cardRendered(_, let json): card(json, width: width, raw: nil)
            }
        }
    }

    /// Markdown through `AIMarkdown` — the text bubble's blocks plus the headings, tables and copyable
    /// code blocks Markwon gives the Kotlin assistant bubble (`AIMarkdownBlocksRenderer`).
    private func markdown(_ text: String, style: ResolvedBubbleStyle, theme t: CometChatUIKitTheme, width: CGFloat) {
        let blocks = UIStackView()
        AIMarkdownBlocksRenderer.render(AIMarkdown.blocks(text), into: blocks, style: style,
                                       theme: t, maxWidth: width - 24)
        stack.addArrangedSubview(blocks)
    }

    private func card(_ json: String, width: CGFloat, raw: BaseMessage?) {
        let view = CometChatCardView()
        view.themeMode = .auto
        view.actionCallback = { event in
            MainActor.assumeIsolated {
                guard let raw else { return }
                CometChatEvents.emitUIEvent(.cardActionClicked(message: raw, actionEvent: event))
            }
        }
        view.cardJson = json
        view.widthAnchor.constraint(equalToConstant: width).isActive = true
        stack.addArrangedSubview(view)
    }

    /// v5's error box: `errorColor100`, corner 12, 52 tall at least, the alert glyph and the copy in `error`.
    private func errorBox(_ t: CometChatUIKitTheme) -> UIView {
        let box = UIView()
        box.backgroundColor = t.composerConstant(.moderationBackground)
        box.layer.cornerRadius = 12
        let glyph = UIImageView(image: UIImage(systemName: "exclamationmark.circle"))
        glyph.tintColor = t.error
        let label = UILabel()
        label.text = CometChatStrings.aiStreamInterrupted
        label.font = t.caption1Regular
        label.textColor = t.error
        label.numberOfLines = 0
        let row = UIStackView(arrangedSubviews: [glyph, label])
        row.spacing = 8
        row.alignment = .center
        box.cometChatEmbed(row, insets: UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8))
        box.heightAnchor.constraint(greaterThanOrEqualToConstant: 52).isActive = true
        box.accessibilityIdentifier = "cometchat.message.ai.interrupted"
        return box
    }

    private func pulse(_ view: UIView) {
        let a = CABasicAnimation(keyPath: "opacity")
        a.fromValue = 0.9
        a.toValue = 0.25
        a.duration = 1.4 / 2
        a.autoreverses = true
        a.repeatCount = .infinity
        view.layer.add(a, forKey: "shimmer")
    }
}
