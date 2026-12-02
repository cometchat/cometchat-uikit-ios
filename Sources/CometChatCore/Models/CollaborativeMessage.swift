import Foundation

// The collaborative document / whiteboard message's reading (bubbles.md §4.12). A collaborative
// message is `custom/extension_document` or `custom/extension_whiteboard`; the extension injects its
// link into the metadata under `@injected.extensions.document.document_url` /
// `@injected.extensions.whiteboard.board_url`, and `customData` may carry a title, subtitle, button
// text, a type and a fallback URL. Behaviour is Compose's `extractCollaborativeData` /
// `extractExtensionData` (`CometChatCollaborativeBubble.kt:363-481`) with its localisation pass
// (`:304-355`), and, for the UIKit side, Kotlin's identical reading with localised defaults
// (`collaborativebubble/CometChatCollaborativeBubble.kt:271-389`). Pure values: the mapper builds the
// strings (B9) and the bubble reads the type and URL, so both toolkits read one decision.

/// Compose's two collaborative types (`CometChatCollaborativeBubble.kt:48-51`).
public enum CollaborativeType: CaseIterable, Hashable, Sendable {
    case document, whiteboard

    /// `type.name.lowercase()` — the English word Compose puts in its spoken description, in every
    /// locale (`CometChatCollaborativeBubble.kt:153`; android-bugs.md L170).
    public var composeName: String {
        switch self {
        case .document: "document"
        case .whiteboard: "whiteboard"
        }
    }
}

/// The collaborative extension's entries in a message's metadata — `metadata.@injected.extensions`'
/// `whiteboard` and `document` values, handed over by the mapper as they are (any JSON value), so the
/// reading below can follow Android's to the letter. `nil` on ``ChatMessage/collaborativeExtensions``
/// when the metadata has no `@injected` object holding an `extensions` object — every case in which
/// Android's `extractExtensionData` returns `null` before it looks at either entry (`:453-458`).
public struct CollaborativeExtensions: Hashable, Sendable {
    /// `extensions.whiteboard`; `nil` when absent.
    public let whiteboard: SuggestionItem.DataValue?
    /// `extensions.document`; `nil` when absent.
    public let document: SuggestionItem.DataValue?

    public init(whiteboard: SuggestionItem.DataValue? = nil, document: SuggestionItem.DataValue? = nil) {
        self.whiteboard = whiteboard
        self.document = document
    }
}

/// What a collaborative bubble shows — Android's private `CollaborativeData` (`:286-292`).
public struct CollaborativeContent: Hashable, Sendable {
    public let title: String
    public let subtitle: String
    public let buttonText: String
    public let type: CollaborativeType
    /// The link Open raises — `""` when the message carries none.
    public let url: String

    public init(title: String, subtitle: String, buttonText: String, type: CollaborativeType, url: String) {
        self.title = title
        self.subtitle = subtitle
        self.buttonText = buttonText
        self.type = type
        self.url = url
    }
}

/// How both Android toolkits read a collaborative message.
public enum CollaborativeMessage {
    /// The extension entries' keys and their URL keys (`CometChatCollaborativeBubble.kt:461-473`;
    /// Kotlin `:64-67`).
    public static let whiteboardExtension = "whiteboard"
    public static let documentExtension = "document"
    public static let boardURLKey = "board_url"
    public static let documentURLKey = "document_url"
    /// `customData`'s keys (`:385-407`).
    public static let titleKey = "title"
    public static let subtitleKey = "subtitle"
    public static let buttonTextKey = "button_text"
    public static let urlKey = "url"
    public static let typeKey = "type"

    /// Compose's hardcoded English defaults (`CometChatCollaborativeBubble.kt:366-368`, `:419-427`) —
    /// what it compares the message's text against before localising (`:330-346`; L19, L171).
    public static let composeDocumentTitle = "Collaborative Document"
    public static let composeWhiteboardTitle = "Collaborative Whiteboard"
    public static let composeDocumentSubtitle = "Open document to edit content together"
    public static let composeWhiteboardSubtitle = "Open whiteboard to edit content together"
    public static let composeDocumentButton = "Open Document"
    public static let composeWhiteboardButton = "Open Whiteboard"

    /// Compose's `extractCollaborativeData` (`:363-441`), with its English defaults — the raw reading
    /// before the SwiftUI mapper localises it (``composeContent(kind:custom:extensions:)``).
    ///
    /// 1. The metadata's extension link (``extensionLink(_:)``) sets the URL and the type.
    /// 2. `customData`'s `title`, `subtitle` and `button_text` replace the defaults whenever the key
    ///    is there — read with `optString`, so JSON null is `"null"` (android-bugs.md L172).
    /// 3. With no URL yet, `optString("url", optString("board_url", optString("document_url", "")))`:
    ///    a `url` key wins whatever it holds, even empty (L173).
    /// 4. A `customData.type` or a message type containing "whiteboard" (any case) makes it a
    ///    whiteboard; nothing makes it a document again.
    /// 5. A whiteboard still carrying a document default takes the whiteboard one — including a
    ///    `customData` text that happened to equal it (L171).
    public static func extract(kind: MessageKind, custom: CustomPayload?,
                               extensions: CollaborativeExtensions?) -> CollaborativeContent {
        read(kind: kind, custom: custom, extensions: extensions,
             defaults: (composeDocumentTitle, composeDocumentSubtitle, composeDocumentButton),
             whiteboard: (composeWhiteboardTitle, composeWhiteboardSubtitle, composeWhiteboardButton))
    }

    /// The SwiftUI mapper's content — Compose's `extractCollaborativeDataWithLocalizedDefaults`
    /// (`:304-355`): a text equal to **either** type's English default is replaced by this type's
    /// localised default; any other text is shown as it is. So a document whose `customData.title` is
    /// "Collaborative Whiteboard" reads "Collaborative Document" (android-bugs.md L19, L171).
    public static func composeContent(kind: MessageKind, custom: CustomPayload?,
                                      extensions: CollaborativeExtensions?) -> CollaborativeContent {
        let raw = extract(kind: kind, custom: custom, extensions: extensions)
        let local = localizedDefaults(raw.type)
        let title = [composeDocumentTitle, composeWhiteboardTitle].contains(raw.title) ? local.title : raw.title
        let subtitle = [composeDocumentSubtitle, composeWhiteboardSubtitle].contains(raw.subtitle)
            ? local.subtitle : raw.subtitle
        let button = [composeDocumentButton, composeWhiteboardButton].contains(raw.buttonText)
            ? local.button : raw.buttonText
        return CollaborativeContent(title: title, subtitle: subtitle, buttonText: button, type: raw.type, url: raw.url)
    }

    /// The UIKit mapper's content — Kotlin's `extractCollaborativeData` (`collaborativebubble/
    /// CometChatCollaborativeBubble.kt:271-349`): the same reading with the **localised** document
    /// strings as defaults, and a whiteboard's rename comparing against them (`:326-336`).
    public static func viewContent(kind: MessageKind, custom: CustomPayload?,
                                   extensions: CollaborativeExtensions?) -> CollaborativeContent {
        let document = localizedDefaults(.document), whiteboard = localizedDefaults(.whiteboard)
        return read(kind: kind, custom: custom, extensions: extensions,
                    defaults: (document.title, document.subtitle, document.button),
                    whiteboard: (whiteboard.title, whiteboard.subtitle, whiteboard.button))
    }

    /// Compose's `extractExtensionData` (`:451-481`; Kotlin `:359-389`): the whiteboard entry first,
    /// then the document one. An entry that is there but is not an object throws inside the `try`, so
    /// the whole lookup answers `nil` — a malformed whiteboard entry hides a good document entry
    /// (android-bugs.md L173). An object without its URL key falls through to the next entry. The URL
    /// is `getString`, which Android's `org.json` coerces: JSON null is `"null"`, a number its literal.
    public static func extensionLink(_ extensions: CollaborativeExtensions?) -> (url: String, type: CollaborativeType)? {
        guard let extensions else { return nil }
        if let entry = extensions.whiteboard {
            guard case .object(let fields) = entry else { return nil }
            if let url = CustomPayload(customType: "", data: fields).optString(boardURLKey) {
                return (url, .whiteboard)
            }
        }
        if let entry = extensions.document {
            guard case .object(let fields) = entry else { return nil }
            if let url = CustomPayload(customType: "", data: fields).optString(documentURLKey) {
                return (url, .document)
            }
        }
        return nil
    }

    /// The bubble's spoken description — Compose's `cometchat_a11y_collaborative` with the type's
    /// English name, so the word stays English in every locale ("Gemeinsames document: …";
    /// `CometChatCollaborativeBubble.kt:153`, `:180-182`; android-bugs.md L170).
    public static func composeAccessibilityLabel(type: CollaborativeType, title: String) -> String {
        CometChatStrings.collaborativeAccessibility(type.composeName, title)
    }

    // MARK: - Private

    private static func localizedDefaults(_ type: CollaborativeType) -> (title: String, subtitle: String, button: String) {
        switch type {
        case .document:
            (CometChatStrings.composerCollaborativeDocument, CometChatStrings.collaborativeDocumentSubtitle,
             CometChatStrings.collaborativeOpenDocument)
        case .whiteboard:
            (CometChatStrings.composerCollaborativeWhiteboard, CometChatStrings.collaborativeWhiteboardSubtitle,
             CometChatStrings.collaborativeOpenWhiteboard)
        }
    }

    /// The reading both toolkits share, over either set of defaults.
    private static func read(kind: MessageKind, custom: CustomPayload?, extensions: CollaborativeExtensions?,
                             defaults: (String, String, String), whiteboard: (String, String, String)) -> CollaborativeContent {
        var url = "", type = CollaborativeType.document
        var (title, subtitle, button) = defaults
        if let link = extensionLink(extensions) {
            url = link.url
            type = link.type
        }
        if let custom {
            if let value = custom.optString(titleKey) { title = value }
            if let value = custom.optString(subtitleKey) { subtitle = value }
            if let value = custom.optString(buttonTextKey) { button = value }
            if url.isEmpty {
                url = custom.optString(urlKey) ?? custom.optString(boardURLKey) ?? custom.optString(documentURLKey) ?? ""
            }
            if let value = custom.optString(typeKey), value.range(of: "whiteboard", options: .caseInsensitive) != nil {
                type = .whiteboard
            }
        }
        if kind.type.range(of: "whiteboard", options: .caseInsensitive) != nil {
            type = .whiteboard
        }
        if type == .whiteboard {
            if title == defaults.0 { title = whiteboard.0 }
            if subtitle == defaults.1 { subtitle = whiteboard.1 }
            if button == defaults.2 { button = whiteboard.2 }
        }
        return CollaborativeContent(title: title, subtitle: subtitle, buttonText: button, type: type, url: url)
    }
}

extension ChatMessage {
    /// The collaborative reading of this message — type and URL as both toolkits read them — `nil`
    /// on every kind but `.document` and `.whiteboard`. The strings in it are Compose's English
    /// defaults; what the bubble shows is the mapper's ``MessageText/collaborativeTitle`` and siblings.
    public var collaborative: CollaborativeContent? {
        guard kind == .document || kind == .whiteboard else { return nil }
        return CollaborativeMessage.extract(kind: kind, custom: custom, extensions: collaborativeExtensions)
    }
}
