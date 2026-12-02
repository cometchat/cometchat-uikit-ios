import SwiftUI
import CometChatCore

// The file bubble, singular and plural (bubbles.md §4.5, B3). Behaviour is Compose's — the
// default `CometChatFilesBubble` and, with `enableMultipleAttachments` off, the legacy
// `CometChatFileBubble` (`shared/messagebubble/ui/`, ICR `:946-984` at ff3d94b42); the rules are
// Core's `FileBubbleContent`. The look is v5's — the gallery's file stack for the default
// (`GalleryFileListView` / `GalleryFileCardView`, `CometChatMultiAttachmentBubbles.swift:555-835`,
// in `CometChatMultiAttachmentBubble`'s `p1` margins, `:998-1011`) and the classic
// `CometChatFileBubble` (`File Bubble/CometChatFileBubble.swift:107-128`) for the legacy rows.
//
//   default (files)                         legacy
//   content     p1 on every side            content   232 wide
//   ├─ stack    cards 2 apart, W wide       ├─ row    glyph 32 · 8 · name / size · 8 · download 22,
//   │  ├─ card  min 56: glyph 32 at 14,     │         p2 on every side; rows 1 apart (Compose)
//   │  │        name / size 14 after it,    └─ "Download All"   4 above, 40 tall, corner 8, full
//   │  │        download 28 at trailing 14,                     width — Compose's; two or more
//   │  │        12 before it                                    files only
//   │  └─ toggle 44, "+N more" · 6 · chevron — past three cards
//   └─ caption  6 below, the text bubble
//
// W is v5's `bubbleWidth`, the media grid's: 62 % of the list's width, clamped to 210…300
// (`GalleryBubbleStyle.swift:37`).
// No transfer state is drawn: Compose's file bubbles show a static download icon and hand the
// download to the system (`DownloadManager`, ICR `:660-674`), so nothing here tracks progress.
//
// Strings: none of its own (B9). The name is the attachment's; the size line, the toggle and
// "Download All" come from Core.

// The list's `enableMultipleAttachments` and width reach the bubble through the media bubbles'
// environment values, `cometChatEnableMultipleAttachments` and `cometChatMessageListWidth`
// (`MediaBubbleFactory.swift`).

// MARK: - Environment

extension EnvironmentValues {
    /// Where a file card's tap goes when the bubble has no `onFileClick` — the connected list opens
    /// the file Compose's renderer opens (`openFileAttachment`, ICR `:519-568`). `nil`: the
    /// environment's `openURL`, with the file ``FileBubbleContent/fileToOpen(tapped:behavior:)`` names.
    @Entry public var cometChatMessageFileClick: MessageFileClickAction? = nil
    /// Where a download goes when the bubble has no download callback — the file cards, "Download All"
    /// and the audio cards. The connected list saves through Core's `MediaDownloader`
    /// (`downloadFileAttachment` / `downloadAllFileAttachments`, ICR `:583-616`).
    @Entry public var cometChatMessageDownload: MessageDownloadAction? = nil
}

/// A file card was tapped: the message and the card's index in the drawn list.
public struct MessageFileClickAction: Sendable {
    let handler: @MainActor @Sendable (ChatMessage, Int) -> Void

    public init(_ handler: @escaping @MainActor @Sendable (ChatMessage, Int) -> Void) { self.handler = handler }

    @MainActor public func callAsFunction(_ message: ChatMessage, _ index: Int) { handler(message, index) }
}

/// What a download control asks for.
public enum MessageDownloadTarget: Hashable, Sendable {
    /// One card's file, by its index in the drawn list.
    case attachment(Int)
    /// The legacy file bubble's "Download All".
    case all
}

/// A download control was tapped on a file or audio bubble.
public struct MessageDownloadAction: Sendable {
    let handler: @MainActor @Sendable (ChatMessage, MessageDownloadTarget) -> Void

    public init(_ handler: @escaping @MainActor @Sendable (ChatMessage, MessageDownloadTarget) -> Void) {
        self.handler = handler
    }

    @MainActor public func callAsFunction(_ message: ChatMessage, _ target: MessageDownloadTarget) {
        handler(message, target)
    }
}

extension View {
    /// Handles taps on the file bubbles' cards.
    public func cometChatMessageFileClick(_ action: MessageFileClickAction?) -> some View {
        environment(\.cometChatMessageFileClick, action)
    }

    /// Handles the file and audio bubbles' download controls.
    public func cometChatMessageDownload(_ action: MessageDownloadAction?) -> some View {
        environment(\.cometChatMessageDownload, action)
    }
}

// MARK: - Factory

/// File messages — one card per attachment, or Android's legacy rows (bubbles.md §4.5).
///
/// The callbacks are Compose's `CometChatFilesBubble` / `CometChatFileBubble` parameters
/// (`CometChatFilesBubble.kt:73-74`, `CometChatFileBubble.kt:93-95`), with the message. Without
/// them a tapped card opens through the environment's `openURL` — the message's single
/// attachment, whatever was tapped, as Compose's renderer opens it (ICR `:967`; android-bugs.md
/// L10) — and the download controls raise nothing: the connected list downloads through Core's
/// `MediaDownloader` with ``FileBubbleContent/download(at:now:)`` and
/// ``FileBubbleContent/downloadAll(now:)``.
public struct FileBubbleFactory: BubbleFactory {
    /// A card was tapped, with its index in the drawn list.
    public let onFileClick: (@MainActor @Sendable (ChatMessage, Int) -> Void)?
    /// A card's download icon was tapped, with its index in the drawn list.
    public let onDownloadClick: (@MainActor @Sendable (ChatMessage, Int) -> Void)?
    /// The legacy bubble's "Download All" was tapped.
    public let onDownloadAllClick: (@MainActor @Sendable (ChatMessage) -> Void)?

    public init(onFileClick: (@MainActor @Sendable (ChatMessage, Int) -> Void)? = nil,
                onDownloadClick: (@MainActor @Sendable (ChatMessage, Int) -> Void)? = nil,
                onDownloadAllClick: (@MainActor @Sendable (ChatMessage) -> Void)? = nil) {
        self.onFileClick = onFileClick
        self.onDownloadClick = onDownloadClick
        self.onDownloadAllClick = onDownloadAllClick
    }

    public var kind: MessageKind { .file }

    @MainActor public func content(_ message: ChatMessage, _ alignment: MessageAlignment) -> AnyView {
        // Bound explicitly — see AudioBubbleFactory: the pinned Xcode rejects an attributed
        // closure literal here, and the attribute cannot move to the annotation because the
        // source closures are also `@Sendable`.
        var file: (@MainActor (Int) -> Void)?
        if let f = onFileClick { file = { i in f(message, i) } }
        var download: (@MainActor (Int) -> Void)?
        if let f = onDownloadClick { download = { i in f(message, i) } }
        let all = onDownloadAllClick.map { f in { @MainActor in f(message) } }
        return AnyView(FileBubbleSwitch(message: message, alignment: alignment, onFileClick: file,
                                        onDownloadClick: download, onDownloadAllClick: all))
    }
}

/// Compose's switch on `LocalEnableMultipleAttachments` (ICR `:959`).
private struct FileBubbleSwitch: View {
    let message: ChatMessage
    let alignment: MessageAlignment
    let onFileClick: (@MainActor (Int) -> Void)?
    let onDownloadClick: (@MainActor (Int) -> Void)?
    let onDownloadAllClick: (@MainActor () -> Void)?
    @Environment(\.cometChatEnableMultipleAttachments) private var enableMultipleAttachments

    var body: some View {
        if enableMultipleAttachments {
            CometChatFilesBubble(message: message, alignment: alignment, onFileClick: onFileClick,
                                 onDownloadClick: onDownloadClick)
        } else {
            CometChatFileBubble(message: message, alignment: alignment, onFileClick: onFileClick,
                                onDownloadClick: onDownloadClick, onDownloadAllClick: onDownloadAllClick)
        }
    }
}

// MARK: - Taps

/// Where a file bubble's taps go — the callbacks when given, else Compose's renderer's defaults.
struct FileBubbleTaps {
    let content: FileBubbleContent
    let onFileClick: (@MainActor (Int) -> Void)?
    let onDownloadClick: (@MainActor (Int) -> Void)?
    let onDownloadAllClick: (@MainActor () -> Void)?

    /// Card `index` was tapped: `onFileClick(index)`, else open the file Compose opens — the
    /// single attachment, whatever was tapped (L10).
    @MainActor func fileTapped(_ index: Int, open: (URL) -> Void) {
        if let onFileClick { onFileClick(index); return }
        if let url = content.fileToOpen(tapped: index, behavior: .swiftUI)?.url { open(url) }
    }

    @MainActor func downloadTapped(_ index: Int) { onDownloadClick?(index) }
    @MainActor func downloadAllTapped() { onDownloadAllClick?() }

    /// These taps with the environment's actions behind any callback the bubble was not given.
    func fallingBack(on message: ChatMessage, fileClick: MessageFileClickAction?,
                     download: MessageDownloadAction?) -> FileBubbleTaps {
        FileBubbleTaps(content: content,
                       onFileClick: onFileClick ?? fileClick.map { action in { @MainActor index in action(message, index) } },
                       onDownloadClick: onDownloadClick
                           ?? download.map { action in { @MainActor index in action(message, .attachment(index)) } },
                       onDownloadAllClick: onDownloadAllClick ?? download.map { action in { @MainActor in action(message, .all) } })
    }
}

// MARK: - Metrics

/// v5's measurements; padding tokens named as v5 names them.
enum FileBubbleMetrics {
    /// `CometChatMultiAttachmentBubble`'s layout margins, `p1` on every side (MAB `:1006-1009`).
    static let margins: CGFloat = 4
    /// Between the stack and the caption — `sectionSpacing` (`GalleryBubbleStyle.swift:101`).
    static let sectionSpacing: CGFloat = 6
    /// Between cards — `fileCardSpacing` (`:106`).
    static let cardSpacing: CGFloat = 2
    /// A card's height — `fileCardHeight` (`:47`); a minimum here, so large text is not clipped.
    static let cardHeight: CGFloat = 56
    static let glyphSize: CGFloat = 32              // MAB `:755-756`
    static let cardInset: CGFloat = 14              // glyph leading, glyph → text, download trailing (`:753`, `:758`, `:762`)
    static let textToDownload: CGFloat = 12         // `:759`
    static let textSpacing: CGFloat = 2             // `:745`
    static let downloadControl: CGFloat = 28        // `FileDownloadControl` (`:1640-1641`)
    static let downloadGlyph: CGFloat = 20          // `:1644-1645`
    static let toggleHeight: CGFloat = 44           // `:584`
    static let toggleChevronGap: CGFloat = 6        // `:582-583`
    static let toggleChevronSize: CGFloat = 12      // `:648`

    /// v5's `bubbleWidth` — the media grid's width, shared with it: 62 % of the list, clamped to
    /// 210…300 (`GalleryBubbleStyle.swift:37`, `:53-56`; `MediaBubbleMetrics.gridWidth`).
    static func stackWidth(listWidth: CGFloat?) -> CGFloat {
        MediaBubbleMetrics.gridWidth(listWidth: listWidth)
    }

    // The classic bubble (`CometChatFileBubble.swift:42-49`, `:107-128`).
    static let legacyWidth: CGFloat = 232
    static let legacyPadding: CGFloat = 8           // p2
    static let legacySpacing: CGFloat = 8           // p2
    static let legacyDownload: CGFloat = 22
    /// Compose's multi-file rows and button (`CometChatFileBubbleStyle.kt:133-148`,
    /// `CometChatFileBubble.kt:207`) — v5's classic bubble holds one file.
    static let legacyRowSpacing: CGFloat = 1
    static let downloadAllGap: CGFloat = 4
    static let downloadAllHeight: CGFloat = 40
}

// MARK: - Default: the stack of cards

/// A file message as a stack of cards — Compose's `CometChatFilesBubble`, the default, public as
/// Compose's is. More than three cards collapse behind "Show +N more"; the caption sits under
/// them. An empty message draws nothing (`CometChatFilesBubble.kt:80`).
public struct CometChatFilesBubble: View {
    let message: ChatMessage
    let alignment: MessageAlignment
    let style: FileBubbleStyle?
    let taps: FileBubbleTaps
    let content: FileBubbleContent

    public init(message: ChatMessage, alignment: MessageAlignment, style: FileBubbleStyle? = nil,
                onFileClick: (@MainActor (Int) -> Void)? = nil,
                onDownloadClick: (@MainActor (Int) -> Void)? = nil) {
        self.message = message
        self.alignment = alignment
        self.style = style
        content = FileBubbleContent(message, enableMultipleAttachments: true)
        taps = FileBubbleTaps(content: content, onFileClick: onFileClick, onDownloadClick: onDownloadClick,
                              onDownloadAllClick: nil)
    }

    /// `remember(message.id) { mutableStateOf(false) }` (`CometChatFilesBubble.kt:82`).
    @State private var expanded = false
    @Environment(\.cometChatMessageBubbleStyle) private var bubbleStyle
    @Environment(\.cometChatMessageListWidth) private var listWidth
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.openURL) private var openURL
    @Environment(\.cometChatMessageFileClick) private var fileClick
    @Environment(\.cometChatMessageDownload) private var download

    /// The callbacks, else the environment's actions.
    private var effectiveTaps: FileBubbleTaps { taps.fallingBack(on: message, fileClick: fileClick, download: download) }

    var resolved: ResolvedFileBubbleStyle {
        ResolvedFileBubbleStyle((style ?? FileBubbleStyle()).merged(over: bubbleStyle?.fileBubbleStyle),
                                alignment: alignment, layout: .files, theme: theme, colorScheme: colorScheme,
                                dynamicTypeSize: dynamicTypeSize)
    }

    public var body: some View {
        if !content.files.isEmpty {
            let s = resolved
            let width = FileBubbleMetrics.stackWidth(listWidth: listWidth)
            VStack(alignment: .leading, spacing: FileBubbleMetrics.sectionSpacing) {
                stack(s)
                if content.caption != nil {
                    CometChatTextBubble(message: message, alignment: alignment,
                                        style: TextBubbleStyle(textColor: s.captionColor, textFont: s.captionFont))
                }
            }
            .frame(width: width)
            .padding(FileBubbleMetrics.margins)
        }
    }

    private func stack(_ s: ResolvedFileBubbleStyle) -> some View {
        let visible = content.visibleCount(expanded: expanded)
        // The toggle is the stack's last row in the corner arithmetic (MAB `:616-619`).
        let rows = visible + (content.canCollapse ? 1 : 0)
        // One file sits flat on the bubble; two or more are cards (MAB `:621-623`).
        let showsCard = content.files.count > 1
        let taps = effectiveTaps
        return VStack(spacing: FileBubbleMetrics.cardSpacing) {
            ForEach(0..<visible, id: \.self) { index in
                FileCard(attachment: content.files[index], style: s,
                         shape: FileCardShape.corners(index: index, rows: rows, style: s),
                         showsCard: showsCard, showsDownload: content.showsDownloadIcon,
                         onTap: { taps.fileTapped(index, open: { openURL($0) }) },
                         onDownload: { taps.downloadTapped(index) })
                    .accessibilityIdentifier("cometchat.message.file.card.\(index)")
            }
            if content.canCollapse {
                FileExpandToggle(expanded: expanded, hidden: content.hiddenCount, style: s,
                                 shape: FileCardShape.corners(index: rows - 1, rows: rows, style: s)) {
                    expanded.toggle()
                }
            }
        }
    }
}

/// v5's connected-stack corners (MAB `:660-675`): a lone row fully rounded large; the first row
/// large on top and square below; the last large below and square on top; a middle row small all
/// round.
enum FileCardShape {
    static func corners(index: Int, rows: Int, style s: ResolvedFileBubbleStyle) -> UnevenRoundedRectangle {
        let large = s.cardCornerLarge, small = s.cardCornerSmall
        if rows == 1 { return UnevenRoundedRectangle(cornerRadii: .init(topLeading: large, bottomLeading: large,
                                                                         bottomTrailing: large, topTrailing: large)) }
        if index == 0 { return UnevenRoundedRectangle(cornerRadii: .init(topLeading: large, topTrailing: large)) }
        if index == rows - 1 { return UnevenRoundedRectangle(cornerRadii: .init(bottomLeading: large, bottomTrailing: large)) }
        return UnevenRoundedRectangle(cornerRadii: .init(topLeading: small, bottomLeading: small,
                                                         bottomTrailing: small, topTrailing: small))
    }
}

/// One file — v5's `GalleryFileCardView` with Compose's `FileCard` content (`CometChatFilesBubble.kt:137-215`).
private struct FileCard: View {
    let attachment: ChatAttachment
    let style: ResolvedFileBubbleStyle
    let shape: UnevenRoundedRectangle
    let showsCard: Bool
    let showsDownload: Bool
    let onTap: () -> Void
    let onDownload: () -> Void

    var body: some View {
        let type = FileType(mimeType: attachment.mimeType, fileUrl: attachment.url?.absoluteString)
        HStack(spacing: 0) {
            FileTypeGlyph(type: type)
                .frame(width: FileBubbleMetrics.glyphSize, height: FileBubbleMetrics.glyphSize)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(CometChatStrings.fileTypeAccessibility(type.androidName))
                .padding(.leading, FileBubbleMetrics.cardInset)
            VStack(alignment: .leading, spacing: FileBubbleMetrics.textSpacing) {
                Text(attachment.fileName)
                    .font(style.nameFont)
                    .foregroundStyle(style.nameColor)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(FileBubbleContent.subtitle(size: attachment.size, fileName: attachment.fileName))
                    .font(style.metaFont)
                    .foregroundStyle(style.metaColor)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, FileBubbleMetrics.cardInset)
            .padding(.trailing, FileBubbleMetrics.textToDownload)
            // v5 hides the control but keeps its constraints, so the text never takes its room
            // (MAB `:759`, `:1684`).
            FileDownloadButton(tint: style.downloadTint, box: FileBubbleMetrics.downloadControl,
                               glyph: FileBubbleMetrics.downloadGlyph, action: onDownload)
                .opacity(showsDownload ? 1 : 0)
                .disabled(!showsDownload)
                .accessibilityHidden(!showsDownload)
                .padding(.trailing, FileBubbleMetrics.cardInset)
        }
        .frame(minHeight: FileBubbleMetrics.cardHeight)
        .background(showsCard ? style.cardBackground : .clear, in: shape)
        .contentShape(shape)
        .onTapGesture(perform: onTap)
        .accessibilityAddTraits(.isButton)
    }
}

/// The download control — v5's `arrow.down.to.line` in its box (MAB `:1626-1646`), Compose's
/// "Download file" label. The audio cards draw it too, with their own label (message-list/bubble-audio).
struct FileDownloadButton: View {
    let tint: Color
    let box: CGFloat
    let glyph: CGFloat
    var label: String = CometChatStrings.downloadFileAccessibility
    var identifier = "cometchat.message.file.download"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "arrow.down.to.line")
                .resizable()
                .scaledToFit()
                .frame(width: glyph, height: glyph)
                .foregroundStyle(tint)
                .frame(width: box, height: box)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }
}

/// "Show +N more" / "Show less" — Compose's `FileExpandToggle` (`CometChatFilesBubble.kt:217-252`)
/// in v5's expand button (MAB `:575-587`, `:639-657`): a 44 pt row like a card, the text centred
/// with the chevron after it. The audio stack draws it too, in its own colours
/// (message-list/bubble-audio).
struct FileExpandToggle: View {
    let expanded: Bool
    let hidden: Int
    let color: Color
    let font: Font
    let background: Color
    let shape: UnevenRoundedRectangle
    var identifier = "cometchat.message.file.toggle"
    let action: () -> Void

    init(expanded: Bool, hidden: Int, style: ResolvedFileBubbleStyle, shape: UnevenRoundedRectangle,
         action: @escaping () -> Void) {
        self.init(expanded: expanded, hidden: hidden, color: style.expandColor, font: style.expandFont,
                  background: style.cardBackground, shape: shape, action: action)
    }

    init(expanded: Bool, hidden: Int, color: Color, font: Font, background: Color, shape: UnevenRoundedRectangle,
         identifier: String = "cometchat.message.file.toggle", action: @escaping () -> Void) {
        self.expanded = expanded; self.hidden = hidden; self.color = color; self.font = font
        self.background = background; self.shape = shape; self.identifier = identifier; self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: FileBubbleMetrics.toggleChevronGap) {
                Text(expanded ? CometChatStrings.fileListShowLess : CometChatStrings.fileListShowMore(hidden))
                    .font(font)
                    .lineLimit(1)
                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                    .font(.system(size: FileBubbleMetrics.toggleChevronSize, weight: .semibold))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, minHeight: FileBubbleMetrics.toggleHeight)
            .background(background, in: shape)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }
}

// MARK: - Legacy: Android's single-attachment bubble

/// A file message as Android's legacy bubble — Compose's `CometChatFileBubble`, drawn when the
/// list's `enableMultipleAttachments` is off (B3): a row per file from the metadata list or the
/// single attachment, never the SDK's list; "Download All" under two or more; no caption (L139).
/// Public as Compose's is.
public struct CometChatFileBubble: View {
    let message: ChatMessage
    let alignment: MessageAlignment
    let style: FileBubbleStyle?
    let taps: FileBubbleTaps
    let content: FileBubbleContent

    public init(message: ChatMessage, alignment: MessageAlignment, style: FileBubbleStyle? = nil,
                onFileClick: (@MainActor (Int) -> Void)? = nil,
                onDownloadClick: (@MainActor (Int) -> Void)? = nil,
                onDownloadAllClick: (@MainActor () -> Void)? = nil) {
        self.message = message
        self.alignment = alignment
        self.style = style
        content = FileBubbleContent(message, enableMultipleAttachments: false)
        taps = FileBubbleTaps(content: content, onFileClick: onFileClick, onDownloadClick: onDownloadClick,
                              onDownloadAllClick: onDownloadAllClick)
    }

    @Environment(\.cometChatMessageBubbleStyle) private var bubbleStyle
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.openURL) private var openURL
    @Environment(\.cometChatMessageFileClick) private var fileClick
    @Environment(\.cometChatMessageDownload) private var download

    var resolved: ResolvedFileBubbleStyle {
        ResolvedFileBubbleStyle((style ?? FileBubbleStyle()).merged(over: bubbleStyle?.fileBubbleStyle),
                                alignment: alignment, layout: .legacy, theme: theme, colorScheme: colorScheme,
                                dynamicTypeSize: dynamicTypeSize)
    }

    public var body: some View {
        let s = resolved
        let taps = self.taps.fallingBack(on: message, fileClick: fileClick, download: download)
        VStack(spacing: 0) {
            if content.files.isEmpty {
                // No attachment: "Unknown file", 0 B, no download, an inert tap (`:147-160`).
                LegacyFileRow(name: CometChatStrings.fileUnknownName, size: 0, mimeType: nil, url: nil, style: s,
                              showsDownload: false, onTap: {}, onDownload: {})
            } else {
                VStack(spacing: FileBubbleMetrics.legacyRowSpacing) {
                    ForEach(Array(content.files.enumerated()), id: \.offset) { index, file in
                        LegacyFileRow(name: file.fileName, size: file.size, mimeType: file.mimeType,
                                      url: file.url?.absoluteString, style: s, showsDownload: content.showsDownloadIcon,
                                      onTap: { taps.fileTapped(index, open: { openURL($0) }) },
                                      onDownload: { taps.downloadTapped(index) })
                            .accessibilityIdentifier("cometchat.message.file.card.\(index)")
                    }
                }
                if content.showsDownloadAll {
                    Button(action: taps.downloadAllTapped) {
                        Text(CometChatStrings.fileDownloadAll)
                            .font(s.downloadAllFont)
                            .foregroundStyle(s.downloadAllTextColor)
                            .frame(maxWidth: .infinity, minHeight: FileBubbleMetrics.downloadAllHeight)
                            .background(s.downloadAllBackground, in: RoundedRectangle(cornerRadius: theme.shapes.small))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, FileBubbleMetrics.downloadAllGap)
                    .accessibilityIdentifier("cometchat.message.file.downloadAll")
                }
            }
        }
        .frame(width: FileBubbleMetrics.legacyWidth)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(CometChatStrings.fileMessageAccessibility(fileCount: content.files.count))
    }
}

/// One legacy row — v5's classic `CometChatFileBubble` (`:107-128`) with Compose's
/// `SingleFileItem` content (`CometChatFileBubble.kt:230-323`).
private struct LegacyFileRow: View {
    let name: String
    let size: Int
    let mimeType: String?
    let url: String?
    let style: ResolvedFileBubbleStyle
    let showsDownload: Bool
    let onTap: () -> Void
    let onDownload: () -> Void

    var body: some View {
        let type = FileType(mimeType: mimeType, fileUrl: url)
        HStack(spacing: FileBubbleMetrics.legacySpacing) {
            FileTypeGlyph(type: type)
                .frame(width: FileBubbleMetrics.glyphSize, height: FileBubbleMetrics.glyphSize)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(CometChatStrings.fileTypeAccessibility(type.androidName))
            VStack(alignment: .leading, spacing: 0) {
                Text(name)
                    .font(style.nameFont)
                    .foregroundStyle(style.nameColor)
                    .lineLimit(1)
                Text(FileBubbleContent.subtitle(size: size, fileName: name))
                    .font(style.metaFont)
                    .foregroundStyle(style.metaColor)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if showsDownload {
                FileDownloadButton(tint: style.downloadTint, box: FileBubbleMetrics.legacyDownload,
                                   glyph: FileBubbleMetrics.legacyDownload, action: onDownload)
            }
        }
        .padding(FileBubbleMetrics.legacyPadding)
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .accessibilityAddTraits(.isButton)
    }
}
