import UIKit
import CometChatSDK
import CometChatCore

// The tombstone, the unsupported fallback, and the two centred rows (plan §4 states 15–17, 25;
// bubbles.md §4.6–§4.8). Behaviour is the Kotlin toolkit's (`deletebubble/CometChatDeleteBubble.kt`,
// `actionbubble/CometChatActionBubble.kt`, `callactionbubble/CometChatCallActionBubble.kt` at
// ff3d94b42); the look is v5's (`CometChatDeleteBubble.swift:22-97`,
// `CometChatGroupActionBubble.swift:50-65`, `CallingExtensionDecorator.swift:109-196`).

// MARK: - Deleted and unsupported

/// v5's delete-bubble anatomy — the glyph and one line of copy, s1 apart, p2 in with no bottom inset
/// where a status line follows (`CometChatDeleteBubble.swift:23-29`, `:73-81`). The unsupported
/// fallback is the same view with other copy (`CometChatMessageList.swift:2116-2118`).
@MainActor
class DeleteBubbleView: UIView, MessageBubbleContent {
    let glyph = UIImageView(image: CometChatAsset.messageDeleted.uiImage.withRenderingMode(.alwaysTemplate))
    let label = UILabel()
    private var bottom: NSLayoutConstraint!
    /// Draws the unsupported fallback's copy instead of the tombstone.
    let unsupported: Bool

    init(unsupported: Bool = false) {
        self.unsupported = unsupported
        super.init(frame: .zero)
        let row = UIStackView(arrangedSubviews: [glyph, label])
        row.spacing = MessageListMetrics.p1
        row.alignment = .center
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        bottom = row.bottomAnchor.constraint(equalTo: bottomAnchor)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: MessageListMetrics.p2),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: MessageListMetrics.p2),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -MessageListMetrics.p2),
            bottom,
            glyph.widthAnchor.constraint(equalToConstant: 16),
            glyph.heightAnchor.constraint(equalToConstant: 16),
        ])
        glyph.contentMode = .scaleAspectFit
        label.numberOfLines = 0
        isAccessibilityElement = true
        accessibilityIdentifier = unsupported ? "cometchat.message.unsupported" : "cometchat.message.deleted"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ message: ChatMessage, _ context: MessageBubbleContext) {
        let s = context.style
        label.text = unsupported ? CometChatStrings.unsupportedMessage(message.kind)
                                 : (message.strings.tombstone ?? CometChatStrings.tombstone)
        label.font = s.deleteTextFont
        label.textColor = s.deleteTextColor
        glyph.tintColor = s.deleteIconTint
        label.preferredMaxLayoutWidth = context.maxBubbleWidth - 2 * MessageListMetrics.p2 - 20
        // No status line under a centred, meeting or AI row: the copy closes the bubble itself.
        let closes = context.alignment == .center || MessageStatusLine.isHidden(for: message.kind)
        bottom.constant = closes ? -MessageListMetrics.p2 : 0
        accessibilityLabel = unsupported ? label.text : "\(CometChatStrings.deletedMessage), \(label.text ?? "")"
    }
}

/// The unsupported fallback — the tombstone's anatomy with "Unsupported: category_type" (L76).
@MainActor
final class UnsupportedBubbleView: DeleteBubbleView {
    init() { super.init(unsupported: true) }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}

// MARK: - Group action

/// A group action's sentence — the Kotlin `CometChatActionBubble` (the text, centred), in v5's pill:
/// one line inset p1 / p3, 22 tall at least, Caption1 `textSecondary` (`CometChatGroupActionBubble.swift:50-65`).
/// The pill itself is the row's centred container (`CometChatActionBubbleStyle`).
@MainActor
final class GroupActionBubbleView: UIView, MessageBubbleContent {
    let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        label.numberOfLines = 1
        label.textAlignment = .center
        cometChatEmbed(label, insets: UIEdgeInsets(top: 4, left: 12, bottom: 4, right: 12))    // p1 / p3
        heightAnchor.constraint(greaterThanOrEqualToConstant: 22).isActive = true
        isAccessibilityElement = true
        accessibilityIdentifier = "cometchat.message.action"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(_ message: ChatMessage, _ context: MessageBubbleContext) {
        label.text = message.strings.action ?? message.text ?? ""
        label.font = context.style.textFont
        label.textColor = context.style.textColor
        accessibilityLabel = CometChatStrings.actionMessageAccessibility(label.text ?? "")
    }
}

// MARK: - Call action

/// A call's row — the Kotlin `CometChatCallActionBubble` (`:127-218`): the glyph by status and who
/// placed the call, the mapper's Kotlin label (`MessageText.action`, L150), the missed colours only
/// for an unanswered call someone else placed. v5's look (`CallingExtensionDecorator.swift:165-196`):
/// a 20 pt glyph and one Caption1 line, p1 apart, p2 at the sides, 32 tall, in its own pill.
@MainActor
final class CallActionBubbleView: UIView, MessageBubbleContent {
    let glyph = UIImageView()
    let label = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        let row = UIStackView(arrangedSubviews: [glyph, label])
        row.spacing = MessageListMetrics.p1
        row.alignment = .center
        cometChatEmbed(row, insets: UIEdgeInsets(top: 0, left: 8, bottom: 0, right: 8))       // p2
        NSLayoutConstraint.activate([
            glyph.widthAnchor.constraint(equalToConstant: 20),
            glyph.heightAnchor.constraint(equalToConstant: 20),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 32),
        ])
        glyph.contentMode = .scaleAspectFit
        label.numberOfLines = 1
        isAccessibilityElement = true
        accessibilityIdentifier = "cometchat.message.call"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    var callStyle: CallActionBubbleStyle?

    func configure(_ message: ChatMessage, _ context: MessageBubbleContext) {
        let t = context.theme, s = callStyle
        // v5's glyph and missed colour by status (`ChatCall`, L311), as the label.
        let call = message.call ?? ChatCall(status: nil, initiatedByMe: false)
        let missed = call.isMissed
        glyph.image = UIImage(systemName: call.symbolName(isVideo: message.kind == .videoCall))
        label.text = message.strings.action ?? ""
        label.font = s?.textFont ?? t.caption1Regular
        // v5's call style (`CallActionBubbleStyle.swift`): `textSecondary` / `iconTintSecondary` on
        // `background2`, 1 pt `strokeDefault`, corner 16; missed in the error colour.
        label.textColor = missed ? (s?.missedCallTextColor ?? t.error) : (s?.textColor ?? t.textSecondary)
        glyph.tintColor = missed ? (s?.missedCallIconTint ?? t.error) : (s?.iconTint ?? t.iconTintSecondary)
        let background = s?.backgroundColor ?? t.background2
        backgroundColor = missed ? (s?.missedCallBackgroundColor ?? background) : background
        layer.cornerRadius = (s?.cornerRadius ?? -1) >= 0 ? s!.cornerRadius : 16
        layer.borderWidth = (s?.borderWidth ?? -1) >= 0 ? s!.borderWidth : 1
        layer.borderColor = (s?.borderColor ?? t.strokeDefault).resolvedColor(with: traitCollection).cgColor
        accessibilityLabel = CometChatStrings.callAccessibility(label.text ?? "")
    }
}
