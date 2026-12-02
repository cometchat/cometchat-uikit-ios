import SwiftUI

// The edit preview — Compose's `DefaultEditPreview` (`DefaultEditPreview.kt:49-161`,
// public there, so public here — surface.md §2.1) with v5's look: the compact composer's
// `MessagePreviewView` (`CometChatCompactMessageComposer.swift:3389-3447`;
// `Message Composer/MessgaePreviewView.swift:54-98`).
//
// The text is not built here: Core's `ComposerMapper.editPreview(for:formatters:)` ports
// the Compose function (CometChatCore.md §4.1) and hands this view a
// `ComposerMessagePreview` — the title ("Edit") and the message's text, or a media
// message's attachment summary, as formatted runs.

/// The preview shown above the input while editing (state 6).
///
/// v5's anatomy: the title, the text beneath it — up to two lines, as v5 (android-bugs
/// D-20) — and the close button at the top trailing corner; no accent and no media glyph.
/// As in Compose, an empty text shows the title alone (`DefaultEditPreview.kt:133`).
/// Colours, fonts, corner, stroke and icons are Compose's ten `editPreview…` style
/// properties. The edit preview has no hide flag in Compose, so none here.
public struct DefaultEditPreview: View {
    let message: ComposerMessagePreview
    let style: ResolvedComposerStyle
    let onClose: () -> Void

    /// Creates the edit preview.
    ///
    /// - Parameters:
    ///   - message: The title and text to show, from Core's `ComposerMapper.editPreview(for:formatters:)`.
    ///   - onClose: The close button; the composer leaves edit mode and clears the input.
    public init(message: ComposerMessagePreview, style: ResolvedComposerStyle, onClose: @escaping () -> Void = {}) {
        self.message = message
        self.style = style
        self.onClose = onClose
    }

    /// v5's close glyph (`MessgaePreviewView.swift:77`).
    static let closeIconSize: CGFloat = 20
    /// v5's `subtitleLabel.numberOfLines` (`MessgaePreviewView.swift:87`); Compose: 1.
    static let textLineLimit = 2

    /// Inside a `.singleLine` card (ENG-57383): the card draws the surface and the margins.
    @Environment(\.composerShapeChrome) private var shapeChrome

    /// The title, the text beneath it and the close button, in the edit preview's box.
    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: style.editPreviewCornerRadius)
        VStack(alignment: .leading, spacing: 4) {                        // v5: p1
            Text(message.title)
                .font(style.editPreviewTitleTextStyle)
                .foregroundStyle(style.editPreviewTitleTextColor)
                .lineLimit(1)
                .accessibilityIdentifier("cometchat.composer.editPreview.title")
            if !message.text.characters.isEmpty {
                Text(ComposerPreviewText.styled(message.text, font: style.editPreviewMessageTextStyle))
                    .font(style.editPreviewMessageTextStyle)
                    .foregroundStyle(style.editPreviewMessageTextColor)
                    .lineLimit(Self.textLineLimit)
                    .truncationMode(.tail)
                    .accessibilityIdentifier("cometchat.composer.editPreview.text")
            }
        }
        .padding(8)                                                      // v5: p2
        .padding(.trailing, Self.closeIconSize)                          // v5: the text ends at the glyph
        // A title-only preview is shorter than the close button's 44 pt target.
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
        .overlay(alignment: .topTrailing) {
            ComposerPreviewCloseButton(icon: style.editPreviewCloseIcon,
                                       tint: style.editPreviewCloseIconTint,
                                       iconSize: Self.closeIconSize,
                                       label: CometChatStrings.composerCloseEditPreview,
                                       identifier: "cometchat.composer.editPreview.close",
                                       action: onClose)
        }
        .background(shapeChrome ? .clear : style.editPreviewFill)                      // glass: cleared (spec §4.25)
        .clipShape(shape)
        .overlay {
            if !shapeChrome && style.editPreviewStrokeWidth > 0 {                        // DefaultEditPreview.kt:110
                shape.strokeBorder(style.editPreviewStrokeColor, lineWidth: style.editPreviewStrokeWidth)
            }
        }
        .padding(shapeChrome ? EdgeInsets() : ComposerPreviewText.margins)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(CometChatStrings.composerEditPreview)
        .accessibilityIdentifier("cometchat.composer.editPreview")
    }
}

// MARK: - Previews

#Preview("Edit preview") {
    let style = ResolvedComposerStyle(.init(), theme: CometChatTheme(), colorScheme: .light, renderPath: .fallback)
    VStack(spacing: 0) {
        DefaultEditPreview(message: .sampleEdit, style: style)
        DefaultEditPreview(message: ComposerMessagePreview(title: "Edit", text: AttributedString("")), style: style)
    }
    .padding()
}
