import SwiftUI

// The formatting toolbar — Compose's `CometChatRichTextToolbar`
// (`ui/CometChatRichTextToolbar.kt`, public there, so public here — surface.md §2.1),
// drawn as v5's compact composer draws its toolbar
// (`Shared/Views/RichTextToolbar/CometChatRichTextToolbar.swift`, `RichTextToolbarStyle.swift`):
// a horizontally scrolling row on `backgroundColor02` inside a 1 pt `borderColorLight`
// border, 30 pt buttons with a 4 pt-radius highlight when active, v5's glyphs at their
// natural size (its assets and SF Symbols, `FormatType.swift:12-85`), and 1 × 24
// `neutral400` dividers (`RichTextToolbarStyle.swift:14-36`).
//
// Content and behaviour are Compose's: the ten buttons in Compose's order — close
// (only with `onCloseClick`, the multi-line row), Bold, Italic, Underline,
// Strikethrough | Link, Ordered list, Bullet list | Blockquote, Inline code, Code
// block — each shown only if its format is enabled; **both dividers always**, even
// around an empty group (`CometChatRichTextToolbar.kt:154-217`; android-bugs #66); a
// disabled button greys out and ignores taps; the link button calls `onLinkClick`,
// every other button `onFormatClick`; trailing content after a divider of its own.
//
// Each button keeps a 44 × 44 hit area around v5's 30 pt highlight — v5's buttons are
// 30 pt targets, under the accessibility minimum (master plan P1); Compose's are 40.

/// The formatting toolbar: a horizontally scrolling row of format buttons in three groups —
/// Bold, Italic, Underline, Strikethrough | Link, Ordered list, Bullet list | Blockquote,
/// Inline code, Code block — with optional leading close and trailing content.
///
/// Only enabled formats get a button; both dividers always show. The link button calls
/// `onLinkClick`, every other button `onFormatClick`.
public struct CometChatRichTextToolbar: View {

    let style: ResolvedComposerStyle
    let activeFormats: Set<RichTextFormat>
    let disabledFormats: Set<RichTextFormat>
    let enabledFormats: Set<RichTextFormat>
    let onFormatClick: (RichTextFormat) -> Void
    let onLinkClick: () -> Void
    let onCloseClick: (() -> Void)?
    let trailingToolbarContent: (() -> AnyView)?

    /// Creates the toolbar.
    ///
    /// - Parameters:
    ///   - activeFormats: highlighted.
    ///   - disabledFormats: greyed out and not tappable.
    ///   - enabledFormats: which buttons exist. Compose's default: all ten.
    ///   - onCloseClick: when set, a close button leads the row (the multi-line layout).
    ///   - trailingToolbarContent: rendered after the built-in buttons and a divider.
    public init(style: ResolvedComposerStyle,
                activeFormats: Set<RichTextFormat> = [],
                disabledFormats: Set<RichTextFormat> = [],
                enabledFormats: Set<RichTextFormat> = Set(RichTextFormat.allCases),
                onFormatClick: @escaping (RichTextFormat) -> Void = { _ in },
                onLinkClick: @escaping () -> Void = {},
                onCloseClick: (() -> Void)? = nil,
                trailingToolbarContent: (() -> AnyView)? = nil) {
        self.style = style
        self.activeFormats = activeFormats
        self.disabledFormats = disabledFormats
        self.enabledFormats = enabledFormats
        self.onFormatClick = onFormatClick
        self.onLinkClick = onLinkClick
        self.onCloseClick = onCloseClick
        self.trailingToolbarContent = trailingToolbarContent
    }

    /// The buttons in Compose's order, with the dividers between the three groups
    /// (`CometChatRichTextToolbar.kt:94-262`).
    enum Item: Equatable {
        case format(RichTextFormat)
        case divider
    }

    static let layout: [Item] = [
        .format(.bold), .format(.italic), .format(.underline), .format(.strikethrough),
        .divider,
        .format(.link), .format(.orderedList), .format(.bulletList),
        .divider,
        .format(.blockquote), .format(.inlineCode), .format(.codeBlock),
    ]

    /// What the row shows for `enabledFormats`: the enabled buttons and both dividers.
    static func items(enabledFormats: Set<RichTextFormat>) -> [Item] {
        layout.filter { item in
            if case .format(let f) = item { return enabledFormats.contains(f) }
            return true
        }
    }

    @Environment(\.composerShapeChrome) private var shapeChrome

    /// The scrolling button row on `richTextToolbarBackgroundColor`, in its border.
    public var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                if let onCloseClick {
                    Button(action: onCloseClick) {
                        ComposerGlyph(image: style.formattingToolbarCloseIcon,
                                      tint: style.formattingToolbarCloseIconTint, box: 30)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(CometChatStrings.composerCloseFormattingToolbar)
                    .accessibilityIdentifier("cometchat.composer.format.close")
                }
                ForEach(Array(Self.items(enabledFormats: enabledFormats).enumerated()), id: \.offset) { _, item in
                    switch item {
                    case .format(let format):
                        formatButton(format)
                    case .divider:
                        divider
                    }
                }
                if let trailingToolbarContent {
                    divider
                    trailingToolbarContent()
                }
            }
            .padding(.horizontal, 5)                  // v5 p3 (12) less the hit area's 7
            .padding(.vertical, 1)                    // v5 p2 (8) less the hit area's 7
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        // Spec §4.25 as extended (Ashfaq, 2026-10-05): the toolbar is a surface inside the
        // composer, so on the glass path it drops its fill and the container's one material
        // shows through the glyph row. Since §4.25a the border goes with it — it is the line the
        // owner saw between the input row and the toolbar. The group dividers stay. In the
        // `.singleLine` capsule (ENG-57383) the capsule draws the surface instead.
        .background(shapeChrome ? .clear : style.richTextToolbarFill)
        .overlay {
            // v5's layer border, round the whole toolbar (RTTS:15-16; RTT:207-208); dropped on
            // the glass path with the compose box's own outline (spec §4.25a).
            if !shapeChrome && style.richTextToolbarOutlineWidth > 0 {
                Rectangle().strokeBorder(style.richTextToolbarStrokeColor,
                                         lineWidth: style.richTextToolbarOutlineWidth)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(CometChatStrings.composerRichTextToolbar)
        .accessibilityIdentifier("cometchat.composer.toolbar")
    }

    /// A 1 × 24 divider in v5's `neutral400` (RTTS:34-36; RTT:118-150), with v5's 8 pt
    /// either side of the neighbouring highlights.
    private var divider: some View {
        Rectangle()
            .fill(style.richTextToolbarDividerColor)
            .frame(width: 1, height: 24)
            .padding(.horizontal, 1)
            .accessibilityHidden(true)
    }

    private func formatButton(_ format: RichTextFormat) -> some View {
        let isActive = activeFormats.contains(format)
        let isDisabled = disabledFormats.contains(format)
        return Button {
            if format == .link { onLinkClick() } else { onFormatClick(format) }
        } label: {
            ComposerGlyph(image: Self.icon(format),
                          tint: isActive ? style.richTextToolbarActiveIconTint : style.richTextToolbarIconTint,
                          box: 30)
                .background {
                    if isActive {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(style.richTextToolbarActiveIconBackgroundColor)
                    }
                }
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.3 : 1)                // v5's disabled look
        .accessibilityLabel(Self.accessibilityLabel(format))
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .accessibilityIdentifier("cometchat.composer.format.\(Self.identifier(format))")
    }

    /// v5's glyphs (`FormatType.swift:12-85`): its SF Symbols for bold, italic, underline,
    /// strikethrough and the bullet list; its assets for the rest. Drawn at their natural
    /// size — v5's `iconSize` is never read (RTTS:25).
    static func icon(_ format: RichTextFormat) -> Image {
        switch format {
        case .bold: Image(systemName: "bold")
        case .italic: Image(systemName: "italic")
        case .underline: Image(systemName: "underline")
        case .strikethrough: Image(systemName: "strikethrough")
        case .link: Image(.formatLink)
        case .orderedList: Image(.formatNumberedList)
        case .bulletList: Image(systemName: "list.bullet")
        case .blockquote: Image(.formatBlockquote)
        case .inlineCode: Image(.formatCode)
        case .codeBlock: Image(.formatCodeBlock)
        }
    }

    /// Compose's descriptions — Android's `cometchat_a11y_*` keys.
    static func accessibilityLabel(_ format: RichTextFormat) -> String {
        switch format {
        case .bold: CometChatStrings.composerA11yBold
        case .italic: CometChatStrings.composerA11yItalic
        case .underline: CometChatStrings.composerA11yUnderline
        case .strikethrough: CometChatStrings.composerA11yStrikethrough
        case .link: CometChatStrings.composerA11yLink
        case .orderedList: CometChatStrings.composerA11yNumberedList
        case .bulletList: CometChatStrings.composerA11yBulletList
        case .blockquote: CometChatStrings.composerA11yBlockquote
        case .inlineCode: CometChatStrings.composerA11yInlineCode
        case .codeBlock: CometChatStrings.composerA11yCodeBlock
        }
    }

    static func identifier(_ format: RichTextFormat) -> String {
        switch format {
        case .bold: "bold"
        case .italic: "italic"
        case .underline: "underline"
        case .strikethrough: "strikethrough"
        case .link: "link"
        case .orderedList: "orderedList"
        case .bulletList: "bulletList"
        case .blockquote: "blockquote"
        case .inlineCode: "inlineCode"
        case .codeBlock: "codeBlock"
        }
    }
}
