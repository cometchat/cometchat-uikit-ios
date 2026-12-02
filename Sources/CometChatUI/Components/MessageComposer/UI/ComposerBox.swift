import SwiftUI

// The compose box and the composer's regions.
//
// Every region below has a FIXED position in the one view tree (plan D2) and renders
// nothing — zero height — until its Phase 2 branch fills it in. A branch replaces the
// body of its own region function and nothing else, so the branches do not collide.

extension CometChatMessageComposer {

    /// The box — Compose's inner `Column` (MC:1232-1250) with v5's insets: 8 pt at the
    /// sides and bottom, none at the top (CMC:648-652). Its regions are views of their own,
    /// over `reference` (ENG-57715).
    @ViewBuilder
    func composeBox(_ s: ResolvedComposerStyle, _ v: ComposerVisibility,
                    _ state: MessageComposerInputState, hasContent: Bool,
                    reference: ComposerReference) -> some View {
        let singleLine = layoutMode == .singleLine
        let shape = RoundedRectangle(cornerRadius: singleLine ? 0 : s.composeBoxShapeRadius)
        VStack(spacing: 0) {
            ComposerEditPreviewRegion(reference: reference)
            ComposerReplyPreviewRegion(reference: reference, visibility: v)
            // ENG-57383 §3: the tray above the input row in `.singleLine`.
            ComposerAttachmentTrayRegion(reference: reference, aboveInput: true)
            ComposerRecorderRegion(reference: reference)
            // Compose swaps the input row for the recorder (MC:1314-1337). Here the row
            // stays in the tree and collapses, so the text view is never rebuilt (D2).
            ComposerInputRow(reference: reference, visibility: v, state: state, hasContent: hasContent)
                .frame(height: isRecording ? 0 : nil, alignment: .top)
                .clipped()
                .opacity(isRecording ? 0 : 1)
                .allowsHitTesting(!isRecording)
                .accessibilityHidden(isRecording)
            ComposerAttachmentTrayRegion(reference: reference, aboveInput: false)
            ComposerFormattingToolbarRegion(reference: reference, state: state)
            ComposerSecondRowRegion(reference: reference, visibility: v, state: state, hasContent: hasContent)
        }
        // D7 as amended (Ashfaq, 2026-10-05): the box is chrome, and on the glass path it draws
        // nothing of its own — no fill, no outline, no corner (`composeBoxFill`,
        // `composeBoxOutlineWidth`, `composeBoxShapeRadius`; spec §4.25, §4.25a). The container's
        // one material is then the composer's only surface, edge to edge, which is what the owner
        // asked for twice. On the fallback path this is v5's `background1` field in its 1-pt
        // `strokeDefault` outline at r8, byte for byte what it was.
        // `.singleLine` (ENG-57383): no box at all — its shapes float, each drawing its own surface,
        // and the input capsule takes the `composeBox…` values.
        .background(singleLine ? .clear : s.composeBoxFill)
        .clipShape(shape)
        .overlay {
            if !singleLine && s.composeBoxOutlineWidth > 0 {
                shape.strokeBorder(s.composeBoxStrokeColor, lineWidth: s.composeBoxOutlineWidth)
            }
        }
        .padding(.horizontal, singleLine ? 0 : 8)
        .padding(.bottom, singleLine ? 0 : 8)
    }

    // MARK: - Regions filled by the Phase 2 branches

    /// State 20 — the mention suggestion list, above the box (MC:1119-1199).
    /// `ComposerMentions.swift`.
    @ViewBuilder
    func suggestionListRegion(_ s: ResolvedComposerStyle) -> some View {
        mentionSuggestionList(s)
    }

    /// State 35 — the mention-limit info row (MC:1204-1227). `ComposerMentions.swift`.
    @ViewBuilder
    func mentionInfoRegion(_ s: ResolvedComposerStyle) -> some View {
        mentionInfoRow(s)
    }

    /// State 6 — the edit preview (MC:1252-1269): the custom `editPreviewView`, else
    /// ``DefaultEditPreview``. There is no hide flag (Compose has none). Both close with
    /// ``closeEditPreview()``.
    @ViewBuilder
    func editPreviewRegion(_ s: ResolvedComposerStyle) -> some View {
        if let preview = editPreview {
            if let slot = resolvedEditPreviewView {
                slot(preview) { closeEditPreview() }
                    .modifier(SingleLineRegion(isSingleLine: layoutMode == .singleLine))
            } else {
                DefaultEditPreview(message: preview, style: s) { closeEditPreview() }
                    .modifier(SingleLineCard(style: s, edit: true, isSingleLine: layoutMode == .singleLine))
            }
        }
    }

    /// States 7, 8 — the reply preview, unless `hideMessagePreview` (MC:1272-1287): the
    /// custom `replyPreviewView`, else ``DefaultReplyPreview``. Hiding it hides only the
    /// preview — the reply stays set and the next send is still quoted (android-bugs
    /// #61). Both close with ``closeReplyPreview()``.
    @ViewBuilder
    func replyPreviewRegion(_ s: ResolvedComposerStyle, _ v: ComposerVisibility) -> some View {
        if let preview = replyPreview, !v.hideMessagePreview {
            if let slot = resolvedReplyPreviewView {
                slot(preview) { closeReplyPreview() }
                    .modifier(SingleLineRegion(isSingleLine: layoutMode == .singleLine))
            } else {
                DefaultReplyPreview(message: preview, style: s) { closeReplyPreview() }
                    .modifier(SingleLineCard(style: s, edit: false, isSingleLine: layoutMode == .singleLine))
            }
        }
    }

    /// Closing the edit preview: `clearEditMessage()`, then the segments are cleared —
    /// Compose's `segmentController.clear()` and nothing more (MC:1254-1256, 1263-1266).
    /// Not the post-send clear: no typing end, no text-changed callback, and none of the
    /// mention reset that clear does (MC:1710-1720; android-bugs #60).
    func closeEditPreview() {
        onEditPreviewClose?()
        input.clearSegments()
    }

    /// Closing the reply preview: `clearReplyMessage()` only — the input stays
    /// (MC:1274-1275, 1281-1283).
    func closeReplyPreview() {
        onReplyPreviewClose?()
    }

    /// States 18, 19, 31, 34 — the inline audio recorder, in place of the input row while
    /// `composerMode` is `.recording` (MC:1314-1335): the edit and reply previews stay above
    /// it, the tray and the toolbar below. Its style is the default — Compose hard-codes it
    /// (MC:1322). It enters idle and starts itself (CIAR:255-261); it leaves when the store
    /// exits recording mode, after a send, a delete or an error.
    ///
    /// `.singleLine` draws it as three of the row's floating shapes (ENG-57725) —
    /// `[bin] [recorder capsule] [send]`, the send the row's own send circle — and `.multiLine`
    /// as the one panel.
    @ViewBuilder
    func recorderRegion(_ s: ResolvedComposerStyle) -> some View {
        if isRecording {
            CometChatInlineAudioRecorder(
                state: recorderState,
                actions: recorderActions,
                onSubmit: { recordingSubmitted($0) },
                onCancel: { recordingCancelled() },
                onError: { recordingFailed($0) })
                .composerLayout(layoutMode)
                // `.multiLine` glass: the panel is a surface inside the container, so it drops its
                // fill and the container's one material shows through it; the recorder's send disc
                // is a control, so it takes an interactive glass circle instead (spec §4.25). The
                // panel's border and the `error` recording dot stay on both paths.
                // `.singleLine` has no container: its shapes take their surfaces from `s` (R3).
                .composerGlass(s.chromeBackgroundIsMaterial && layoutMode == .multiLine)
                // In the input row's place: 12 from the sides, 8 above and below.
                .padding(.horizontal, layoutMode == .singleLine ? ComposerMetrics.sideMargin : 0)
                .padding(.vertical, layoutMode == .singleLine ? ComposerMetrics.shapeSpacing : 0)
        }
    }

    /// States 12–14, 36 — the attachment tray: above the input row in `.singleLine`
    /// (ENG-57383 §3), below it — or below the recorder while recording — in `.multiLine`
    /// (MC:1289-1311, 1336, 1731). The menu, the pickers and the poll sheet
    /// the attachment button leads to are presented around the composer.
    /// `ComposerAttachments.swift`.
    @ViewBuilder
    func attachmentTrayRegion(_ s: ResolvedComposerStyle, aboveInput: Bool) -> some View {
        // The tray keeps its own insets in both layouts — 12 at the sides, as UIKit's. In
        // `.singleLine` it sits on a card like the previews (ENG-57383 §3, §4).
        if aboveInput == (layoutMode == .singleLine) {
            if layoutMode == .singleLine {
                if Self.showsTrayCard(layoutMode: layoutMode, enableMultipleAttachments: enableMultipleAttachments,
                                      hasTiles: !attachmentTiles.isEmpty) {
                    attachmentTray(s).modifier(SingleLineTrayCard(style: s))
                }
            } else {
                attachmentTray(s)
            }
        }
    }

    /// The tray's `.singleLine` card shows with the tray: multiple attachments on and a tile staged.
    static func showsTrayCard(layoutMode: ComposerLayoutMode, enableMultipleAttachments: Bool,
                              hasTiles: Bool) -> Bool {
        layoutMode == .singleLine && enableMultipleAttachments && hasTiles
    }

    /// States 9–11, 39 — the formatting toolbar, shown when `showRichTextToolbar`
    /// (MC:1735-1897), with `trailingToolbarContent` at its end, and the link dialog and
    /// popup. `ComposerFormatting.swift`.
    @ViewBuilder
    func richTextToolbarRegion(_ s: ResolvedComposerStyle, _ state: MessageComposerInputState) -> some View {
        formattingToolbar(s, state)
    }

    /// States 32, 33 — the multi-line layout's second row (D1, E1): a separator, then
    /// the buttons or, after `Aa`, the formatting toolbar. `ComposerMultiline.swift`.
    @ViewBuilder
    func secondRowRegion(_ s: ResolvedComposerStyle, _ v: ComposerVisibility,
                         _ state: MessageComposerInputState, hasContent: Bool) -> some View {
        multilineSecondRow(s, v, state, hasContent: hasContent)
    }

    /// State 37 — the sticker keyboard, below the footer, while it is open
    /// (MC:1903-1929). `ComposerStickerKeyboard.swift`.
    @ViewBuilder
    func stickerKeyboardRegion(_ s: ResolvedComposerStyle) -> some View {
        stickerKeyboard(s)
    }
}

// MARK: - The regions as views (ENG-57715)
//
// Each region is a view of its own, so SwiftUI builds its body as its own graph node instead of
// as one more builder nested inside the composer's `body`. A debug build keeps every level of one
// body's builders on the stack together — the composer's chain of them, down to the text, overflowed
// a device's 1 MB main stack. A region holds the composer through `ComposerReference`, reads the
// style the composer resolved from the environment, and draws exactly what its region function draws.

/// The compose box (``CometChatMessageComposer/composeBox(_:_:_:hasContent:reference:)``).
struct ComposerComposeBox: View {
    let reference: ComposerReference
    let visibility: ComposerVisibility
    let state: MessageComposerInputState
    let hasContent: Bool
    @Environment(\.resolvedComposerStyle) private var style

    var body: some View {
        reference.composer.composeBox(style, visibility, state, hasContent: hasContent, reference: reference)
    }
}

/// State 20 — the mention suggestion list (``CometChatMessageComposer/suggestionListRegion(_:)``).
struct ComposerSuggestionListRegion: View {
    let reference: ComposerReference
    @Environment(\.resolvedComposerStyle) private var style

    var body: some View {
        reference.composer.suggestionListRegion(style)
    }
}

/// State 35 — the mention-limit info row (``CometChatMessageComposer/mentionInfoRegion(_:)``).
struct ComposerMentionInfoRegion: View {
    let reference: ComposerReference
    @Environment(\.resolvedComposerStyle) private var style

    var body: some View {
        reference.composer.mentionInfoRegion(style)
    }
}

/// State 6 — the edit preview (``CometChatMessageComposer/editPreviewRegion(_:)``).
private struct ComposerEditPreviewRegion: View {
    let reference: ComposerReference
    @Environment(\.resolvedComposerStyle) private var style

    var body: some View {
        reference.composer.editPreviewRegion(style)
    }
}

/// States 7, 8 — the reply preview (``CometChatMessageComposer/replyPreviewRegion(_:_:)``).
private struct ComposerReplyPreviewRegion: View {
    let reference: ComposerReference
    let visibility: ComposerVisibility
    @Environment(\.resolvedComposerStyle) private var style

    var body: some View {
        reference.composer.replyPreviewRegion(style, visibility)
    }
}

/// States 12–14, 36 — the attachment tray, above or below the input row
/// (``CometChatMessageComposer/attachmentTrayRegion(_:aboveInput:)``).
private struct ComposerAttachmentTrayRegion: View {
    let reference: ComposerReference
    let aboveInput: Bool
    @Environment(\.resolvedComposerStyle) private var style

    var body: some View {
        reference.composer.attachmentTrayRegion(style, aboveInput: aboveInput)
    }
}

/// States 18, 19, 31, 34 — the inline audio recorder (``CometChatMessageComposer/recorderRegion(_:)``).
private struct ComposerRecorderRegion: View {
    let reference: ComposerReference
    @Environment(\.resolvedComposerStyle) private var style

    var body: some View {
        reference.composer.recorderRegion(style)
    }
}

/// States 9–11, 39 — the formatting toolbar and the link alerts
/// (``CometChatMessageComposer/richTextToolbarRegion(_:_:)``).
private struct ComposerFormattingToolbarRegion: View {
    let reference: ComposerReference
    let state: MessageComposerInputState
    @Environment(\.resolvedComposerStyle) private var style

    var body: some View {
        reference.composer.richTextToolbarRegion(style, state)
    }
}

/// States 32, 33 — the multi-line layout's second row
/// (``CometChatMessageComposer/secondRowRegion(_:_:_:hasContent:)``).
private struct ComposerSecondRowRegion: View {
    let reference: ComposerReference
    let visibility: ComposerVisibility
    let state: MessageComposerInputState
    let hasContent: Bool
    @Environment(\.resolvedComposerStyle) private var style

    var body: some View {
        reference.composer.secondRowRegion(style, visibility, state, hasContent: hasContent)
    }
}

/// State 37 — the sticker keyboard (``CometChatMessageComposer/stickerKeyboardRegion(_:)``).
struct ComposerStickerKeyboardRegion: View {
    let reference: ComposerReference
    @Environment(\.resolvedComposerStyle) private var style

    var body: some View {
        reference.composer.stickerKeyboardRegion(style)
    }
}

// MARK: - `.singleLine` regions above the input (ENG-57383 §3)

/// A region above the `.singleLine` input row: inset 12 pt from the sides, 8 pt above the next.
/// `.multiLine` is drawn as before.
struct SingleLineRegion: ViewModifier {
    let isSingleLine: Bool

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, isSingleLine ? ComposerMetrics.sideMargin : 0)
            .padding(.top, isSingleLine ? ComposerMetrics.cardBottomSpacing : 0)
    }
}

/// The attachment tray as a `.singleLine` card (Ashfaq, 2026-11-18): the card surface —
/// glass, or the shapes' fill with a hairline — at 16 pt, following the per-element style rule
/// (`backgroundColor`, `strokeColor`/`strokeWidth`, `cornerRadius`); 12 from the sides, 8 above
/// the input row. The tray keeps its own insets inside it.
struct SingleLineTrayCard: ViewModifier {
    let style: ResolvedComposerStyle
    @Environment(\.displayScale) private var displayScale

    func body(content: Content) -> some View {
        let surface = style.surface(.card, displayScale: displayScale)
        content
            .clipShape(ComposerSurfaceShape(cornerRadius: surface.cornerRadius))
            .background { Color.clear.composerSurface(surface) }
            .modifier(SingleLineRegion(isSingleLine: true))
    }
}

/// A default preview as a `.singleLine` card: the card's surface — glass, or the preview's own
/// fill — with its 16-pt corner, the preview inside drawing none of its own.
struct SingleLineCard: ViewModifier {
    let style: ResolvedComposerStyle
    let edit: Bool
    let isSingleLine: Bool
    @Environment(\.displayScale) private var displayScale

    func body(content: Content) -> some View {
        let surface = style.cardSurface(edit: edit, displayScale: displayScale)
        content
            .environment(\.composerShapeChrome, isSingleLine)
            .clipShape(ComposerSurfaceShape(cornerRadius: isSingleLine ? surface.cornerRadius : 0))
            .background {
                if isSingleLine { Color.clear.composerSurface(surface) }
            }
            .modifier(SingleLineRegion(isSingleLine: isSingleLine))
    }
}
