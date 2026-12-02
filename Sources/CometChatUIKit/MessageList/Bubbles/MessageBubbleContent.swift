import UIKit
import CometChatSDK
import CometChatCore

// What every built-in content view is handed, and the protocol they share. The built-in views are
// this toolkit's own — the Kotlin toolkit's `InternalContentRenderer` bubbles
// (`shared/messagebubble/InternalContentRenderer.kt:111-160` at ff3d94b42), drawn in v5's look. A
// row asks the template first and falls back to these (CometChatUIKit.md §4).

/// Everything a built-in content view needs beyond the message.
@MainActor
struct MessageBubbleContext {
    let alignment: MessageBubbleAlignment
    let style: ResolvedBubbleStyle
    let theme: CometChatUIKitTheme
    /// The widest the bubble may be — the list's width ÷ 1.2.
    let maxBubbleWidth: CGFloat
    /// The logged-in user — who "self" is for a mention.
    let currentUserID: String?
    /// Android's `enableMultipleAttachments` (`…kotlin…/CometChatMessageList.kt:3458`; bubbles.md B3).
    let enableMultipleAttachments: Bool
    /// The SDK object behind the row, for the actions that need one.
    let sdkMessage: BaseMessage?
    /// The controller the list sits in, for presentations.
    let presenter: () -> UIViewController?
    /// The list's shared services (media, audio, polls).
    let services: MessageBubbleServices
}

/// Services the list shares with its bubbles — the audio players, the media viewer, the downloader.
@MainActor
final class MessageBubbleServices {
    /// One voice note or audio card plays at a time (Kotlin `CometChatAudioBubble` / `AudiosBubble`).
    let audio = MessageAudioPlayer()
    /// A poll vote — the list sends it through the SDK's polls extension.
    var onPollVote: ((ChatMessage, PollVote) -> Void)?
    /// Join on a meeting, with the session id the bubble read. Android opens the conference screen
    /// (`InternalContentRenderer.kt:639-645`); the list sets it to open `CometChatOngoingCall`
    /// (`CometChatMessageList.joinMeeting(_:)`), which reads the session id the Kit wrote instead.
    var onMeetingJoin: ((ChatMessage, String) -> Void)?
    /// Open on a collaborative document or whiteboard, with the link the bubble read (`""` when the
    /// message carries none). The list sets it to open the link in the Kit's web view, as v5 does
    /// (`CometChatMessageList.openCollaborative(_:link:)`; android-bugs.md L308).
    var onCollaborativeOpen: ((ChatMessage, String) -> Void)?
    /// A tapped mention in a text bubble. The list sets it to run the mentions formatter's
    /// `onMentionClick` / `onMentionAllClick`, then open a mentioned user's chat — `OpenChat` on the
    /// bus (GA plan D5, the React UI Kit's rule; android-bugs.md L313). `nil` leaves mentions inert.
    var onMentionClick: ((ChatMessage, CometChatMention) -> Void)?

    init() {}
}

/// A built-in content view: configured per bind, reused while the row keeps its kind.
@MainActor
protocol MessageBubbleContent: UIView {
    func configure(_ message: ChatMessage, _ context: MessageBubbleContext)
}

// MARK: - Seeking inside a bubble

/// A scrub strip's own gestures — a tap that seeks to a point and a pan that drags the position —
/// set up so the **row's** long press, swipe-to-reply and tap keep working over the strip.
///
/// This is the **L281 deviation** (owner's decision 2026-10-01). The Kotlin toolkit's audio widgets
/// eat every touch instead: `AudioWaveformBarsView.onTouchEvent` returns `true` for **every** event
/// once a seek listener is attached (`audiobubble/AudioWaveformBarsView.kt:116-124`, attached
/// unconditionally at `audiobubble/CometChatAudioBubble.kt:154`), and the audio card's `SeekBar` is
/// never disabled, so `AbsSeekBar.onTouchEvent` consumes there too
/// (`res/layout/cometchat_audios_bubble_item.xml:67-81`), leaving the options menu unreachable from
/// either strip. iOS does not copy that: the options menu and swipe-to-reply work everywhere on the
/// bubble, the waveform and the seek track included, and seeking still works.
///
/// Both are plain gesture recognisers, so the arbitration is UIKit's own rather than a touch veto:
///
/// * the seek **requires the row's long presses and its swipe to fail first**. Each of those fails
///   as soon as the touch moves past its slop, so a hold opens the menu, a right flick replies, and
///   a plain drag — which is neither — scrubs;
/// * the row's **tap** is required to fail by the seek tap, so seeking to a point is not also a
///   message tap;
/// * with nothing to seek (``canSeek`` `false`) both recognisers refuse to begin, which is Kotlin's
///   `onSeekListener == null` fall-through (`AudioWaveformBarsView.kt:117`): the strip then behaves
///   as if it carried no gesture at all.
@MainActor
final class BubbleSeekGestures: NSObject, UIGestureRecognizerDelegate {
    /// Whether the strip can be seeked right now — the bubble's `canSeek` rule.
    var canSeek: () -> Bool = { false }
    /// The fraction of the strip's width the touch sits at, clamped to 0…1.
    var onSeek: ((Double) -> Void)?
    let tap = UITapGestureRecognizer()
    let pan = UIPanGestureRecognizer()
    private weak var strip: UIView?

    init(on view: UIView) {
        super.init()
        strip = view
        for recognizer in [tap, pan] as [UIGestureRecognizer] {
            recognizer.addTarget(self, action: #selector(seeked(_:)))
            recognizer.delegate = self
            view.addGestureRecognizer(recognizer)
        }
    }

    @objc private func seeked(_ recognizer: UIGestureRecognizer) {
        guard let strip else { return }
        // Kotlin seeks on `ACTION_UP` alone (`AudioWaveformBarsView.kt:118-120`); a drag reports as
        // it moves as well, so the position follows the finger.
        if recognizer === pan, recognizer.state != .changed, recognizer.state != .ended { return }
        seek(at: recognizer.location(in: strip))
    }

    /// The seek a touch at `point` in the strip makes — the recognisers' body, and the suite's seam.
    func seek(at point: CGPoint) {
        guard let strip, strip.bounds.width > 0, canSeek() else { return }
        onSeek?(min(max(Double(point.x / strip.bounds.width), 0), 1))
    }

    // MARK: Living beside the row's gestures

    func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool { canSeek() }

    func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                           shouldRequireFailureOf other: UIGestureRecognizer) -> Bool {
        other is UILongPressGestureRecognizer || other is UISwipeGestureRecognizer
    }

    func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                           shouldBeRequiredToFailBy other: UIGestureRecognizer) -> Bool {
        recognizer === tap && other is UITapGestureRecognizer
    }
}

// MARK: - Link label

extension NSAttributedString.Key {
    /// Where a bubble's markdown link keeps its URL. `UILabel` draws a standard `.link` run in the
    /// system link colour whatever its `.foregroundColor` says (ENG-40694: system blue on the
    /// outgoing purple bubble), so the bubble's link colour only shows on a run that does not carry
    /// `.link`. v5 stores a parsed link under this same key for the same reason
    /// (`RichTextFormatterManager.linkURLKey`, "CometChatLinkURL").
    static let cometChatLinkURL = NSAttributedString.Key("CometChatLinkURL")
    /// Where a bubble's mention run keeps its `CometChatMention`, for `MessageLinkLabel`'s tap.
    static let cometChatMention = NSAttributedString.Key("CometChatMention")
}

/// A multi-line label whose link runs answer taps — a markdown link opens, a mention calls back.
/// A `UILabel`, not a selectable `UITextView`, so the bubble's long press stays the list's. A link
/// run carries its URL under `.cometChatLinkURL` (a standard `.link` is read too), so it draws in
/// the colour its run was given.
///
/// **Interactive only when there is something to tap.** The Kotlin bubble gives its `TextView` a
/// `MentionMovementMethod` and nothing else — no `isClickable`, no click listener
/// (`CometChatTextBubble.kt:367` at ff3d94b42) — so a paragraph is not itself an interactive node
/// there. Left always interactive, this label is exposed to UIKit as a **button the height of its
/// text**: 17 pt for a one-line message, well under the 44 pt hit area, on every kind that draws
/// text or a caption (appearance spec §6.3, found by `MessageListUIKitAccessibilityTests`). So
/// `isUserInteractionEnabled` follows the text: on where a tappable run exists, off otherwise,
/// leaving a plain paragraph the static text Kotlin draws — and leaving its taps to the cell, which
/// is where `onItemClick` and the long-press menu live.
///
/// It is set from the `attributedText` setter, not from `init`, because a label's text is assigned
/// after it is made and may be assigned again when a cell is reconfigured; there is no path that
/// changes the text without going through one of these two setters.
@MainActor
final class MessageLinkLabel: UILabel {
    /// A tapped `.link` value; `nil` opens it with `UIApplication.open`.
    var onLink: ((URL) -> Void)?
    /// A tapped mention run (`.cometChatMention`); `nil` leaves mentions inert, and then a mention
    /// alone does not make the label interactive.
    var onMention: ((CometChatMention) -> Void)? {
        didSet { isUserInteractionEnabled = Self.hasTappableRun(attributedText, mentions: onMention != nil) }
    }
    private lazy var tap = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))

    override init(frame: CGRect) {
        super.init(frame: frame)
        numberOfLines = 0
        // No text yet, so nothing to tap; `attributedText` turns it on when a run arrives.
        isUserInteractionEnabled = false
        addGestureRecognizer(tap)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var attributedText: NSAttributedString? {
        didSet { isUserInteractionEnabled = Self.hasTappableRun(attributedText, mentions: onMention != nil) }
    }

    /// Plain text carries no runs, so it is never tappable. Set outright rather than re-read from
    /// `attributedText`: `UILabel` does not derive it through this subclass's setter, and still
    /// answers with the attributed string it was last given.
    override var text: String? {
        didSet { isUserInteractionEnabled = false }
    }

    /// Whether `text` holds a run this label answers a tap on: a `.link`, or — when something
    /// answers mentions (`mentions`) — a `.cometChatMention`. The same two runs `tapped(_:)` acts on.
    static func hasTappableRun(_ text: NSAttributedString?, mentions: Bool = false) -> Bool {
        guard let text, text.length > 0 else { return false }
        var found = false
        text.enumerateAttributes(in: NSRange(location: 0, length: text.length)) { attrs, _, stop in
            if linkValue(in: attrs) != nil || (mentions && attrs[.cometChatMention] is CometChatMention) {
                found = true
                stop.pointee = true
            }
        }
        return found
    }

    /// A run's link: the Kit's `.cometChatLinkURL` first, then a standard `.link` — v5 reads the same
    /// two (`CometChatTextBubble.swift`, `attrs[customLinkKey] ?? attrs[.link]`).
    private static func linkValue(in attrs: [NSAttributedString.Key: Any]) -> Any? {
        attrs[.cometChatLinkURL] ?? attrs[.link]
    }

    /// The attributes of the character under `point`, if a glyph is under it.
    private func attributes(at point: CGPoint) -> [NSAttributedString.Key: Any]? {
        guard let text = attributedText, text.length > 0 else { return nil }
        let storage = NSTextStorage(attributedString: text)
        let manager = NSLayoutManager()
        let container = NSTextContainer(size: bounds.size)
        container.lineFragmentPadding = 0
        container.maximumNumberOfLines = numberOfLines
        container.lineBreakMode = lineBreakMode
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        let used = manager.usedRect(for: container)
        let origin = CGPoint(x: 0, y: (bounds.height - used.height) / 2)
        let location = CGPoint(x: point.x - origin.x, y: point.y - origin.y)
        let index = manager.characterIndex(for: location, in: container, fractionOfDistanceBetweenInsertionPoints: nil)
        guard index < text.length else { return nil }
        let glyphRect = manager.boundingRect(forGlyphRange: NSRange(location: manager.glyphIndexForCharacter(at: index),
                                                                    length: 1), in: container)
        guard glyphRect.insetBy(dx: -4, dy: -4).contains(location) else { return nil }
        return text.attributes(at: index, effectiveRange: nil)
    }

    /// The link at `point`, if a link run is under it.
    func link(at point: CGPoint) -> URL? {
        guard let attrs = attributes(at: point) else { return nil }
        let value = Self.linkValue(in: attrs)
        if let url = value as? URL { return url }
        if let raw = value as? String { return URL(string: raw) }
        return nil
    }

    /// The mention at `point`, if a mention run is under it and something answers mentions.
    func mention(at point: CGPoint) -> CometChatMention? {
        guard onMention != nil else { return nil }
        return attributes(at: point)?[.cometChatMention] as? CometChatMention
    }

    @objc private func tapped(_ g: UITapGestureRecognizer) { handleTap(at: g.location(in: self)) }

    /// What a tap at `point` does: a link opens, else a mention calls back. Tests call it directly.
    func handleTap(at point: CGPoint) {
        if let url = link(at: point) {
            if let onLink { onLink(url) } else { UIApplication.shared.open(url) }
        } else if let mention = mention(at: point) {
            onMention?(mention)
        }
    }

    override func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        guard g === tap else { return super.gestureRecognizerShouldBegin(g) }
        let point = g.location(in: self)
        return link(at: point) != nil || mention(at: point) != nil
    }
}

// MARK: - Helpers

extension UIView {
    /// Pins `view` to every edge of `self` with `insets`.
    func cometChatEmbed(_ view: UIView, insets: UIEdgeInsets = .zero) {
        view.translatesAutoresizingMaskIntoConstraints = false
        addSubview(view)
        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: topAnchor, constant: insets.top),
            view.leadingAnchor.constraint(equalTo: leadingAnchor, constant: insets.left),
            view.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -insets.right),
            view.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -insets.bottom),
        ])
    }
}

extension UIFont {
    /// `self` with `traits` added, keeping the size.
    func cometChatAdding(_ traits: UIFontDescriptor.SymbolicTraits) -> UIFont {
        guard let d = fontDescriptor.withSymbolicTraits(fontDescriptor.symbolicTraits.union(traits)) else { return self }
        return UIFont(descriptor: d, size: pointSize)
    }

    /// The monospaced system font at `size`, scaled as the type scale is — `UIFontMetrics.default`,
    /// uncapped (appearance spec §2).
    static func cometChatMonospaced(_ size: CGFloat) -> UIFont {
        UIFontMetrics.default.scaledFont(for: .monospacedSystemFont(ofSize: size, weight: .regular))
    }
}
