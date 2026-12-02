import SwiftUI
import CometChatCore

// The composer's `attachmentPopupStyle` (surface.md §2 #7) is Compose's
// `CometChatPopupMenuStyle` — here `PopupMenuStyle`, declared by the message header in
// `Styles/ElementStyles.swift` and copied from `ashfaq-v6/message-header` byte for byte,
// as `GlassRendering` was (plan §8, contract 8), so the two branches meet on one type.

extension PopupMenuStyle {
    /// Every field at once. `nil` follows the theme.
    public init(elevation: CGFloat? = nil, cornerRadius: CGFloat? = nil, backgroundColor: Color? = nil,
                strokeColor: Color? = nil, strokeWidth: CGFloat? = nil, itemTextColor: Color? = nil,
                itemTextStyle: Font? = nil, startIconTint: Color? = nil, endIconTint: Color? = nil,
                itemPaddingHorizontal: CGFloat? = nil, itemPaddingVertical: CGFloat? = nil,
                minWidth: CGFloat? = nil) {
        self.init()
        self.elevation = elevation; self.cornerRadius = cornerRadius; self.backgroundColor = backgroundColor
        self.strokeColor = strokeColor; self.strokeWidth = strokeWidth; self.itemTextColor = itemTextColor
        self.itemTextStyle = itemTextStyle; self.startIconTint = startIconTint; self.endIconTint = endIconTint
        self.itemPaddingHorizontal = itemPaddingHorizontal; self.itemPaddingVertical = itemPaddingVertical
        self.minWidth = minWidth
    }
}

/// The attachment menu's style as the composer applies it — Compose's `default()`
/// (`CometChatPopupMenuStyle.kt`) with the three fields the composer **forces** over
/// whatever it was given (MC:1068-1074): the corner, the item padding above and below, and
/// the start icon tinted `iconTintHighlight`. An integrator's values for those three are
/// lost (android-bugs #95). The forced values and the defaults are v5's action sheet's
/// (appearance spec 11.3-11.6): corner 16, rows padded 12 above and below, no border.
///
/// The menu is v5's attachment sheet (`CometChatCompactMessageComposer.swift:1121-1158`), so
/// `elevation` and `minWidth` have nothing to apply to, and `endIconTint` nothing to tint —
/// Compose's menu items carry a start icon only (MC:1396-1402). The three resolve and are
/// not drawn (android-bugs D-55).
package struct ResolvedAttachmentPopupStyle {
    /// Resolved (default 8), not applied — the menu is v5's sheet, which has no elevation.
    public let elevation: CGFloat
    /// Corner radius of the menu's sheet and of its border — always
    /// ``forcedCornerRadius``, whatever the style says.
    public let cornerRadius: CGFloat
    /// Fill of the menu's sheet (default `background1`). Not applied on the glass path —
    /// ``surfaceFill`` is what the panel paints.
    public let backgroundColor: Color
    /// Colour of the border drawn around the menu (default `strokeLight`).
    public let strokeColor: Color
    /// Width of the border drawn around the menu (default 0, v5's sheet has none); 0 draws none.
    public let strokeWidth: CGFloat
    /// Colour of each option's title (default `textPrimary`).
    public let itemTextColor: Color
    /// Font of each option's title (default `heading4Regular`).
    public let itemTextStyle: Font
    /// Tint of each option's icon — always `iconTintHighlight`, whatever the style says.
    public let startIconTint: Color
    /// Resolved (default `iconTintPrimary`), not drawn — the options have no end icon.
    public let endIconTint: Color
    /// Inset of each option's icon and title from the sheet's sides (default 16, v5's).
    public let itemPaddingHorizontal: CGFloat
    /// Inset above and below each option — always ``forcedItemPaddingVertical``, whatever
    /// the style says. Rows have no fixed height: v5's are their content plus this padding.
    public let itemPaddingVertical: CGFloat
    /// Resolved (default 128), not applied — the menu is v5's sheet, which has no minimum width.
    public let minWidth: CGFloat
    /// Whether the menu's panel is Liquid Glass. Core's one rule and nothing else decides it
    /// (`GlassRendering.isMaterial`): the `.glass` render path, iOS 26 or later, Reduce
    /// Transparency off. The menu is a panel of options the Kit draws itself, so it takes the
    /// same treatment as the long-press option card (appearance spec §4.22 row 22.2) — the
    /// system's `.sheet` only hosts it (§4.26).
    ///
    /// `renderPath` defaults to `.fallback` so a caller that resolves this style only to read a
    /// colour need not name a path it does not draw with, exactly as
    /// `ResolvedMessagePopupMenuStyle` defaults it; the menu itself always passes the
    /// environment's.
    public let isMaterial: Bool
    /// What the panel actually paints: `.clear` on the glass path, where the material carries
    /// the surface, else ``backgroundColor``. Derived from ``isMaterial``, as the composer's
    /// `composeBoxFill` is derived from the container's gate, so the two cannot disagree.
    public let surfaceFill: Color

    /// The corner radius the composer forces over the style's (MC:1071-1073) — v5's sheet's
    /// 16 (`CometChatActionSheet.swift:90`, appearance spec 11.3).
    public static let forcedCornerRadius: CGFloat = 16
    /// The vertical item padding the composer forces over the style's — v5's action item's
    /// 12 (appearance spec 11.6).
    public static let forcedItemPaddingVertical: CGFloat = 12

    /// Resolves `s` against `theme` for `colorScheme`, then applies the three forced fields.
    /// `renderPath` and `reduceTransparency` are the gate's inputs and default to the opaque
    /// answer (`ResolvedMessagePopupMenuStyle`'s convention).
    public init(_ s: PopupMenuStyle, theme: CometChatTheme, colorScheme: ColorScheme,
                renderPath: RenderPath = .fallback, reduceTransparency: Bool = false) {
        let c = theme.colors(for: colorScheme)
        // Compose's defaults: 8, 16, backgroundColor1, strokeColorLight, 1, textColorPrimary,
        // heading4Regular, iconTintPrimary ×2, 16, 8, 128 — except the border's width, which is
        // v5's sheet's 0 (ActionSheetStyle.swift:13-14, appearance spec 11.4).
        elevation = s.elevation ?? 8
        backgroundColor = s.backgroundColor ?? c.background1
        strokeColor = s.strokeColor ?? c.strokeLight
        strokeWidth = s.strokeWidth ?? 0
        itemTextColor = s.itemTextColor ?? c.textPrimary
        itemTextStyle = s.itemTextStyle ?? theme.typography.heading4Regular
        endIconTint = s.endIconTint ?? c.iconTintPrimary
        itemPaddingHorizontal = s.itemPaddingHorizontal ?? 16
        minWidth = s.minWidth ?? 128
        // Forced by the composer, whatever `s` says (MC:1070-1074).
        cornerRadius = Self.forcedCornerRadius
        itemPaddingVertical = Self.forcedItemPaddingVertical
        startIconTint = c.iconTintHighlight
        // One gate, the one every other Kit-drawn panel of options reads (spec §4.22, §4.26).
        isMaterial = GlassRendering.isMaterial(renderPath: renderPath,
                                               reduceTransparency: reduceTransparency)
        surfaceFill = isMaterial ? .clear : backgroundColor
    }
}
