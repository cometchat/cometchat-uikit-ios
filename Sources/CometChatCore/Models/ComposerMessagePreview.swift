import Foundation

/// What the composer's edit or reply preview shows — the value the Core mapper builds from
/// the SDK message (`ComposerMapper.replyPreview` / `editPreview`, CometChatCore.md §4.1),
/// so the pure layer renders it without the SDK.
///
/// It carries semantic values only: the text's formats are ``RichTextFormatsAttribute``
/// runs (and the mention attributes), which each toolkit styles; nothing here is a colour
/// or a font.
public struct ComposerMessagePreview: Equatable, Sendable {

    /// The kind of media the previewed message carries.
    public enum MediaKind: CaseIterable, Hashable, Sendable {
        /// An image message.
        case image
        /// A video message.
        case video
        /// An audio message.
        case audio
        /// A file message.
        case file
    }

    /// What the glyph before a reply's text shows — v5's `CometChatMessagePreview`
    /// (`CometChatMessagePreview.swift:160-192`, origin/master-v5; appearance spec 12.15). The
    /// toolkits draw it; this names it.
    public enum TypeGlyph: CaseIterable, Hashable, Sendable {
        /// An image, video, audio or file message.
        case image, video, audio, file
        /// A text message that contains a link.
        case link
        /// A sticker, poll, collaborative whiteboard or document, or meeting message.
        case sticker, poll, collaborativeWhiteboard, collaborativeDocument, meeting
        /// A deleted message, of any type.
        case deleted

        /// A media kind's glyph.
        public init(_ kind: MediaKind) {
            switch kind {
            case .image: self = .image
            case .video: self = .video
            case .audio: self = .audio
            case .file: self = .file
            }
        }
    }

    /// The preview's title — the reply's sender name ("You" for your own message), or the
    /// edit preview's title.
    public let title: String
    /// The message's text, reduced to one preview line, as formatted runs.
    public let text: AttributedString
    /// The media kind, for a media message; `nil` otherwise.
    public let mediaKind: MediaKind?
    /// The glyph before the text, when the message's type has one — `mediaKind`'s unless
    /// given.
    public let typeGlyph: TypeGlyph?

    /// A preview with `title` over `text`; `mediaKind` only for a media message. `typeGlyph`
    /// defaults to `mediaKind`'s glyph.
    public init(title: String, text: AttributedString, mediaKind: MediaKind? = nil, typeGlyph: TypeGlyph? = nil) {
        self.title = title
        self.text = text
        self.mediaKind = mediaKind
        self.typeGlyph = typeGlyph ?? mediaKind.map(TypeGlyph.init)
    }
}
