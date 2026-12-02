import SwiftUI

/// Sparse per-row overrides for the groups list — Compose's `CometChatGroupsItemStyle`, all
/// seventeen properties, under the spellings the Kit's other row styles use (`titleColor` for
/// `titleTextColor`, `titleFont` for `titleTextStyle`). Every property Optional and resolved
/// at render; the defaults they fall back to are **iOS v5's**, not Compose's.
public struct GroupListItemStyle: Equatable, Sendable {
    public var backgroundColor: Color?
    /// The selected row's fill. Unset by default: v5 declares the colour and never draws it,
    /// so a selected row looks like any other but for its checkbox (groups plan D9).
    public var selectedBackgroundColor: Color?
    public var titleColor: Color?
    public var titleFont: Font?
    public var subtitleColor: Color?
    public var subtitleFont: Font?
    public var avatarStyle: AvatarStyle?
    /// The private / password badge on the avatar — Compose's `statusIndicatorStyle`.
    public var statusIndicatorStyle: StatusIndicatorStyle?
    /// The selection checkbox. By default it is v5's pair of SF Symbols, tinted by
    /// `checkBoxCheckedBackgroundColor` and `checkBoxStrokeColor`. Setting any of the other
    /// five draws the box from its parts instead, so each of Compose's properties has
    /// something to style.
    public var checkBoxStrokeWidth: CGFloat?
    public var checkBoxCornerRadius: CGFloat?
    public var checkBoxStrokeColor: Color?
    public var checkBoxBackgroundColor: Color?
    public var checkBoxCheckedBackgroundColor: Color?
    public var checkBoxSelectIcon: Image?
    public var checkBoxSelectIconTint: Color?
    /// The row separator, hidden unless the component is asked to show it (ledger GR16).
    public var separatorColor: Color?
    public var separatorHeight: CGFloat?

    public init(backgroundColor: Color? = nil, selectedBackgroundColor: Color? = nil,
                titleColor: Color? = nil, titleFont: Font? = nil,
                subtitleColor: Color? = nil, subtitleFont: Font? = nil,
                avatarStyle: AvatarStyle? = nil, statusIndicatorStyle: StatusIndicatorStyle? = nil,
                checkBoxStrokeWidth: CGFloat? = nil, checkBoxCornerRadius: CGFloat? = nil,
                checkBoxStrokeColor: Color? = nil, checkBoxBackgroundColor: Color? = nil,
                checkBoxCheckedBackgroundColor: Color? = nil, checkBoxSelectIcon: Image? = nil,
                checkBoxSelectIconTint: Color? = nil,
                separatorColor: Color? = nil, separatorHeight: CGFloat? = nil) {
        self.backgroundColor = backgroundColor; self.selectedBackgroundColor = selectedBackgroundColor
        self.titleColor = titleColor; self.titleFont = titleFont
        self.subtitleColor = subtitleColor; self.subtitleFont = subtitleFont
        self.avatarStyle = avatarStyle; self.statusIndicatorStyle = statusIndicatorStyle
        self.checkBoxStrokeWidth = checkBoxStrokeWidth; self.checkBoxCornerRadius = checkBoxCornerRadius
        self.checkBoxStrokeColor = checkBoxStrokeColor; self.checkBoxBackgroundColor = checkBoxBackgroundColor
        self.checkBoxCheckedBackgroundColor = checkBoxCheckedBackgroundColor
        self.checkBoxSelectIcon = checkBoxSelectIcon; self.checkBoxSelectIconTint = checkBoxSelectIconTint
        self.separatorColor = separatorColor; self.separatorHeight = separatorHeight
    }
}

/// The row's style with nothing left to decide. v5's numbers: a 40-pt avatar, a 14-pt badge
/// with a 2-pt ring the colour of the list behind it, a 24-pt checkbox.
package struct ResolvedGroupListItemStyle {
    public let backgroundColor: Color
    /// `nil` when a selected row is not filled — the default.
    public let selectedBackgroundColor: Color?
    public let titleColor: Color, titleFont: Font
    public let subtitleColor: Color, subtitleFont: Font
    public let avatarSize: CGFloat, avatarBackground: Color, avatarTextColor: Color, avatarFont: Font
    public let badgeSize: CGFloat, badgeRingWidth: CGFloat, badgeRingColor: Color
    public let privateBadgeColor: Color, privateBadgeGlyphTint: Color, privateBadgeIcon: Image?
    public let passwordBadgeColor: Color, passwordBadgeGlyphTint: Color, passwordBadgeIcon: Image?
    public let checkBoxSize: CGFloat
    public let checkBoxCheckedColor: Color, checkBoxStrokeColor: Color
    /// Non-nil when the box is drawn from its parts rather than as v5's SF Symbols.
    public let checkBoxParts: CheckBoxParts?
    public let separatorColor: Color, separatorHeight: CGFloat

    public struct CheckBoxParts {
        public let strokeWidth: CGFloat, cornerRadius: CGFloat
        public let backgroundColor: Color
        public let selectIcon: Image, selectIconTint: Color
    }

    /// - Parameter listBackground: the colour behind the row, which the badge's ring takes so
    ///   the badge looks cut out of the avatar (v5 `CometChatGroups.swift`:367–368).
    init(_ s: GroupListItemStyle, theme: CometChatTheme, colorScheme: ColorScheme, listBackground: Color) {
        let c = theme.colors(for: colorScheme); let t = theme.typography
        backgroundColor = s.backgroundColor ?? .clear
        selectedBackgroundColor = s.selectedBackgroundColor
        titleColor = s.titleColor ?? c.textPrimary              // V5S:128
        titleFont = s.titleFont ?? t.heading4Medium             // V5S:131
        subtitleColor = s.subtitleColor ?? c.textSecondary      // V5S:134
        subtitleFont = s.subtitleFont ?? t.bodyRegular          // V5S:137
        let a = s.avatarStyle ?? .init()
        avatarSize = a.size ?? 40                               // v5 `CometChatListItem.swift`:68–70
        avatarBackground = a.backgroundColor ?? c.avatarFallbackBackground
        avatarTextColor = a.textColor ?? c.avatarFallbackText
        avatarFont = a.font ?? t.heading2Bold
        let si = s.statusIndicatorStyle ?? .init()
        badgeSize = si.size ?? 14                               // v5 `CometChatListItem.swift`:190
        badgeRingWidth = si.strokeWidth ?? 2
        badgeRingColor = si.strokeColor ?? listBackground
        privateBadgeColor = si.backgroundColor ?? c.success     // V5S:170
        privateBadgeGlyphTint = c.background1                   // V5S:167
        privateBadgeIcon = si.privateGroupIcon
        passwordBadgeColor = si.backgroundColor ?? c.warning    // V5S:164
        passwordBadgeGlyphTint = c.white                        // v5 `CometChatGroups.swift`:483
        passwordBadgeIcon = si.protectedGroupIcon
        checkBoxSize = 24                                       // v5 `CometChatListItem.swift`:183
        checkBoxCheckedColor = s.checkBoxCheckedBackgroundColor ?? c.iconTintHighlight   // V5S:155
        checkBoxStrokeColor = s.checkBoxStrokeColor ?? c.strokeDefault                   // V5S:158
        if s.checkBoxStrokeWidth != nil || s.checkBoxCornerRadius != nil || s.checkBoxBackgroundColor != nil
            || s.checkBoxSelectIcon != nil || s.checkBoxSelectIconTint != nil {
            checkBoxParts = CheckBoxParts(
                strokeWidth: s.checkBoxStrokeWidth ?? 1, cornerRadius: s.checkBoxCornerRadius ?? 4,
                backgroundColor: s.checkBoxBackgroundColor ?? .clear,
                selectIcon: s.checkBoxSelectIcon ?? Image(systemName: "checkmark"),
                selectIconTint: s.checkBoxSelectIconTint ?? c.white)
        } else {
            checkBoxParts = nil
        }
        separatorColor = s.separatorColor ?? c.strokeLight
        separatorHeight = s.separatorHeight ?? 1
    }
}
