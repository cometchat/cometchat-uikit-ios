import Foundation

/// The rich-text formats the Kit understands — Android's `RichTextFormat`
/// (`chatuikit-core/.../core/formatter/RichTextFormat.kt`), same cases and rules.
public enum RichTextFormat: CaseIterable, Hashable, Sendable {
    case bold
    case italic
    case strikethrough
    case inlineCode
    case codeBlock
    case link
    case bulletList
    case orderedList
    case blockquote
    case underline

    /// Formats that cannot be applied while the key is active. Android's
    /// `INCOMPATIBLE_FORMATS`.
    public static let incompatibleFormats: [RichTextFormat: Set<RichTextFormat>] = [
        .bold: [], .italic: [], .underline: [], .strikethrough: [], .inlineCode: [],
        .link: [], .blockquote: [], .bulletList: [], .orderedList: [],
        .codeBlock: [.bold, .italic, .underline, .strikethrough, .inlineCode, .link],
    ]

    /// Formats switched off when the key is switched on. Android's `AUTO_DESELECT_FORMATS`.
    public static let autoDeselectFormats: [RichTextFormat: Set<RichTextFormat>] = [
        .bulletList: [.codeBlock, .orderedList],
        .orderedList: [.codeBlock, .bulletList],
        .blockquote: [.codeBlock],
        .codeBlock: [.bulletList, .orderedList, .blockquote,
                     .bold, .italic, .underline, .strikethrough, .inlineCode, .link],
    ]

    /// Android's `computeDisabledFormats`.
    public static func computeDisabledFormats(_ activeFormats: Set<RichTextFormat>) -> Set<RichTextFormat> {
        var disabled = Set<RichTextFormat>()
        for active in activeFormats {
            if let incompatible = incompatibleFormats[active] { disabled.formUnion(incompatible) }
        }
        return disabled
    }

    /// Android's `toggleFormat`.
    public static func toggleFormat(_ activeFormats: Set<RichTextFormat>,
                                    _ format: RichTextFormat) -> Set<RichTextFormat> {
        var result = activeFormats
        if result.contains(format) {
            result.remove(format)
        } else {
            if let deselect = autoDeselectFormats[format] { result.subtract(deselect) }
            if let incompatible = incompatibleFormats[format] { result.subtract(incompatible) }
            result.insert(format)
        }
        return result
    }
}

/// The formats applied to a run of an `AttributedString` the Kit builds in Core.
///
/// Core cannot choose fonts or colours — it imports neither SwiftUI nor UIKit — so it
/// marks *which* formats apply, and each toolkit maps them to its own styling.
public enum RichTextFormatsAttribute: AttributedStringKey {
    public typealias Value = Set<RichTextFormat>
    public static let name = "CometChatRichTextFormats"
}
