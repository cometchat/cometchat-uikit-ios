import SwiftUI
import UIKit

// A code block's input — Compose's `CodeSegmentTextField` (MC:2150-2273) with v5's look:
// plain monospace `neutral900` text on v5's fixed code-block fill in an 8 pt rounded
// 1-pt border (CMCS:36-66; CCMC:39-46), 12 × 8 padding, with
// the localized placeholder "Enter code..." (MC:2263 hard-codes it; android-bugs #67). No
// formatting, no mention detection.
//
// Like `ComposerTextView`, an adapter only: it reports value changes, backspace and
// focus, and the composer applies Compose's rules through `SegmentComposerController`
// (double Return leaves the block, backspace in an empty block removes it — D6).

/// What a code block draws with.
struct ComposerCodeAppearance: Equatable {
    var font: UIFont
    var textColor: UIColor
    var placeholderColor: UIColor
    var background: Color
    var border: Color
    var layoutDirection: LayoutDirection = .leftToRight
}

struct ComposerCodeTextView: View {
    let segment: ComposerSegment.Code
    let segmentController: SegmentComposerController
    let version: Int
    let appearance: ComposerCodeAppearance
    let maxHeight: CGFloat
    /// `(previous, new, selectionStart)` after every text or selection change.
    let onValueChange: (_ previous: String, _ text: String, _ selectionStart: Int) -> Void
    /// Backspace pressed; `true` consumes it.
    let onDeleteBackward: () -> Bool
    let onFocused: () -> Void
    /// The view resigned first responder (ENG-57383).
    let onBlurred: () -> Void
    /// While recording the row is collapsed, not removed: the block gives up the focus and the
    /// keyboard, as the rich-text view does (`ComposerTextView.resignsFocus`, ENG-57997).
    let resignsFocus: Bool

    /// The placeholder and VoiceOver label, from the string catalogue (android-bugs #67).
    static var placeholder: String { CometChatStrings.composerCodePlaceholder }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 8)
        ComposerCodeTextViewRepresentable(
            segment: segment, segmentController: segmentController, version: version,
            appearance: appearance, maxHeight: maxHeight,
            onValueChange: onValueChange, onDeleteBackward: onDeleteBackward, onFocused: onFocused,
            onBlurred: onBlurred, resignsFocus: resignsFocus)
            .background(shape.fill(appearance.background))
            .clipShape(shape)
            .overlay(shape.strokeBorder(appearance.border, lineWidth: 1))
    }
}

struct ComposerCodeTextViewRepresentable: UIViewRepresentable {
    let segment: ComposerSegment.Code
    let segmentController: SegmentComposerController
    let version: Int
    let appearance: ComposerCodeAppearance
    let maxHeight: CGFloat
    let onValueChange: (_ previous: String, _ text: String, _ selectionStart: Int) -> Void
    let onDeleteBackward: () -> Bool
    let onFocused: () -> Void
    let onBlurred: () -> Void
    var resignsFocus: Bool

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> ComposerUITextView {
        let tv = ComposerUITextView()
        tv.delegate = context.coordinator
        tv.backgroundColor = .clear
        tv.textContainerInset = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 12)
        tv.textContainer.lineFragmentPadding = 0
        tv.isScrollEnabled = false
        tv.autocorrectionType = .no
        tv.autocapitalizationType = .none
        tv.smartQuotesType = .no
        tv.smartDashesType = .no
        tv.spellCheckingType = .no
        tv.setContentHuggingPriority(.defaultLow, for: .horizontal)
        tv.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        tv.accessibilityIdentifier = "cometchat.composer.codeInput"
        tv.onDeleteBackward = { [weak coordinator = context.coordinator] in
            coordinator?.parent.onDeleteBackward() ?? false
        }
        tv.onLayout = { [weak coordinator = context.coordinator] in coordinator?.updateScrollEnabled() }
        context.coordinator.textView = tv
        return tv
    }

    func updateUIView(_ tv: ComposerUITextView, context: Context) {
        let c = context.coordinator
        c.parent = self
        tv.font = appearance.font
        tv.textColor = appearance.textColor
        // The caret takes the inherited tint, as the input's (spec 3.5).
        tv.semanticContentAttribute = appearance.layoutDirection == .rightToLeft ? .forceRightToLeft : .forceLeftToRight
        tv.placeholderLabel.text = ComposerCodeTextView.placeholder
        tv.placeholderLabel.font = appearance.font
        tv.placeholderLabel.textColor = appearance.placeholderColor
        tv.accessibilityLabel = ComposerCodeTextView.placeholder
        // Sync from the segment when it changed outside the view — a double Return
        // trims it (MC:2179-2184); the caret goes to the end.
        if tv.markedTextRange == nil, !ComposerTextRenderer.sameUTF16(tv.text, segment.text) {
            c.isApplying = true
            tv.text = segment.text
            let end = (segment.text as NSString).length
            tv.selectedRange = NSRange(location: end, length: 0)
            c.isApplying = false
        }
        c.lastText = tv.text
        c.updatePlaceholder()
        if resignsFocus {
            // Never synchronously inside `updateUIView` either: a focused block resigns on the
            // next run-loop turn, then is disabled and hidden (`ComposerTextView.collapse`).
            ComposerTextView.collapse(tv) { [weak c] in c?.parent.resignsFocus == true }
        } else {
            tv.isUserInteractionEnabled = true
            tv.isHidden = false
            if segmentController.pendingFocusSegmentId == segment.id {
                _ = segmentController.consumePendingFocus()
                // Never synchronously inside `updateUIView` (see ComposerTextView): the focus
                // bridge would read the view graph mid-update and spin on the cycle.
                if !tv.isFirstResponder {
                    DispatchQueue.main.async { [weak tv] in
                        guard let tv, !tv.isFirstResponder, tv.window != nil else { return }
                        tv.becomeFirstResponder()
                    }
                }
            }
        }
        c.updateScrollEnabled()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: ComposerUITextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0, width.isFinite else { return nil }
        return ComposerTextView.fittingSize(of: uiView, width: width, maxHeight: maxHeight)
    }

    static func dismantleUIView(_ uiView: ComposerUITextView, coordinator: Coordinator) {
        uiView.onLayout = nil
        uiView.onDeleteBackward = nil
    }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: ComposerCodeTextViewRepresentable
        weak var textView: ComposerUITextView?
        /// The text as the view last reported it — Compose's `tfv.text`.
        var lastText = ""
        var isApplying = false

        init(parent: ComposerCodeTextViewRepresentable) {
            self.parent = parent
            self.lastText = parent.segment.text
        }

        func textViewDidChange(_ textView: UITextView) {
            guard !isApplying, textView.markedTextRange == nil else { return }
            report(textView)
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            guard !isApplying, textView.markedTextRange == nil,
                  ComposerTextRenderer.sameUTF16(textView.text, lastText) else { return }
            // Compose's `onValueChange` also runs on caret moves (MC:2199).
            report(textView)
        }

        private func report(_ textView: UITextView) {
            let previous = lastText
            lastText = textView.text
            updatePlaceholder()
            parent.onValueChange(previous, textView.text, textView.selectedRange.location)
        }

        /// The segment takes focus at once, as the rich-text view's; the composer hears of it in
        /// order with the other text views' reports (`ComposerTextView.reportFocusInOrder`), so a
        /// blur queued by the text view focus came from can't land after it (ENG-57383).
        func textViewDidBeginEditing(_ textView: UITextView) {
            parent.segmentController.setFocusedSegment(parent.segment.id)
            ComposerTextView.reportFocusInOrder { [weak self] in self?.parent.onFocused() }
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            ComposerTextView.reportFocusInOrder { [weak self] in self?.parent.onBlurred() }
        }

        func updatePlaceholder() {
            guard let tv = textView else { return }
            tv.placeholderLabel.isHidden = !(tv.text.isEmpty && tv.markedTextRange == nil)
        }

        func updateScrollEnabled() {
            guard let tv = textView, tv.bounds.width > 0 else { return }
            let height = tv.sizeThatFits(CGSize(width: tv.bounds.width, height: .greatestFiniteMagnitude)).height
            let shouldScroll = ceil(height) > parent.maxHeight
            if tv.isScrollEnabled != shouldScroll {
                tv.isScrollEnabled = shouldScroll
                if shouldScroll { tv.scrollRangeToVisible(tv.selectedRange) }
            }
        }
    }
}
