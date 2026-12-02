import Foundation

// The sticker message's reading (bubbles.md §4.10). A sticker is a `custom/extension_sticker`
// message whose `customData` carries `sticker_url` and `sticker_name` — what the Kit writes
// (`ComposeMessages.swift:197`; v5 `StickersExtensionDecorator.swift:172-173`). Behaviour is
// Compose's `extractStickerUrl` / `extractStickerName` (`CometChatStickerBubble.kt:184-206`) and,
// for the URL, Kotlin's identical `extractStickerUrl` (`stickerbubble/CometChatStickerBubble.kt:190-199`).
// Pure values: the bubble reads what this decides, so the two toolkits read one decision (B9).

/// How both Android toolkits read a sticker's `customData`, and the sticker's container rule.
public enum StickerMessage {
    /// The key the Kit writes the image's URL under.
    public static let urlKey = "sticker_url"
    /// The key Android names as the URL's fallback — never reached (L8).
    public static let legacyURLKey = "url"
    /// The key the Kit writes the sticker's name under.
    public static let nameKey = "sticker_name"
    /// The name's fallback key, reached when `sticker_name` is absent.
    public static let legacyNameKey = "name"

    /// The sticker's URL — `customData?.optString("sticker_url", "") ?: customData?.optString("url", "") ?: ""`
    /// (`CometChatStickerBubble.kt:184-193`; Kotlin `:190-199`). `optString` with a `""` fallback
    /// never returns null, so `?:` never reaches `url`: a sticker carrying only `url` has no URL,
    /// and its bubble renders the failed state (android-bugs.md L8). `""` with no `customData`.
    public static func url(_ payload: CustomPayload?) -> String {
        guard let payload else { return "" }
        return payload.optString(urlKey) ?? ""
    }

    /// The sticker's name — `optString("sticker_name", null) ?: optString("name", null)`
    /// (`CometChatStickerBubble.kt:198-205`): `name` when `sticker_name` is absent, `nil` when both
    /// are. A `sticker_name` that is present answers whatever it holds — `""` when empty, `"null"`
    /// for JSON null, as org.json's `optString` does (android-bugs.md L161).
    public static func name(_ payload: CustomPayload?) -> String? {
        payload?.optString(nameKey) ?? payload?.optString(legacyNameKey)
    }

    /// What the bubble is announced as — Compose's `stickerName ?: stringResource(cometchat_a11y_sticker)`
    /// (`CometChatStickerBubble.kt:128`, `:148`). `?:` falls back on null only, so an empty
    /// `sticker_name` gives an empty label (android-bugs.md L161).
    public static func accessibilityLabel(_ payload: CustomPayload?) -> String {
        name(payload) ?? CometChatStrings.a11ySticker
    }

    /// The SwiftUI mapper's failed-load text — Compose's hardcoded English, in every locale
    /// (`CometChatStickerBubble.kt:171`; android-bugs.md L162). The Kotlin bubble draws no text on
    /// a failure (Glide with no error drawable, `stickerbubble/CometChatStickerBubble.kt:177-188`),
    /// so the UIKit mapper gives none.
    public static let composeLoadFailed = "Failed to load sticker"

    /// Whether `message` is drawn in the sticker's chrome: no container, the time in a pill.
    ///
    /// Compose decides it by category and type, after every style tier — an integrator's factory
    /// included, whose container colour is lost (`CometChatMessageBubble.kt:338-344`, `:420-456`;
    /// android-bugs.md L160) — and a deleted sticker keeps it, pill and all (`InternalContentRenderer.kt:1840-1866`;
    /// L145, L163). v5's look takes it back when the sticker quotes a message: the container
    /// regains its colour and the pill becomes the plain status line (`MessageUtils.swift:67-90`).
    /// A deleted message draws no quote, so a deleted sticker keeps the chrome.
    public static func drawsStickerChrome(_ message: ChatMessage) -> Bool {
        message.kind == .sticker && (message.isDeleted || message.quoted == nil)
    }
}

extension CustomPayload {
    /// org.json's `optString(name, fallback)` with a `nil` fallback, as Android's JSON reads it:
    /// `nil` when the key is absent; otherwise the value as text — a string as itself, JSON `null`
    /// as `"null"`, a number or a boolean as its literal, an array or object as JSON.
    func optString(_ key: String) -> String? {
        data[key].map(Self.text)
    }

    private static func text(_ value: SuggestionItem.DataValue) -> String {
        switch value {
        case .string(let s): s
        case .int(let i): "\(i)"
        case .double(let d): "\(d)"
        case .bool(let b): b ? "true" : "false"
        case .null: "null"
        case .array(let items): "[" + items.map(json).joined(separator: ",") + "]"
        case .object(let fields):
            "{" + fields.keys.sorted().map { json(.string($0)) + ":" + json(fields[$0] ?? .null) }.joined(separator: ",") + "}"
        }
    }

    private static func json(_ value: SuggestionItem.DataValue) -> String {
        if case .string(let s) = value { return quoted(s) }
        return text(value)
    }

    /// A JSON string literal as org.json's `JSONStringer.string` writes one: `"` and `\` escaped,
    /// `\t` `\b` `\n` `\r` `\f` by name, every other control character below U+0020 as `\u00XX` — so
    /// a card whose text holds a line break still reaches the renderer as valid JSON (bubbles.md
    /// §4.13). org.json also writes `/` as `\/`; it is left bare here, which parses identically.
    static func quoted(_ s: String) -> String {
        var out = "\""
        for scalar in s.unicodeScalars {
            switch scalar {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\t": out += "\\t"
            case "\u{8}": out += "\\b"
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\u{C}": out += "\\f"
            case _ where scalar.value < 0x20: out += String(format: "\\u%04x", scalar.value)
            default: out.unicodeScalars.append(scalar)
            }
        }
        return out + "\""
    }
}
