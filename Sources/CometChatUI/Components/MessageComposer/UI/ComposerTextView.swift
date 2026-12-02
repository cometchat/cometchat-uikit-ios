import SwiftUI
import UIKit

// The composer's text input: a `UIViewRepresentable` over a `UITextView` (plan D6) —
// the first `import UIKit` in this module; the layer rule forbids the SDK, not UIKit.
//
// It is a thin adapter between one `UITextView` and one rich-text segment's
// `RichTextEditorController` (Core, E4). It holds no rich-text logic: every edit goes
// to the controller, and whatever the controller then holds is what the view shows —
// Compose's `NormalSegmentTextField` routing (MC:2412-2532). The rules are the spike's
// (spike-report.md, binding for this branch):
//
//   · a change that leaves the text alone restyles the storage IN PLACE — assigning
//     `attributedText` moves the caret to the end on iOS 18 and 26;
//   · a text change reassigns, then sets the selection explicitly;
//   · nothing touches the storage while an IME composition (marked text) is open —
//     the change is parked and applied once the composition commits;
//   · only changes that came from outside are pushed into the view;
//   · the height is `sizeThatFits`, capped; the view scrolls only past the cap.

/// What the text view draws with — resolved from the composer's style.
struct ComposerTextAppearance: Equatable {
    var font: UIFont
    var textColor: UIColor
    var placeholderFont: UIFont
    var placeholderColor: UIColor
    /// Compose styles spans only when `enabledFormats` is non-empty (MC:2575).
    var renderFormats: Bool
    /// Inline code's text — v5's `extendedPrimary700` (RTFM:176-181).
    var inlineCodeTextColor: UIColor
    /// Inline code's character background — v5's `neutral300`.
    var inlineCodeBackgroundColor: UIColor
    /// A link in the draft — v5's system blue, `composerDraftLink` (CCMC:2868-2869).
    var linkColor: UIColor = UIColor(red: 0, green: 0x7A / 255.0, blue: 1, alpha: 1)
    var layoutDirection: LayoutDirection = .leftToRight
    /// Mentions in the draft, drawn only when `renderFormats` (MC:2575). v5's composer
    /// mention look — the theme's primary colour on the input font, no background
    /// (`CometChatMentionsFormatter.composerTextStyle`, origin/master-v5).
    var mentionColor: UIColor = .systemBlue
    /// A mention of the logged-in user or of everyone — v5's `warning` (MENT:26-35);
    /// `nil` draws it as any other mention.
    var selfMentionColor: UIColor? = nil
    /// The inline-code border — none in v5 (clear).
    var inlineCodeBorderColor: UIColor = .clear
    /// The blockquote bar — v5's `primary` (CCMC:68-74).
    var blockquoteBarColor: UIColor = .separator
}

struct ComposerTextView: UIViewRepresentable {
    /// Hands a text view's focus change to the composer on the next main-queue turn, in order.
    /// UIKit can begin or end editing inside a SwiftUI view update — SwiftUI gives the view focus
    /// back when recording ends — and composer state written there is lost: the `.singleLine`
    /// toolbar was left showing without focus, or missing with it (ENG-57383). `updateUIView`
    /// never changes the first responder itself: it defers both `becomeFirstResponder` and the
    /// collapsed row's `resignFirstResponder` (ENG-57997). Every segment's text view — rich text
    /// and code block — reports through here, so when focus moves from one to the next the blur
    /// always lands before the focus and the toolbar stays up.
    @MainActor
    static func reportFocusInOrder(_ report: @escaping @MainActor () -> Void) {
        DispatchQueue.main.async { report() }
    }


    /// Takes a segment's text view — rich text or code block — out of reach while its row is
    /// collapsed for recording: the representable keeps its own size inside the zero-height row,
    /// so it is disabled and hidden, not only clipped, and it gives up the keyboard.
    ///
    /// Never while it is first responder inside `updateUIView`: UIKit resigns a first responder
    /// that is disabled, and that resign — like an explicit one — asks SwiftUI's hosting view for
    /// the next responder, which reads the view graph that is mid-update: an AttributeGraph cycle
    /// that spins the main thread (iOS 27: tapping the mic with the keyboard up froze the chat
    /// screen, ENG-57997). A focused view resigns on the next run-loop turn, outside the update,
    /// and only then is disabled and hidden — unless `isStillCollapsed` says recording ended
    /// before that turn and the row is open again.
    @MainActor
    static func collapse(_ tv: ComposerUITextView, isStillCollapsed: @escaping @MainActor () -> Bool) {
        guard tv.isFirstResponder else {
            tv.isUserInteractionEnabled = false
            tv.isHidden = true
            return
        }
        DispatchQueue.main.async { [weak tv] in
            guard let tv, isStillCollapsed() else { return }
            if tv.isFirstResponder { tv.resignFirstResponder() }
            tv.isUserInteractionEnabled = false
            tv.isHidden = true
        }
    }

    /// The rich-text segment this view edits. The view is positional (MC:1521 renders
    /// segments without keys), so after a clear the same view edits the new segment.
    let segment: ComposerSegment.Normal
    let segmentController: SegmentComposerController
    /// The input state's version — a change makes SwiftUI call `updateUIView`, which
    /// re-reads the controller.
    let version: Int
    let appearance: ComposerTextAppearance
    let placeholder: String
    let showPlaceholder: Bool
    /// The text's own cap: the row's 200 pt less its padding (MC:1349-1350).
    let maxHeight: CGFloat
    /// After every value change the controller has taken — a text edit, or a caret or
    /// selection move (Compose's `onValueChange`, MC:2414).
    let onValueChange: (_ text: String) -> Void
    /// The view became first responder (Compose's `onFocused`, MC:1542-1547).
    let onFocused: () -> Void
    /// The view resigned first responder — the `.singleLine` toolbar hides with it (ENG-57383).
    var onBlurred: (() -> Void)? = nil
    /// The mentions to draw in the segment's current text (`ComposerMentionVisualTransformation`,
    /// MC:2355-2375). Asked only when `appearance.renderFormats`.
    var mentionRanges: (_ text: String) -> [NSRange] = { _ in [] }
    /// Which of `mentionRanges` are of the logged-in user or of everyone — drawn in
    /// `appearance.selfMentionColor` (v5, MENT:26-35).
    var selfMentionRanges: (_ text: String) -> [NSRange] = { _ in [] }
    /// Mention detection on every value change the controller took — a text edit or a caret
    /// move — before `onValueChange` (MC:2507-2519).
    var onMentionInput: ((_ text: String, _ cursor: Int) -> Void)? = nil
    /// A user edit that leaves the text one UTF-16 unit shorter with a collapsed caret — the
    /// backspace-at-mention check (MC:2418-2440). Given the text before the edit and the
    /// caret after it; returning `true` means it replaced the edit itself.
    var onSingleCharacterDeletion: ((_ previousText: String, _ cursor: Int) -> Bool)? = nil
    /// While recording the row is collapsed, not removed (D-12). Compose disposes the text
    /// field, which takes the focus and the keyboard with it (MC:1314-1337); this view
    /// gives them up instead (D-33).
    var resignsFocus = false

    // Hooks the formatting branch adds (plan D2: the view is extended, never rebuilt).
    // Each is the composer's logic; the view only reports the event.

    /// A caret or selection move the controller took, with the text unchanged — where
    /// Compose detects a tap inside a link (MC:2445-2464). Runs before `onValueChange`.
    var onSelectionMoved: (() -> Void)? = nil
    /// Backspace pressed; return `true` to consume it — Compose's `onPreviewKeyEvent`
    /// (MC:2543-2572).
    var onDeleteBackward: (() -> Bool)? = nil
    /// When set, the edit menu appends Bold, Italic, Strikethrough and Code to the
    /// system's items, and a pick calls this — Compose's `RichTextSelectionToolbar`
    /// (MC:2385-2398).
    var onSelectionMenuFormat: ((RichTextFormat) -> Void)? = nil
    /// Custom formatters whose composer styling is drawn over the text — only when
    /// formats render (MC:2366-2375, 2575).
    var formatters: [any CometChatTextFormatter] = []

    // Hooks the attachments branch adds — Compose's `MediaPasteTextToolbar` (MC:2395-2411,
    // 3026-3055): Paste stages clipboard media instead of pasting, and is offered when the
    // clipboard holds media only.

    /// Paste was chosen: `true` means the media was staged and the text paste is skipped.
    var onMediaPaste: (() -> Bool)? = nil
    /// Whether the clipboard holds media the tray would take.
    var hasClipboardMedia: (() -> Bool)? = nil

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> ComposerUITextView {
        let tv = ComposerUITextView()
        tv.delegate = context.coordinator
        tv.backgroundColor = .clear
        // v5: 8 pt above and below the text, none at the sides (CMC:4379).
        tv.textContainerInset = UIEdgeInsets(top: 8, left: 0, bottom: 8, right: 0)
        tv.isScrollEnabled = false
        tv.clipsToBounds = false
        tv.adjustsFontForContentSizeCategory = false
        tv.setContentHuggingPriority(.defaultLow, for: .horizontal)
        tv.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        tv.accessibilityIdentifier = "cometchat.composer.input"
        tv.onLayout = { [weak coordinator = context.coordinator] in coordinator?.didLayout() }
        tv.onDeleteBackward = { [weak coordinator = context.coordinator] in
            coordinator?.handleDeleteBackward() ?? false
        }
        context.coordinator.textView = tv
        ComposerTextViewDiagnostics.didMake(tv)
        return tv
    }

    func updateUIView(_ tv: ComposerUITextView, context: Context) {
        let c = context.coordinator
        c.parent = self
        if c.controller !== segment.controller {
            // A new segment at this position — after a clear. Same view, new model.
            c.controller = segment.controller
            c.lastSpans = nil
        }
        tv.semanticContentAttribute = appearance.layoutDirection == .rightToLeft
            ? .forceRightToLeft : .forceLeftToRight
        // The placeholder's `.natural` alignment follows its own direction, not the text view's:
        // under a SwiftUI right-to-left environment in a left-to-right app it sat on the left.
        tv.placeholderLabel.semanticContentAttribute = tv.semanticContentAttribute
        tv.accessibilityLabel = placeholder
        tv.onMediaPaste = onMediaPaste
        tv.hasClipboardMedia = hasClipboardMedia
        tv.placeholderLabel.text = placeholder
        tv.placeholderLabel.font = appearance.placeholderFont
        tv.placeholderLabel.textColor = appearance.placeholderColor
        tv.placeholderLabel.textAlignment = .natural
        // The caret takes the view's inherited tint, as v5's (spec 3.5).
        c.applyModel(to: tv)
        c.updatePlaceholder()

        // Compose focuses the segment the controller marks, after a clear or a code
        // block exit (MC:697-706).
        if resignsFocus {
            c.collapse(tv)
        } else {
            tv.isUserInteractionEnabled = true
            tv.isHidden = false
            if segmentController.pendingFocusSegmentId == segment.id {
                _ = segmentController.consumePendingFocus()
                // Never synchronously: `becomeFirstResponder` inside `updateUIView` makes SwiftUI's
                // focus bridge read the view graph that is mid-update — an AttributeGraph cycle
                // that spins the main thread (tapping a format button froze the chat screen).
                // The next run-loop turn is outside the update, with or without a window yet.
                if !tv.isFirstResponder {
                    DispatchQueue.main.async { [weak tv] in
                        guard let tv, !tv.isFirstResponder, tv.window != nil else { return }
                        tv.becomeFirstResponder()
                    }
                }
            }
        }
        c.updateScrollEnabled()
        c.scheduleDiagnostics()
    }

    /// Width from the proposal; height from the content, capped at `maxHeight`.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: ComposerUITextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0, width.isFinite else { return nil }
        return Self.fittingSize(of: uiView, width: width, maxHeight: maxHeight)
    }

    static func fittingSize(of tv: UITextView, width: CGFloat, maxHeight: CGFloat) -> CGSize {
        let fitting = tv.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        return CGSize(width: width, height: min(ceil(fitting.height), maxHeight))
    }

    static func dismantleUIView(_ uiView: ComposerUITextView, coordinator: Coordinator) {
        uiView.onLayout = nil
        uiView.onDeleteBackward = nil
        uiView.onMediaPaste = nil
        uiView.hasClipboardMedia = nil
    }

    // MARK: - Coordinator

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: ComposerTextView
        weak var textView: ComposerUITextView?
        /// The editor the view is bound to.
        var controller: RichTextEditorController?
        /// The spans, mentions and appearance last drawn — a difference with the text
        /// unchanged is a restyle.
        var lastSpans: [RichTextSpan]?
        var lastMentions: [NSRange]?
        var lastSelfMentions: [NSRange]?
        var lastAppearance: ComposerTextAppearance?
        /// A model change that arrived during an IME composition.
        var pendingModel = false
        /// Set while the coordinator itself changes the view, so the delegate
        /// callbacks it triggers are not mistaken for the user's.
        var isApplyingModel = false
        private var diagnosticsScheduled = false

        init(parent: ComposerTextView) {
            self.parent = parent
            self.controller = parent.segment.controller
        }

        // MARK: Collapsed row

        /// Takes the view out of reach while its row is collapsed for recording.
        func collapse(_ tv: ComposerUITextView) {
            ComposerTextView.collapse(tv) { [weak self] in self?.parent.resignsFocus == true }
        }

        // MARK: Model → view

        /// Makes the view show the controller's state, touching as little as it can.
        func applyModel(to tv: ComposerUITextView) {
            guard let controller else { return }
            if tv.markedTextRange != nil {
                pendingModel = true
                return
            }
            pendingModel = false
            let state = controller.state
            let appearance = parent.appearance
            let spans = appearance.renderFormats ? state.spans : []
            let mentions = appearance.renderFormats ? parent.mentionRanges(state.text) : []
            let selfMentions = appearance.renderFormats ? parent.selfMentionRanges(state.text) : []
            let formatters = appearance.renderFormats ? parent.formatters : []
            isApplyingModel = true
            defer { isApplyingModel = false }

            if !ComposerTextRenderer.sameUTF16(tv.text, state.text) {
                let before = tv.selectedRange
                tv.attributedText = ComposerTextRenderer.render(state.text, spans: spans, mentions: mentions,
                                                                selfMentions: selfMentions,
                                                                appearance: appearance, formatters: formatters)
                let target = ComposerTextRenderer.range(state, length: (state.text as NSString).length)
                tv.selectedRange = target
                ComposerTextViewDiagnostics.lastApply = "reassign \(fmt(before))->\(fmt(tv.selectedRange))"
            } else if spans != lastSpans || mentions != lastMentions || selfMentions != lastSelfMentions
                        || appearance != lastAppearance || !formatters.isEmpty {
                let before = tv.selectedRange
                let storage = tv.textStorage
                storage.beginEditing()
                ComposerTextRenderer.restyle(storage, spans: spans, mentions: mentions, selfMentions: selfMentions,
                                             appearance: appearance, formatters: formatters)
                storage.endEditing()
                ComposerTextViewDiagnostics.lastApply = "restyle \(fmt(before))->\(fmt(tv.selectedRange))"
            }
            tv.decorations = ComposerTextDecorations.decorations(text: state.text, spans: spans,
                                                                 appearance: appearance)
            let want = ComposerTextRenderer.range(state, length: (tv.text as NSString).length)
            if tv.selectedRange != want { tv.selectedRange = want }
            tv.typingAttributes = ComposerTextRenderer.typingAttributes(appearance: appearance)
            lastSpans = spans
            lastMentions = mentions
            lastSelfMentions = selfMentions
            lastAppearance = appearance
        }

        // MARK: View → model

        /// The one backspace path: the mention rule first — a backspace inside a mention
        /// deletes it whole (MC:2418-2440) — then formatting's — at position 0 after a code
        /// block (MC:2543-2572). `true` consumes the key. The two never both apply: the
        /// mention rule needs a character before the caret, formatting's needs none.
        func handleDeleteBackward() -> Bool {
            if let tv = textView, let range = Self.backspaceRange(tv),
               deleteMention(in: tv, replacing: range, with: "") {
                return true
            }
            return parent.onDeleteBackward?() ?? false
        }

        /// What a backspace would remove: the selection, or the character before the caret;
        /// `nil` at the start or during an IME composition.
        static func backspaceRange(_ tv: UITextView) -> NSRange? {
            guard tv.markedTextRange == nil else { return nil }
            let sel = tv.selectedRange
            if sel.length > 0 { return sel }
            guard sel.location > 0 else { return nil }
            return (tv.text as NSString).rangeOfComposedCharacterSequence(at: sel.location - 1)
        }

        /// Every other edit — a forward delete, a cut, a replacement — gets the same mention
        /// check as Compose's value change does (MC:2419).
        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            guard let tv = textView as? ComposerUITextView, !tv.isDeletingBackward else { return true }
            return !deleteMention(in: tv, replacing: range, with: text)
        }

        /// Compose's backspace-at-mention (MC:2418-2440), before the edit is applied: an edit
        /// that leaves the text one UTF-16 unit shorter with a collapsed caret goes to
        /// `onSingleCharacterDeletion`; if that handled it, the view shows the model's result
        /// and the edit is dropped. Not during an IME composition — nothing touches the
        /// storage then (spike rule; D-37).
        func deleteMention(in tv: ComposerUITextView, replacing range: NSRange, with text: String) -> Bool {
            guard !isApplyingModel, tv.markedTextRange == nil,
                  let handler = parent.onSingleCharacterDeletion else { return false }
            let replacementLength = (text as NSString).length
            guard range.length - replacementLength == 1 else { return false }
            guard handler(tv.text ?? "", range.location + replacementLength) else { return false }
            applyModel(to: tv)
            updatePlaceholder()
            updateScrollEnabled()
            scheduleDiagnostics()
            return true
        }

        func textViewDidChange(_ textView: UITextView) {
            guard !isApplyingModel, let tv = textView as? ComposerUITextView, let controller else { return }
            let sel = tv.selectedRange
            controller.onTextChanged(tv.text, sel.location, NSMaxRange(sel))
            // The controller may rewrite the text (list continuation, an emptied prefix);
            // it is the source of truth, so its state goes back into the view
            // (MC:2335-2339, 2478-2490). A no-op when nothing changed.
            applyModel(to: tv)
            updatePlaceholder()
            updateScrollEnabled()
            parent.onMentionInput?(tv.text, sel.location)
            parent.onValueChange(tv.text)
            scheduleDiagnostics()
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            guard !isApplyingModel, let tv = textView as? ComposerUITextView, let controller else { return }
            if pendingModel, tv.markedTextRange == nil { applyModel(to: tv) }
            // A text edit also moves the selection; `textViewDidChange` routes that one.
            guard ComposerTextRenderer.sameUTF16(tv.text, controller.state.text) else { return }
            let sel = tv.selectedRange
            let state = controller.state
            if sel.location != min(state.selectionStart, state.selectionEnd)
                || NSMaxRange(sel) != max(state.selectionStart, state.selectionEnd) {
                // Compose's `onValueChange` fires on caret and selection moves too, and
                // everything downstream of it runs (MC:2414-2532; D8).
                controller.onTextChanged(tv.text, sel.location, NSMaxRange(sel))
                parent.onSelectionMoved?()
                parent.onMentionInput?(tv.text, sel.location)
                parent.onValueChange(tv.text)
            }
            scheduleDiagnostics()
        }

        func textViewDidBeginEditing(_ textView: UITextView) {
            parent.segmentController.setFocusedSegment(parent.segment.id)
            ComposerTextViewDiagnostics.beginEditingCount += 1
            reportFocus(true)
            scheduleDiagnostics()
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            ComposerTextViewDiagnostics.endEditingCount += 1
            reportFocus(false)
            scheduleDiagnostics()
        }

        private func reportFocus(_ focused: Bool) {
            ComposerTextView.reportFocusInOrder { [weak self] in
                guard let self else { return }
                if focused { self.parent.onFocused() } else { self.parent.onBlurred?() }
            }
        }

        /// The formatting items join the system's only while the composer asks for them;
        /// otherwise `nil` keeps the system menu (MC:2398).
        func textView(_ textView: UITextView, editMenuForTextIn range: NSRange,
                      suggestedActions: [UIMenuElement]) -> UIMenu? {
            guard let onFormat = parent.onSelectionMenuFormat else { return nil }
            return RichTextSelectionMenu.menu(suggestedActions: suggestedActions, onFormat: onFormat)
        }

        // MARK: Layout

        func didLayout() {
            updateScrollEnabled()
            scheduleDiagnostics()
        }

        func updatePlaceholder() {
            guard let tv = textView else { return }
            tv.placeholderLabel.isHidden = !(parent.showPlaceholder && tv.text.isEmpty && tv.markedTextRange == nil)
        }

        /// Scrolling is off until the content passes the cap (spike point 6).
        func updateScrollEnabled() {
            guard let tv = textView, tv.bounds.width > 0 else { return }
            let height = tv.sizeThatFits(CGSize(width: tv.bounds.width, height: .greatestFiniteMagnitude)).height
            let shouldScroll = ceil(height) > parent.maxHeight
            // Unclipped until it scrolls, so v5's blockquote bar can sit 2 pt outside it.
            tv.clipsToBounds = shouldScroll
            if tv.isScrollEnabled != shouldScroll {
                tv.isScrollEnabled = shouldScroll
                if shouldScroll { tv.scrollRangeToVisible(tv.selectedRange) }
            }
        }

        func scheduleDiagnostics() {
            guard ComposerTextViewDiagnostics.isEnabled, !diagnosticsScheduled else { return }
            diagnosticsScheduled = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.diagnosticsScheduled = false
                NotificationCenter.default.post(name: ComposerTextViewDiagnostics.didUpdate, object: self.textView)
            }
        }

        private func fmt(_ r: NSRange) -> String { "\(r.location),\(r.length)" }
    }
}

// MARK: - The text view

/// The `UITextView` the composer drives, with its placeholder, and a layer behind the
/// text for the decorations attributes cannot draw (inline-code boxes, blockquote bars,
/// bullets — MC:2584-2688).
final class ComposerUITextView: UITextView {
    let placeholderLabel: UILabel = {
        let l = UILabel()
        l.numberOfLines = 1
        l.isAccessibilityElement = false
        l.isUserInteractionEnabled = false
        return l
    }()
    let decorationView = ComposerTextDecorationView()
    var onLayout: (() -> Void)?
    /// Backspace; `true` consumes it.
    var onDeleteBackward: (() -> Bool)?
    /// Paste; `true` means the clipboard's media was staged instead (MC:3044-3047).
    var onMediaPaste: (() -> Bool)?
    /// Offers Paste when the clipboard holds media the text paste would ignore (MC:3048-3050).
    var hasClipboardMedia: (() -> Bool)?
    /// What the decoration layer draws.
    var decorations: [ComposerTextDecoration] = [] {
        didSet { if decorations != oldValue || !decorations.isEmpty { decorationView.setNeedsDisplay() } }
    }

    override init(frame: CGRect, textContainer: NSTextContainer?) {
        super.init(frame: frame, textContainer: textContainer)
        decorationView.textView = self
        insertSubview(decorationView, at: 0)
        addSubview(placeholderLabel)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Set while the system applies a backspace the composer let through, so the edit's
    /// `shouldChangeTextIn` does not run the mention check a second time.
    private(set) var isDeletingBackward = false

    override func deleteBackward() {
        if onDeleteBackward?() == true { return }
        isDeletingBackward = true
        defer { isDeletingBackward = false }
        super.deleteBackward()
    }

    override func paste(_ sender: Any?) {
        if onMediaPaste?() == true { return }
        super.paste(sender)
    }

    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        let can = super.canPerformAction(action, withSender: sender)
        if action == #selector(paste(_:)), !can, isEditable { return hasClipboardMedia?() == true }
        return can
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let pad = textContainer.lineFragmentPadding
        let inset = textContainerInset
        let height = placeholderLabel.font.map { ceil($0.lineHeight) } ?? 20
        placeholderLabel.frame = CGRect(x: inset.left + pad, y: inset.top,
                                        width: max(0, bounds.width - inset.left - inset.right - pad * 2),
                                        height: height)
        let outset = ComposerTextDecorations.leadingOutset
        let decorationFrame = CGRect(x: -outset, y: 0, width: bounds.width + outset,
                                     height: max(bounds.height, contentSize.height))
        if decorationView.frame != decorationFrame {
            decorationView.frame = decorationFrame
            decorationView.setNeedsDisplay()
        }
        if subviews.first !== decorationView { sendSubviewToBack(decorationView) }
        onLayout?()
    }
}

// MARK: - Rendering

/// Controller state → attributes — Compose's `SpanBasedVisualTransformation`
/// (MC:2712-2927). Spans, line prefixes and custom formatters are drawn only when
/// `renderFormats` is on (MC:2575); what attributes cannot draw — the inline-code box,
/// the blockquote bar, the bullet — is `ComposerTextDecorations`.
///
/// Compose changes the displayed characters (`- ` → `•  `, `> ` → three spaces) behind
/// an offset mapping. A `UITextView` shows its text storage, so here the characters
/// stay and only their look changes: the marker is drawn clear, kerned to the width of
/// Compose's three-character prefix, and the bullet is drawn over it. The caret offsets
/// are then the controller's offsets, with no mapping.
@MainActor
enum ComposerTextRenderer {

    static func baseAttributes(_ a: ComposerTextAppearance) -> [NSAttributedString.Key: Any] {
        [.font: a.font, .foregroundColor: a.textColor]
    }

    static func typingAttributes(appearance a: ComposerTextAppearance) -> [NSAttributedString.Key: Any] {
        baseAttributes(a)
    }

    static func render(_ text: String, spans: [RichTextSpan], mentions: [NSRange] = [],
                       selfMentions: [NSRange] = [], appearance: ComposerTextAppearance,
                       formatters: [any CometChatTextFormatter] = []) -> NSAttributedString {
        let s = NSMutableAttributedString(string: text, attributes: baseAttributes(appearance))
        restyle(s, spans: spans, mentions: mentions, selfMentions: selfMentions, appearance: appearance,
                formatters: formatters)
        return s
    }

    /// Resets every attribute to the base, then applies the spans, the line prefixes, the
    /// mentions and the formatters' styling — on the storage in place, so the selection and
    /// any marked text survive.
    static func restyle(_ s: NSMutableAttributedString, spans: [RichTextSpan], mentions: [NSRange] = [],
                        selfMentions: [NSRange] = [], appearance: ComposerTextAppearance,
                        formatters: [any CometChatTextFormatter] = []) {
        let full = NSRange(location: 0, length: s.length)
        s.setAttributes(baseAttributes(appearance), range: full)
        for span in spans {
            let start = min(max(0, span.start), s.length)
            let end = min(max(start, span.end), s.length)
            guard end > start else { continue }
            let range = NSRange(location: start, length: end - start)
            for (key, value) in attributes(for: span.formats, appearance: appearance) {
                s.addAttribute(key, value: value, range: range)
            }
        }
        guard appearance.renderFormats else { return }
        styleLinePrefixes(s, appearance: appearance)
        // Mentions over the formats, then the custom formatters — Compose's combined
        // transformation order: spans, mentions, formatters (MC:2371-2375).
        let selfSet = Set(selfMentions)
        for mention in mentions where mention.location >= 0 && NSMaxRange(mention) <= s.length {
            let colour = selfSet.contains(mention) ? appearance.selfMentionColor ?? appearance.mentionColor
                                                   : appearance.mentionColor
            s.addAttribute(.foregroundColor, value: colour, range: mention)
        }
        applyFormatters(formatters, to: s)
    }

    /// Compose's `formatToSpanStyle` plus its decorations (MC:2821-2897). Underline,
    /// strikethrough and link combine as decorations; a link is underlined and takes the
    /// fixed link colour. The inline-code background is a rounded box drawn by
    /// `ComposerTextDecorations`, not a text background.
    static func attributes(for formats: Set<RichTextFormat>,
                           appearance a: ComposerTextAppearance) -> [NSAttributedString.Key: Any] {
        var out: [NSAttributedString.Key: Any] = [:]
        var traits: UIFontDescriptor.SymbolicTraits = []
        if formats.contains(.bold) { traits.insert(.traitBold) }
        if formats.contains(.italic) { traits.insert(.traitItalic) }
        let monospace = formats.contains(.inlineCode) || formats.contains(.codeBlock)
        var font = monospace ? UIFont.monospacedSystemFont(ofSize: a.font.pointSize, weight: .regular) : a.font
        if !traits.isEmpty, let d = font.fontDescriptor.withSymbolicTraits(traits) {
            font = UIFont(descriptor: d, size: font.pointSize)
        }
        out[.font] = font
        if formats.contains(.underline) || formats.contains(.link) {
            out[.underlineStyle] = NSUnderlineStyle.single.rawValue
        }
        if formats.contains(.strikethrough) { out[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
        if formats.contains(.inlineCode) { out[.foregroundColor] = a.inlineCodeTextColor }
        // CODE_BLOCK as a span: monospace on light grey at 30% (MC:2891-2894).
        if formats.contains(.codeBlock) { out[.backgroundColor] = UIColor.lightGray.withAlphaComponent(0.3) }
        if formats.contains(.link) { out[.foregroundColor] = a.linkColor }
        return out
    }

    /// The bold font Compose gives list markers (MC:2899-2926).
    static func boldFont(_ font: UIFont) -> UIFont {
        font.fontDescriptor.withSymbolicTraits(.traitBold).map { UIFont(descriptor: $0, size: font.pointSize) } ?? font
    }

    static func width(_ string: String, _ font: UIFont) -> CGFloat {
        (string as NSString).size(withAttributes: [.font: font]).width
    }

    /// `- ` shows as a bold `•` and two spaces; `> ` as three spaces with the bar
    /// drawn beside it, and its wrapped lines indented 10; `N. ` is bold (MC:2737-2926).
    static func styleLinePrefixes(_ s: NSMutableAttributedString, appearance a: ComposerTextAppearance) {
        let bold = boldFont(a.font)
        let space = width(" ", a.font)
        for line in ComposerLines.lines(of: s.string) {
            switch line.kind {
            case .bullet:
                // "•  " is three characters where "- " is two (MC:2743).
                s.addAttribute(.foregroundColor, value: UIColor.clear, range: NSRange(location: line.start, length: 1))
                s.addAttribute(.kern, value: width("•", bold) + space - width("-", a.font),
                               range: NSRange(location: line.start, length: 1))
            case .blockquote:
                s.addAttribute(.foregroundColor, value: UIColor.clear, range: NSRange(location: line.start, length: 1))
                s.addAttribute(.kern, value: 2 * space - width(">", a.font),
                               range: NSRange(location: line.start, length: 1))
                let paragraph = NSMutableParagraphStyle()
                paragraph.firstLineHeadIndent = 0
                paragraph.headIndent = 10                                   // restLine = 10.sp
                s.addAttribute(.paragraphStyle, value: paragraph,
                               range: NSRange(location: line.start, length: line.length))
            case .ordered(let prefixLength):
                s.addAttributes([.font: bold, .foregroundColor: a.textColor],
                                range: NSRange(location: line.start, length: prefixLength))
            case .plain:
                break
            }
        }
    }

    /// Custom formatters style their tokens in the composer — attributes only, never the
    /// characters (`CometChatTextFormatter.applyComposerSpans`; Compose's
    /// `composerVisualTransformation`, MC:2366-2375). A formatter that changed the text
    /// is ignored.
    static func applyFormatters(_ formatters: [any CometChatTextFormatter], to s: NSMutableAttributedString) {
        guard !formatters.isEmpty else { return }
        let plain = s.string
        for formatter in formatters {
            var attributed = AttributedString(plain)
            formatter.applyComposerSpans(&attributed)
            guard String(attributed.characters) == plain,
                  let styled = try? NSAttributedString(attributed, including: \.uiKit) else { continue }
            styled.enumerateAttributes(in: NSRange(location: 0, length: styled.length)) { attrs, range, _ in
                guard !attrs.isEmpty, NSMaxRange(range) <= s.length else { return }
                s.addAttributes(attrs, range: range)
            }
        }
    }

    /// The controller's selection as an `NSRange`, clamped to `length`.
    static func range(_ state: RichTextEditorState, length: Int) -> NSRange {
        let lo = min(max(0, min(state.selectionStart, state.selectionEnd)), length)
        let hi = min(max(lo, max(state.selectionStart, state.selectionEnd)), length)
        return NSRange(location: lo, length: hi - lo)
    }

    /// UTF-16 equality — Swift's `==` on `String` is canonical equivalence, which would
    /// call a precomposed and a decomposed "é" equal while their offsets differ.
    nonisolated static func sameUTF16(_ a: String, _ b: String) -> Bool {
        a.utf16.elementsEqual(b.utf16)
    }
}

// MARK: - Diagnostics

/// Read-outs for the storybook harness and its UI tests — never for integrators. The D2
/// guard needs facts a keyboard check cannot give: how many text views were created,
/// and whether one resigned (spike-report.md, "D2 guard").
@_spi(ComposerDiagnostics)
@MainActor
public enum ComposerTextViewDiagnostics {
    /// Off by default; the harness turns it on to receive ``didUpdate``.
    public static var isEnabled = false
    /// Posted, coalesced, after the text view changed; the object is the `UITextView`.
    public static let didUpdate = Notification.Name("CometChatComposerTextViewDidUpdate")
    /// How many composer text views this process has created.
    public static private(set) var makeCount = 0
    /// How many times a composer text view began editing.
    public static fileprivate(set) var beginEditingCount = 0
    /// How many times a composer text view ended editing — a resign.
    public static fileprivate(set) var endEditingCount = 0
    /// What the last model → view update did to the selection, e.g. `restyle 5,0->5,0`.
    public static fileprivate(set) var lastApply = "-"
    /// The most recently created composer text view.
    public static private(set) weak var textView: UITextView?

    static func didMake(_ tv: UITextView) {
        makeCount += 1
        textView = tv
    }
}
