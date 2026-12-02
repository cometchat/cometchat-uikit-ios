import SwiftUI
import CometChatCore

// The tombstone's content style (bubbles.md §4.6, B4): sparse, every property Optional, nested
// on `MessageBubbleStyle` so the list's incoming and outgoing styles each carry one — Compose's
// `CometChatDeleteBubbleStyle` content fields (`style/CometChatDeleteBubbleStyle.kt:54-56`), as
// `TextBubbleStyle` carries the text bubble's. Compose's container fields on it are the
// `MessageBubbleStyle` around it. Unset values are v5's (`DeleteBubbleStyle.swift:62-96`).

public struct DeleteBubbleStyle: Equatable, Sendable {
    /// The tombstone's copy. Default v5's: `neutral600` incoming, `white` outgoing
    /// (`DeleteBubbleStyle.swift:88-95`) — Compose's `textColorSecondary` / white 70 % are not
    /// taken.
    public var textColor: Color?
    /// The copy's font. Default v5's Body regular (`DeleteBubbleStyle.swift:65`) — Compose's
    /// italic is not taken.
    public var textFont: Font?
    /// The glyph's tint. Default v5's: `neutral600` incoming, `white` outgoing
    /// (`DeleteBubbleStyle.swift:73-75`).
    public var iconTint: Color?

    public init(textColor: Color? = nil, textFont: Font? = nil, iconTint: Color? = nil) {
        self.textColor = textColor; self.textFont = textFont; self.iconTint = iconTint
    }

    /// `self`'s values over `base`'s, field by field.
    public func merged(over base: DeleteBubbleStyle?) -> DeleteBubbleStyle {
        guard let base else { return self }
        return DeleteBubbleStyle(textColor: textColor ?? base.textColor, textFont: textFont ?? base.textFont,
                                 iconTint: iconTint ?? base.iconTint)
    }
}

/// The tombstone's style with every drawn value decided.
struct ResolvedDeleteBubbleStyle: Equatable {
    let textColor: Color
    let textFont: Font
    let iconTint: Color

    /// `style` over v5's default for `alignment`. A centred row — a deleted action or call — takes
    /// the incoming colours, as Compose's `CENTER` takes `CometChatDeleteBubbleStyle.default()`
    /// (`InternalContentRenderer.kt:1212-1216`).
    init(_ style: DeleteBubbleStyle?, alignment: MessageAlignment, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme)
        let side = alignment == .outgoing ? c.white : c.neutral600
        textColor = style?.textColor ?? side
        textFont = style?.textFont ?? theme.typography.bodyRegular
        iconTint = style?.iconTint ?? side
    }
}
