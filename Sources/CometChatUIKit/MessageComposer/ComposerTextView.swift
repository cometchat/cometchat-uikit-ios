import UIKit
import CometChatCore
import UniformTypeIdentifiers

/// **The UIKit composer's text input** — this toolkit's own `UITextView` subclass (plan D6;
/// the two toolkits share Core's editing model, not a view).
///
/// It shows a ``ComposerEditable`` — the port of the View toolkit's `Editable` the whole
/// rich-text engine runs on — and reports every edit back to it:
///
/// - a user edit is applied to the text view first (so the keyboard, autocorrect and
///   dictation work as usual), then diffed against the model and replayed on it as one
///   `replace`, whose text watchers run the composer's logic;
/// - whatever the model then holds is drawn: a change that left the text alone restyles
///   the storage **in place** (assigning `attributedText` moves the caret), a change of the
///   text reassigns and restores the model's selection;
/// - nothing touches the storage while an IME composition is open — the model catches up
///   when it commits (the spike's rules, spike-report.md).
final class ComposerTextView: UITextView {

    // MARK: - Model

    /// The text and its spans. The composer's text watchers live on it.
    let model = ComposerEditable()

    /// How spans are drawn — set by the composer from its style.
    var appearance = ComposerTextAppearance() {
        didSet { render() }
    }

    /// The placeholder, drawn while the text is empty.
    let placeholderLabel = UILabel()

    /// UIKit's default line fragment padding, which v5 keeps (CCMC:4379; spec 2.5).
    static let lineFragmentPadding: CGFloat = 5

    /// At most this many lines before the view scrolls — the layout's `maxLines="5"`
    /// (`cometchat_message_composer.xml:252`).
    var maxLines: CGFloat = 5

    // MARK: - Hooks (the composer's)

    /// Where a `Bold / Italic / Strikethrough / Inline Code` selection-menu item goes, or
    /// `nil` for the system menu alone — KT's `customSelectionActionModeCallback` (KT:1334-1368).
    var selectionMenuHandler: ((RichTextFormat) -> Void)?
    /// A tap on the input — KT's touch listener (KT:2539-2569). Given the character offset
    /// under the tap; `true` consumes it.
    var onTap: ((_ offset: Int?) -> Bool)?
    /// A pasted or dropped item that is media: `true` means it was taken (staged or
    /// ignored), so nothing is inserted — KT's receive-content listener (KT:3563-3577).
    var onReceiveMedia: ((_ providers: [NSItemProvider]) -> Bool)?
    /// The text view became or stopped being first responder.
    var onFocusChange: ((Bool) -> Void)?
    /// The model's selection moved — `EditText.onSelectionChanged`.
    var onModelSelectionChanged: ((_ start: Int, _ end: Int) -> Void)?
    /// The formatters whose composer styling is drawn over the text — KT's
    /// `applyCustomComposerSpans` (KT:3731-3745), at render time.
    var composerSpanFormatters: () -> [any CometChatTextFormatter] = { [] }

    // MARK: - State

    private let decorationView = ComposerTextDecorationView()
    private let coordinator = Coordinator()
    /// The model is being pushed into the view — ignore the delegate's echoes.
    private var isPushing = false
    /// A model change is being replayed from the view.
    private(set) var isSyncing = false
    /// The model's selection was set by the composer during a replay.
    private var selectionSetDuringSync = false
    /// The instance count — the D2 guard: the text view is created once.
    static private(set) var instancesCreated = 0

    // MARK: - Init

    override init(frame: CGRect, textContainer: NSTextContainer?) {
        super.init(frame: frame, textContainer: textContainer)
        Self.instancesCreated += 1
        coordinator.owner = self
        delegate = coordinator
        pasteDelegate = coordinator
        backgroundColor = .clear
        // v5: 8 pt above and below, none at the sides (CMC:4379), and UIKit's own 5-pt line
        // fragment padding (spec 2.5).
        textContainerInset = UIEdgeInsets(top: 8, left: 0, bottom: 8, right: 0)
        self.textContainer.lineFragmentPadding = Self.lineFragmentPadding
        isScrollEnabled = false
        adjustsFontForContentSizeCategory = false
        setContentHuggingPriority(.defaultLow, for: .horizontal)
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        setContentHuggingPriority(.required, for: .vertical)
        accessibilityIdentifier = "cometchat.composer.input"
        // KT's input type: TEXT | MULTI_LINE | CAP_SENTENCES (MessageInput:57-59).
        autocapitalizationType = .sentences
        // Android's receive-content types (KT:163) besides text.
        pasteConfiguration = UIPasteConfiguration(acceptableTypeIdentifiers:
            [UTType.text, .plainText, .utf8PlainText, .rtf, .url, .image, .movie, .audio, .data].map(\.identifier))

        placeholderLabel.numberOfLines = 1
        // The placeholder truncates rather than widening the input: at its full width it held the
        // input open and squeezed a custom send view in the `.singleLine` row (ENG-57383).
        placeholderLabel.lineBreakMode = .byTruncatingTail
        placeholderLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        placeholderLabel.isAccessibilityElement = false
        placeholderLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(placeholderLabel)
        // Pinned to the visible frame, where typed text starts: a scroll view's own edge anchors
        // are its content area's, whose leading edge in right to left is not the frame's right
        // edge, so the placeholder drew left of the input (ENG-57915).
        NSLayoutConstraint.activate([
            placeholderLabel.leadingAnchor.constraint(equalTo: frameLayoutGuide.leadingAnchor,
                                                      constant: textContainerInset.left + Self.lineFragmentPadding),
            placeholderLabel.topAnchor.constraint(equalTo: frameLayoutGuide.topAnchor,
                                                  constant: textContainerInset.top),
            placeholderLabel.trailingAnchor.constraint(lessThanOrEqualTo: frameLayoutGuide.trailingAnchor,
                                                       constant: -(textContainerInset.right + Self.lineFragmentPadding)),
        ])

        decorationView.textView = self
        insertSubview(decorationView, at: 0)

        model.onSelectionChanged = { [weak self] start, end in
            guard let self else { return }
            if self.isSyncing { self.selectionSetDuringSync = true } else { self.pushSelection() }
            self.onModelSelectionChanged?(start, end)
        }
        model.onChangeCompleted = { [weak self] in
            guard let self, !self.isSyncing else { return }
            self.push()
        }

        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
        tap.cancelsTouchesInView = false
        tap.delegate = coordinator
        addGestureRecognizer(tap)
        render()
    }

    convenience init() { self.init(frame: .zero, textContainer: nil) }

    required init?(coder: NSCoder) { fatalError("ComposerTextView is built in code") }

    // MARK: - Layout

    /// Sizes the decoration layer to the content, and scrolls only past ``maxHeight``.
    public override func layoutSubviews() {
        super.layoutSubviews()
        decorationView.frame = CGRect(origin: .zero, size: CGSize(width: bounds.width,
                                                                   height: max(contentSize.height, bounds.height)))
        decorationView.setNeedsDisplay()
        let fits = super.sizeThatFits(CGSize(width: bounds.width, height: .greatestFiniteMagnitude)).height
        let shouldScroll = fits > maxHeight + 0.5
        if isScrollEnabled != shouldScroll {
            isScrollEnabled = shouldScroll
            invalidateIntrinsicContentSize()
        }
    }

    /// The view's height cap — five lines of the input font, plus the insets.
    var maxHeight: CGFloat {
        (appearance.font.lineHeight * maxLines).rounded(.up) + textContainerInset.top + textContainerInset.bottom
    }

    /// The fitted text height, between one line and ``maxHeight``; no intrinsic width.
    public override var intrinsicContentSize: CGSize {
        let width = bounds.width > 0 ? bounds.width : 200
        let fits = super.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
        let minimum = appearance.font.lineHeight.rounded(.up) + textContainerInset.top + textContainerInset.bottom
        return CGSize(width: UIView.noIntrinsicMetric, height: min(max(fits, minimum), maxHeight))
    }

    /// A width change re-measures the height.
    public override var bounds: CGRect {
        didSet { if oldValue.width != bounds.width { invalidateIntrinsicContentSize() } }
    }

    // MARK: - Focus

    /// Reports focus to ``onFocusChange`` when it takes.
    public override func becomeFirstResponder() -> Bool {
        let became = super.becomeFirstResponder()
        if became { onFocusChange?(true) }
        return became
    }

    /// Reports the loss of focus to ``onFocusChange`` when it takes.
    public override func resignFirstResponder() -> Bool {
        let resigned = super.resignFirstResponder()
        if resigned { onFocusChange?(false) }
        return resigned
    }

    // MARK: - Edits from the view

    /// A user edit landed in the view: replay it on the model.
    fileprivate func viewTextDidChange() {
        guard !isPushing, markedTextRange == nil else { return }
        let old = Array(model.string.utf16)
        let new = Array((text ?? "").utf16)
        guard old != new else {
            adoptViewSelection()
            render()
            return
        }
        var prefix = 0
        while prefix < old.count && prefix < new.count && old[prefix] == new[prefix] { prefix += 1 }
        var suffix = 0
        while suffix < old.count - prefix && suffix < new.count - prefix
            && old[old.count - 1 - suffix] == new[new.count - 1 - suffix] { suffix += 1 }
        let before = old.count - prefix - suffix
        let inserted = String(utf16CodeUnits: Array(new[prefix..<(new.count - suffix)]), count: new.count - prefix - suffix)

        isSyncing = true
        selectionSetDuringSync = false
        model.replace(prefix, prefix + before, inserted)
        isSyncing = false

        if model.string != text || selectionSetDuringSync {
            push()
        } else {
            adoptViewSelection()
            render()
        }
    }

    /// A paste: its text goes in at `range` the way typing does, so the composer's watchers see it
    /// (and turn its markdown into formatting — ENG-40695), and the range handed back — where UIKit
    /// puts the caret — is the model's caret afterwards. UIKit's default answer is the pasted
    /// string's own range, which no longer exists once the watchers have shortened the text, and the
    /// caret then lands at the start.
    fileprivate func performPaste(_ text: String, in range: UITextRange) -> UITextRange {
        selectedTextRange = range
        insertText(text)
        guard let caret = position(from: beginningOfDocument, offset: model.selectionEnd),
              let landed = textRange(from: caret, to: caret) else { return range }
        return landed
    }

    /// The view's caret or selection moved.
    fileprivate func viewSelectionDidChange() {
        guard !isPushing, !isSyncing, markedTextRange == nil else { return }
        // A text change is on its way — `textViewDidChange` will sync first.
        guard model.string == text else { return }
        let r = selectedRange
        model.setSelection(r.location, r.location + r.length)
    }

    private func adoptViewSelection() {
        let r = selectedRange
        let start = r.location, end = r.location + r.length
        if (start, end) != (model.selectionStart, model.selectionEnd) {
            model.setSelection(start, end)
        }
    }

    // MARK: - Drawing the model

    /// Pushes the model's text, spans and selection into the view.
    func push() {
        guard markedTextRange == nil else { return }
        isPushing = true
        defer { isPushing = false }
        let rendered = ComposerTextRenderer.render(model, appearance, formatters: composerSpanFormatters())
        if textStorage.string != model.string {
            attributedText = rendered.text
        } else {
            restyle(rendered.text)
        }
        typingAttributes = rendered.typingAttributes
        pushSelectionUnguarded()
        finishRender(rendered)
    }

    /// Redraws the model's spans without moving the caret.
    func render() {
        guard markedTextRange == nil else { return }
        guard textStorage.string == model.string else { push(); return }
        isPushing = true
        defer { isPushing = false }
        let rendered = ComposerTextRenderer.render(model, appearance, formatters: composerSpanFormatters())
        restyle(rendered.text)
        typingAttributes = rendered.typingAttributes
        finishRender(rendered)
    }

    private func restyle(_ source: NSAttributedString) {
        textStorage.beginEditing()
        let full = NSRange(location: 0, length: textStorage.length)
        textStorage.setAttributes([:], range: full)
        source.enumerateAttributes(in: full) { attributes, range, _ in
            textStorage.setAttributes(attributes, range: range)
        }
        textStorage.endEditing()
    }

    private func finishRender(_ rendered: ComposerTextRenderer.Rendered) {
        decorationView.decorations = rendered.decorations
        decorationView.setNeedsDisplay()
        placeholderLabel.font = appearance.placeholderFont ?? appearance.font
        placeholderLabel.textColor = appearance.placeholderColor
        placeholderLabel.isHidden = !model.isEmpty
        invalidateIntrinsicContentSize()
    }

    private func pushSelection() {
        guard markedTextRange == nil, textStorage.string == model.string else { return }
        isPushing = true
        defer { isPushing = false }
        pushSelectionUnguarded()
    }

    private func pushSelectionUnguarded() {
        let s = min(model.selectionStart, model.selectionEnd)
        let e = max(model.selectionStart, model.selectionEnd)
        let range = NSRange(location: s, length: e - s)
        if selectedRange != range { selectedRange = range }
    }

    // MARK: - Tap

    @objc private func tapped(_ gesture: UITapGestureRecognizer) {
        let point = gesture.location(in: self)
        _ = onTap?(characterOffset(at: point))
    }

    /// The UTF-16 offset of the character drawn under `point`, or `nil` past the text.
    func characterOffset(at point: CGPoint) -> Int? {
        let p = CGPoint(x: point.x - textContainerInset.left, y: point.y - textContainerInset.top)
        guard textStorage.length > 0 else { return nil }
        var fraction: CGFloat = 0
        let glyph = layoutManager.glyphIndex(for: p, in: textContainer, fractionOfDistanceThroughGlyph: &fraction)
        let rect = layoutManager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: textContainer)
        guard rect.insetBy(dx: -2, dy: -2).contains(p) else { return nil }
        return layoutManager.characterIndexForGlyph(at: glyph)
    }

    // MARK: - Selection menu (iOS 16+)

    fileprivate func editMenu(for range: NSRange, suggested: [UIMenuElement]) -> UIMenu? {
        guard let handler = selectionMenuHandler, range.length > 0 else { return nil }
        let items: [(String, RichTextFormat)] = [
            (CometChatStrings.composerBold, .bold),
            (CometChatStrings.composerItalic, .italic),
            (CometChatStrings.composerStrikethrough, .strikethrough),
            (CometChatStrings.composerInlineCode, .inlineCode),
        ]
        let actions = items.map { title, format in
            UIAction(title: title) { _ in handler(format) }
        }
        return UIMenu(children: suggested + actions)
    }

    // MARK: - Delegate

    fileprivate final class Coordinator: NSObject, UITextViewDelegate, UITextPasteDelegate,
                                         UIGestureRecognizerDelegate {
        weak var owner: ComposerTextView?

        func textViewDidChange(_ textView: UITextView) { owner?.viewTextDidChange() }

        func textViewDidChangeSelection(_ textView: UITextView) { owner?.viewSelectionDidChange() }

        func textView(_ textView: UITextView, editMenuForTextIn range: NSRange,
                      suggestedActions: [UIMenuElement]) -> UIMenu? {
            owner?.editMenu(for: range, suggested: suggestedActions)
        }

        func textPasteConfigurationSupporting(_ supporting: any UITextPasteConfigurationSupporting,
                                              transform item: UITextPasteItem) {
            let provider = item.itemProvider
            if ComposerMediaFiles.stageableType(of: provider) != nil,
               let owner, let take = owner.onReceiveMedia, take([provider]) {
                item.setNoResult()
            } else {
                item.setDefaultResult()
            }
        }

        func textPasteConfigurationSupporting(_ supporting: any UITextPasteConfigurationSupporting,
                                              performPasteOf attributedString: NSAttributedString,
                                              to textRange: UITextRange) -> UITextRange {
            owner?.performPaste(attributedString.string, in: textRange) ?? textRange
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}

// MARK: - Appearance

/// What the text view draws with — resolved from the composer's style and theme.
/// Its defaults are the theme's tokens, so nothing draws in an iOS system colour before
/// `applyStyle` runs.
@MainActor
struct ComposerTextAppearance {
    var font: UIFont = CometChatUIKitTheme.shared.bodyRegular
    /// The placeholder's font; `nil` is the input's (v5 CMCS:32).
    var placeholderFont: UIFont?
    var textColor: UIColor = CometChatUIKitTheme.shared.textPrimary
    var placeholderColor: UIColor = CometChatUIKitTheme.shared.textTertiary
    /// `InlineCodeFormatSpan`, v5's (RTFM:176-181; spec 3.6): `extendedPrimary700` on a
    /// `neutral300` character background, no border, no radius.
    var inlineCodeTextColor: UIColor = CometChatUIKitTheme.shared.extendedPrimary700
    var inlineCodeBackgroundColor: UIColor = CometChatUIKitTheme.shared.neutral300
    var inlineCodeBorderColor: UIColor = .clear
    /// `CodeBlockFormatSpan`, v5's (CMCS:36-66; RTFM:186-188; spec 3.7): `neutral900` text in a
    /// box of the §1.3 code-block colours, 1-pt border, radius 8.
    var codeBlockTextColor: UIColor = CometChatUIKitTheme.shared.neutral900
    var codeBlockBackgroundColor: UIColor = CometChatUIKitTheme.shared.composerConstant(.composerCodeBlockBackground)
    var codeBlockBorderColor: UIColor = CometChatUIKitTheme.shared.composerConstant(.composerCodeBlockBorder)
    /// `LinkFormatSpan`: v5's link blue (`composerDraftLink`, CCMC:2868-2869), underlined.
    var linkColor: UIColor = CometChatUIKitTheme.shared.composerConstant(.composerDraftLink)
    /// The list markers: `textPrimary`.
    var markerColor: UIColor = CometChatUIKitTheme.shared.textPrimary
    /// `BlockquoteFormatSpan`'s bar: `primary`, 4 wide, radius 2 (CCMC:68-74, 597-602; spec 3.9).
    var blockquoteBarColor: UIColor = CometChatUIKitTheme.shared.primary
    var isRightToLeft = false
}

// MARK: - Rendering

/// Turns the model's spans into text attributes and decorations.
@MainActor
enum ComposerTextRenderer {

    struct Rendered {
        let text: NSAttributedString
        let typingAttributes: [NSAttributedString.Key: Any]
        let decorations: [ComposerTextDecoration]
    }

    /// The leading margin of a list or quote line (`LeadingMarginSpan.Standard(48)` at the
    /// View toolkit's density — 24 pt).
    static let listIndent: CGFloat = 24
    static let quoteIndent: CGFloat = 16
    static let codeIndent: CGFloat = 8

    static func render(_ e: ComposerEditable, _ a: ComposerTextAppearance,
                       formatters: [any CometChatTextFormatter] = []) -> Rendered {
        let base: [NSAttributedString.Key: Any] = [.font: a.font, .foregroundColor: a.textColor,
                                                   .paragraphStyle: paragraph(indent: 0, a)]
        let s = NSMutableAttributedString(string: e.string, attributes: base)
        let length = s.length
        var decorations: [ComposerTextDecoration] = []

        func clamp(_ span: AnyObject) -> NSRange? {
            let st = e.spanStart(span), en = e.spanEnd(span)
            guard st >= 0, en <= length, en > st else { return nil }
            return NSRange(location: st, length: en - st)
        }

        // Fonts: bold / italic / monospace per character.
        var traits = [UIFontDescriptor.SymbolicTraits](repeating: [], count: length)
        var mono = [Bool](repeating: false, count: length)
        for span in e.allSpans(RichTextFormatSpan.self) {
            guard let r = clamp(span) else { continue }
            for i in r.location..<NSMaxRange(r) {
                switch span.formatType {
                case .bold: traits[i].insert(.traitBold)
                case .italic: traits[i].insert(.traitItalic)
                case .inlineCode, .codeBlock: mono[i] = true
                default: break
                }
            }
        }
        for span in e.allSpans(MonospaceSpan.self) {
            guard let r = clamp(span) else { continue }
            for i in r.location..<NSMaxRange(r) { mono[i] = true }
        }
        var i = 0
        while i < length {
            var j = i + 1
            while j < length && traits[j] == traits[i] && mono[j] == mono[i] { j += 1 }
            if !traits[i].isEmpty || mono[i] {
                s.addAttribute(.font, value: font(a.font, traits[i], mono: mono[i]), range: NSRange(location: i, length: j - i))
            }
            i = j
        }

        for span in e.allSpans(RichTextFormatSpan.self) {
            guard let r = clamp(span) else { continue }
            switch span.formatType {
            case .underline:
                s.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: r)
            case .strikethrough:
                s.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: r)
            case .inlineCode:
                // v5 colours the characters' own background (RTFM:176-181).
                s.addAttribute(.foregroundColor, value: a.inlineCodeTextColor, range: r)
                s.addAttribute(.backgroundColor, value: a.inlineCodeBackgroundColor, range: r)
                decorations.append(.codeBox(r, fill: .clear, stroke: a.inlineCodeBorderColor))
            case .codeBlock:
                s.addAttribute(.foregroundColor, value: a.codeBlockTextColor, range: r)
                s.addAttribute(.paragraphStyle, value: paragraph(indent: codeIndent, a), range: lineRange(e, r))
                decorations.append(.codeBlock(r, fill: a.codeBlockBackgroundColor, stroke: a.codeBlockBorderColor))
            case .link:
                s.addAttribute(.foregroundColor, value: a.linkColor, range: r)
                s.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: r)
            case .bulletList:
                s.addAttribute(.paragraphStyle, value: paragraph(indent: listIndent, a), range: lineRange(e, r))
                decorations.append(.marker("•", location: r.location, font: a.font, color: a.markerColor))
            case .orderedList:
                s.addAttribute(.paragraphStyle, value: paragraph(indent: listIndent, a), range: lineRange(e, r))
                let number = (span as? NumberedListFormatSpan)?.number ?? 1
                decorations.append(.marker("\(number).", location: r.location, font: a.font, color: a.markerColor))
            case .blockquote:
                s.addAttribute(.paragraphStyle, value: paragraph(indent: quoteIndent, a), range: lineRange(e, r))
                decorations.append(.quoteBar(r, color: a.blockquoteBarColor))
            case .bold, .italic:
                break
            }
        }

        // Mentions: the span's own style (NonEditableSpan.updateDrawState), then the colour
        // spans the insertion added.
        for span in e.allSpans(NonEditableSpan.self) {
            guard let r = clamp(span), let style = span.textAppearance else { continue }
            if let f = style.font { s.addAttribute(.font, value: f, range: r) }
            if let c = style.color { s.addAttribute(.foregroundColor, value: c, range: r) }
            if let b = style.backgroundColor {
                s.addAttribute(.backgroundColor, value: b.withAlphaComponent(NonEditableSpan.backgroundAlpha), range: r)
            }
        }
        for span in e.allSpans(ForegroundColorSpan.self) {
            if let r = clamp(span) { s.addAttribute(.foregroundColor, value: span.color, range: r) }
        }
        for span in e.allSpans(BackgroundColorSpan.self) {
            if let r = clamp(span) { s.addAttribute(.backgroundColor, value: span.color, range: r) }
        }
        applyComposerSpans(s, formatters)
        return Rendered(text: s, typingAttributes: base, decorations: decorations)
    }

    /// Each formatter styles its tokens over the plain text — attributes only, never the
    /// characters — and what it set is drawn on top (`applyComposerSpans`, KT:3731-3745).
    static func applyComposerSpans(_ s: NSMutableAttributedString, _ formatters: [any CometChatTextFormatter]) {
        guard !formatters.isEmpty, s.length > 0 else { return }
        var styled = AttributedString(s.string)
        for formatter in formatters { formatter.applyComposerSpans(&styled) }
        guard let overlay = try? NSAttributedString(styled, including: \.uiKit) else { return }
        overlay.enumerateAttributes(in: NSRange(location: 0, length: min(overlay.length, s.length))) { attrs, range, _ in
            if !attrs.isEmpty { s.addAttributes(attrs, range: range) }
        }
    }

    /// The whole lines `r` touches — a paragraph style must cover its paragraph.
    static func lineRange(_ e: ComposerEditable, _ r: NSRange) -> NSRange {
        (e.string as NSString).paragraphRange(for: r)
    }

    static func paragraph(indent: CGFloat, _ a: ComposerTextAppearance) -> NSParagraphStyle {
        let p = NSMutableParagraphStyle()
        p.firstLineHeadIndent = indent
        p.headIndent = indent
        p.baseWritingDirection = a.isRightToLeft ? .rightToLeft : .natural
        return p
    }

    static func font(_ base: UIFont, _ traits: UIFontDescriptor.SymbolicTraits, mono: Bool) -> UIFont {
        var f = base
        if mono {
            f = UIFont.monospacedSystemFont(ofSize: base.pointSize, weight: traits.contains(.traitBold) ? .bold : .regular)
            if traits.contains(.traitItalic),
               let d = f.fontDescriptor.withSymbolicTraits(f.fontDescriptor.symbolicTraits.union(.traitItalic)) {
                f = UIFont(descriptor: d, size: base.pointSize)
            }
            return f
        }
        if !traits.isEmpty, let d = base.fontDescriptor.withSymbolicTraits(base.fontDescriptor.symbolicTraits.union(traits)) {
            f = UIFont(descriptor: d, size: base.pointSize)
        }
        return f
    }
}

// MARK: - Decorations

/// What attributes cannot draw — the code boxes, the quote bar and the list markers — drawn
/// on a layer behind the text, from the model's ranges.
enum ComposerTextDecoration {
    case codeBox(NSRange, fill: UIColor, stroke: UIColor)
    case codeBlock(NSRange, fill: UIColor, stroke: UIColor)
    case quoteBar(NSRange, color: UIColor)
    case marker(String, location: Int, font: UIFont, color: UIColor)
}

final class ComposerTextDecorationView: UIView {
    weak var textView: ComposerTextView?
    var decorations: [ComposerTextDecoration] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        contentMode = .redraw
    }

    required init?(coder: NSCoder) { fatalError("built in code") }

    override func draw(_ rect: CGRect) {
        guard let tv = textView else { return }
        let length = tv.textStorage.length
        for decoration in decorations {
            switch decoration {
            case let .codeBox(range, fill, stroke):
                // v5 draws no box round inline code: only a style's border, square.
                guard Self.isVisible(fill) || Self.isVisible(stroke),
                      let box = Self.bounds(of: range, in: tv, length: length) else { continue }
                let path = UIBezierPath(rect: box)
                fill.setFill(); path.fill()
                stroke.setStroke(); path.lineWidth = 1; path.stroke()
            case let .codeBlock(range, fill, stroke):
                guard let box = Self.bounds(of: range, in: tv, length: length) else { continue }
                let r = CGRect(x: tv.textContainerInset.left, y: box.minY - 2,
                               width: tv.bounds.width - tv.textContainerInset.left - tv.textContainerInset.right,
                               height: box.height + 4)
                let path = UIBezierPath(roundedRect: r, cornerRadius: 8)
                fill.setFill(); path.fill()
                stroke.setStroke(); path.lineWidth = 1; path.stroke()
            case let .quoteBar(range, color):
                guard let box = Self.bounds(of: range, in: tv, length: length) else { continue }
                // v5's bar: 4 wide, radius 2, 2 in at the top and bottom. v5 hangs it 2 before
                // the text view's edge (CCMC:597-602); this text view clips, so it starts at the edge.
                let bar = CGRect(x: max(tv.textContainerInset.left - 2, 0), y: box.minY + 2, width: 4,
                                 height: max(box.height - 4, 0))
                color.setFill()
                UIBezierPath(roundedRect: bar, cornerRadius: 2).fill()
            case let .marker(text, location, font, color):
                guard let box = Self.bounds(of: NSRange(location: location, length: 0), in: tv, length: length)
                else { continue }
                let x = tv.textContainerInset.left + 4
                (text as NSString).draw(at: CGPoint(x: x, y: box.minY),
                                        withAttributes: [.font: font, .foregroundColor: color])
            }
        }
    }

    static func isVisible(_ color: UIColor) -> Bool {
        var alpha: CGFloat = 0
        color.getWhite(nil, alpha: &alpha)
        return alpha > 0
    }

    /// The union of `range`'s line rects, through `UITextInput`.
    static func bounds(of range: NSRange, in tv: UITextView, length: Int) -> CGRect? {
        guard range.location >= 0, NSMaxRange(range) <= length,
              let start = tv.position(from: tv.beginningOfDocument, offset: range.location),
              let end = tv.position(from: start, offset: range.length),
              let textRange = tv.textRange(from: start, to: end) else { return nil }
        if range.length == 0 {
            let caret = tv.caretRect(for: start)
            return caret.isNull || caret.isInfinite ? nil : caret
        }
        let rects = tv.selectionRects(for: textRange).map(\.rect).filter { !$0.isNull && !$0.isEmpty }
        guard var union = rects.first else { return nil }
        for r in rects.dropFirst() { union = union.union(r) }
        return union
    }
}
