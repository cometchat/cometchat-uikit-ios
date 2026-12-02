import SwiftUI
import UIKit

// The reply preview — Compose's `DefaultReplyPreview` (`DefaultReplyPreview.kt:57-219`,
// public there, so public here — surface.md §2.1) with v5's look: the compact composer's
// `CometChatMessagePreview` (`CometChatCompactMessageComposer.swift:3357-3387`;
// `Message Preview/CometChatMessagePreview.swift:84-193`).
//
// The text is not built here. Core's `ComposerMapper.replyPreview(for:formatters:)` ports
// the Compose function's content rules (CometChatCore.md §4.1) and hands this view a
// `ComposerMessagePreview`: the sender's name ("You" for your own message) and the text
// as formatted runs, which ``ComposerPreviewText`` styles.

/// The preview shown above the input while replying (states 7, 8).
///
/// v5's anatomy: a 4 pt accent down the leading edge, the sender's name, then one line of
/// text — after v5's type glyph where the message's type has one (android-bugs D-21;
/// appearance spec 12.15) — and the close button at the top trailing corner. Colours, fonts,
/// corner, stroke and icons are Compose's eleven `messagePreview…` style properties; the
/// glyph is tinted `messagePreviewTypeIconTint`.
public struct DefaultReplyPreview: View {
    let message: ComposerMessagePreview
    let style: ResolvedComposerStyle
    let onClose: () -> Void

    /// Creates the reply preview.
    ///
    /// - Parameters:
    ///   - message: The sender's name and text to show, from Core's
    ///     `ComposerMapper.replyPreview(for:formatters:)`.
    ///   - onClose: The close button; the composer drops the reply and keeps the input.
    public init(message: ComposerMessagePreview, style: ResolvedComposerStyle, onClose: @escaping () -> Void = {}) {
        self.message = message
        self.style = style
        self.onClose = onClose
    }

    /// v5's accent width (`CometChatMessagePreview.swift:34`).
    static let accentWidth: CGFloat = 4
    /// v5's close glyph (`CometChatMessagePreview.swift:107`).
    static let closeIconSize: CGFloat = 15
    /// v5's type glyph (`CometChatMessagePreview.swift:43`).
    @ScaledMetric(relativeTo: .body) private var mediaIconSize: CGFloat = 12

    /// Inside a `.singleLine` card (ENG-57383): the card draws the surface and the margins.
    @Environment(\.composerShapeChrome) private var shapeChrome

    /// The accent, the sender's name, one line of text and the close button.
    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: style.messagePreviewCornerRadius)
        HStack(alignment: .top, spacing: 0) {
            // Compose: `messagePreviewSeparatorColor` (DefaultReplyPreview.kt:168-176);
            // v5: the full-height accent view.
            Rectangle()
                .fill(style.messagePreviewSeparatorColor)
                .frame(width: Self.accentWidth)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {                    // v5: p1
                Text(message.title)
                    .font(style.messagePreviewTitleTextStyle)
                    .foregroundStyle(style.messagePreviewTitleTextColor)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .accessibilityIdentifier("cometchat.composer.replyPreview.title")
                HStack(spacing: 4) {                                     // v5: s1
                    if let glyph = message.typeGlyph {
                        ComposerButtonGlyph(image: glyph.previewImage, tint: style.messagePreviewTypeIconTint,
                                            box: mediaIconSize, mode: .aspectFit,
                                            uiImage: glyph.glyphSymbolName.flatMap { UIImage(systemName: $0) })
                            .accessibilityHidden(true)
                            .accessibilityIdentifier("cometchat.composer.replyPreview.mediaIcon")
                    }
                    Text(ComposerPreviewText.styled(message.text, font: style.messagePreviewSubtitleTextStyle))
                        .font(style.messagePreviewSubtitleTextStyle)
                        .foregroundStyle(style.messagePreviewSubtitleTextColor)
                        .lineLimit(1)                                    // DefaultReplyPreview.kt:197
                        .truncationMode(.tail)
                        .accessibilityLabel(Self.accessibilityText(message))
                        .accessibilityIdentifier("cometchat.composer.replyPreview.text")
                }
            }
            .padding(8)                                                  // v5: p2
            // v5: the text stops p1 before the close glyph.
            .padding(.trailing, Self.closeIconSize + 4)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // The accent has no height of its own: without this it takes all it is offered.
        .fixedSize(horizontal: false, vertical: true)
        .overlay(alignment: .topTrailing) {
            ComposerPreviewCloseButton(icon: style.messagePreviewCloseIcon,
                                       tint: style.messagePreviewCloseIconTint,
                                       iconSize: Self.closeIconSize,
                                       label: CometChatStrings.composerCloseReplyPreview,
                                       identifier: "cometchat.composer.replyPreview.close",
                                       action: onClose)
        }
        .background(shapeChrome ? .clear : style.replyPreviewFill)                     // glass: cleared (spec §4.25)
        .clipShape(shape)
        .overlay {
            if !shapeChrome && style.messagePreviewStrokeWidth > 0 {                     // DefaultReplyPreview.kt:155
                shape.strokeBorder(style.messagePreviewStrokeColor, lineWidth: style.messagePreviewStrokeWidth)
            }
        }
        .padding(shapeChrome ? EdgeInsets() : ComposerPreviewText.margins)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(CometChatStrings.composerReplyPreview)
        .accessibilityIdentifier("cometchat.composer.replyPreview")
    }
}

extension DefaultReplyPreview {
    /// What VoiceOver reads for the text: the glyph is hidden from it, so a media reply
    /// names its kind first — "Video, clip.mp4". The other glyphs repeat what the text says
    /// ("Poll", "This message was deleted", the link itself), so they add nothing.
    static func accessibilityText(_ message: ComposerMessagePreview) -> Text {
        let text = String(message.text.characters)
        guard let kind = message.mediaKind, text != kind.accessibilityName else { return Text(verbatim: text) }
        return Text(verbatim: "\(kind.accessibilityName), \(text)")
    }
}

extension ComposerMessagePreview.MediaKind {
    /// The kind's name, as the mapper's fallback labels name it.
    var accessibilityName: String {
        switch self {
        case .image: CometChatStrings.messageImage
        case .video: CometChatStrings.messageVideo
        case .audio: CometChatStrings.messageAudio
        case .file: CometChatStrings.messageDocument
        }
    }

    /// v5's glyph per media type (`CometChatMessagePreview.swift:162-169`).
    var previewSymbolName: String {
        switch self {
        case .image: "photo"
        case .video: "video"
        case .audio: "mic.fill"
        case .file: "doc.fill"
        }
    }
}

extension ComposerMessagePreview.TypeGlyph {
    /// v5's glyph (`CometChatMessagePreview.swift:160-192`): SF Symbols for the media kinds,
    /// a link and a meeting; v5's assets for the rest.
    /// Drawn by ``ComposerButtonGlyph`` in `.aspectFit`: the whole image, a symbol's padding
    /// included, fitted to the 12-pt box as v5's `UIImageView` fits it — a resizable SwiftUI
    /// symbol scales its glyph alone and draws it larger (P3 render test).
    /// The SF Symbol's name, for the symbol glyphs.
    var glyphSymbolName: String? {
        switch self {
        case .image: ComposerMessagePreview.MediaKind.image.previewSymbolName
        case .video: ComposerMessagePreview.MediaKind.video.previewSymbolName
        case .audio: ComposerMessagePreview.MediaKind.audio.previewSymbolName
        case .file, .meeting: ComposerMessagePreview.MediaKind.file.previewSymbolName
        case .link: "link"
        default: nil
        }
    }

    var previewImage: Image {
        switch self {
        case .image: Image(systemName: ComposerMessagePreview.MediaKind.image.previewSymbolName)
        case .video: Image(systemName: ComposerMessagePreview.MediaKind.video.previewSymbolName)
        case .audio: Image(systemName: ComposerMessagePreview.MediaKind.audio.previewSymbolName)
        case .file, .meeting: Image(systemName: ComposerMessagePreview.MediaKind.file.previewSymbolName)
        case .link: Image(systemName: "link")
        case .sticker: Image(CometChatAsset.stickerFilled)
        case .poll: Image(CometChatAsset.poll)
        case .collaborativeWhiteboard: Image(CometChatAsset.collaborativeWhiteboard)
        case .collaborativeDocument: Image(CometChatAsset.collaborativeDocument)
        case .deleted: Image(CometChatAsset.messageDeleted)
        }
    }
}

/// The close button both previews share: v5's glyph at the top trailing corner, 8 pt in
/// (`CometChatMessagePreview.swift:110-113`), inside a 44 pt tap target that extends
/// towards the text — an overlay, so the target does not narrow the text.
struct ComposerPreviewCloseButton: View {
    let icon: Image
    let tint: Color
    let iconSize: CGFloat
    let label: String
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ComposerButtonGlyph(image: icon, tint: tint, box: iconSize)
                .padding([.top, .trailing], 8)                           // v5: p2 from the corner
                .frame(width: 44, height: 44, alignment: .topTrailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }
}

/// A glyph as v5's plain `UIButton()` draws its image in a `box` × `box` button (MPV:73-77;
/// CMP:105-107): at its natural size — a symbol at 17 pt — while it fits, else stretched to
/// fill the box. So the edit preview's 20-pt close shows `xmark` at its own size and the reply
/// preview's 15-pt one squeezed to 15 × 15, as in v5 (spec 12.7, 12.16; P3 render test).
///
/// `.aspectFit` is v5's aspect-fit `UIImageView` instead (CMP:40-46): the whole image — a
/// symbol's padding included — scaled to fit the box, up or down.
struct ComposerButtonGlyph: View {
    enum Mode { case button, aspectFit }

    let image: Image
    let tint: Color
    let box: CGFloat
    var mode: Mode = .button
    /// The symbol's weight — v5 configures some (the tile's bold ✕).
    var weight: Font.Weight = .regular
    /// The image as UIKit holds it, when known — a symbol's `UIImage`. Its size is the natural
    /// size (measured otherwise); and in `.aspectFit` its alignment insets shrink the box as
    /// Auto Layout shrinks an image view pinned to `box` (v5 pins its glyph views): a symbol with
    /// negative insets gets a shorter frame — `play.fill` in 12 is 12 × 7.67 — and draws smaller.
    var uiImage: UIImage? = nil
    @State private var measured: CGSize?

    var body: some View {
        let natural = uiImage?.size ?? measured
        let insets = mode == .aspectFit ? (uiImage?.alignmentRectInsets ?? .zero) : .zero
        let fitBox = CGSize(width: box + insets.left + insets.right, height: box + insets.top + insets.bottom)
        let scale: CGSize = {
            guard let n = natural, n.width > 0, n.height > 0 else { return CGSize(width: 1, height: 1) }
            switch mode {
            case .aspectFit:
                let k = min(fitBox.width / n.width, fitBox.height / n.height)
                return CGSize(width: k, height: k)
            case .button:
                guard n.width > box + 0.01 || n.height > box + 0.01 else { return CGSize(width: 1, height: 1) }
                return CGSize(width: box / n.width, height: box / n.height)
            }
        }()
        image
            .font(.system(size: 17, weight: weight))
            .foregroundStyle(tint)
            .fixedSize()
            .onGeometryChange(for: CGSize.self, of: { $0.size }, action: { measured = $0 })
            .scaleEffect(x: scale.width, y: scale.height)
            .frame(width: box, height: box)
    }
}

/// How the previews style the mapper's runs.
///
/// The mapper marks runs, it does not style them (Core has no fonts or colours):
/// ``RichTextFormatsAttribute`` carries the markdown Compose keeps in a preview — bold,
/// italic, underline, strikethrough (`buildReplyPreviewAnnotatedString`) — and a
/// formatter's own runs (a link, a mention) ride along. The formats become the preview
/// font's bold / italic and SwiftUI's line styles; a link keeps SwiftUI's link rendering.
/// Mention runs are styled by the mentions formatter's composer style, which arrives with
/// `composer/mentions`; until then they render as the surrounding text.
enum ComposerPreviewText {

    /// Both previews' outer margins — v5's `messagePreview` stack: 8 top, 4 at the sides,
    /// none below (`CometChatCompactMessageComposer.swift:101-112`).
    static let margins = EdgeInsets(top: 8, leading: 4, bottom: 0, trailing: 4)

    static func styled(_ text: AttributedString, font: Font) -> AttributedString {
        var out = text
        for run in text.runs {
            guard let formats = run[RichTextFormatsAttribute.self], !formats.isEmpty else { continue }
            if formats.contains(.bold) || formats.contains(.italic) {
                var runFont = font
                if formats.contains(.bold) { runFont = runFont.bold() }
                if formats.contains(.italic) { runFont = runFont.italic() }
                out[run.range].font = runFont
            }
            if formats.contains(.underline) { out[run.range].underlineStyle = .single }
            if formats.contains(.strikethrough) { out[run.range].strikethroughStyle = .single }
        }
        return out
    }
}

// MARK: - Previews

#Preview("Reply preview") {
    let style = ResolvedComposerStyle(.init(), theme: CometChatTheme(), colorScheme: .light, renderPath: .fallback)
    VStack(spacing: 0) {
        DefaultReplyPreview(message: .sampleReply, style: style)
        DefaultReplyPreview(message: .sampleMediaReply, style: style)
    }
    .padding()
}
