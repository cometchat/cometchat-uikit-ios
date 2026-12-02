import SwiftUI

/// Sparse per-row overrides for the users list — Compose's `CometChatUsersListItemStyle`
/// (CIS:22–64). Every property Optional and resolved at render; the defaults they fall back to
/// are **iOS v5's**, not Compose's.
public struct UserListItemStyle: Equatable, Sendable {
    public var backgroundColor: Color?
    /// The selected row's fill — v5's `listItemSelectedBackground` (V5S:162).
    public var selectedBackgroundColor: Color?
    public var titleColor: Color?
    public var titleFont: Font?
    /// The subtitle slot's text, for a slot that wants the row's look.
    public var subtitleColor: Color?
    public var subtitleFont: Font?
    /// The row separator, hidden unless the component is asked to show it (K:158).
    public var separatorColor: Color?
    public var separatorHeight: CGFloat?
    public var avatarStyle: AvatarStyle?
    /// The presence dot's fill. Compose's `statusIndicatorStyle`; its size and ring are v5's.
    public var statusIndicatorColor: Color?
    /// The selection checkbox. By default it is v5's pair of SF Symbols, tinted by
    /// `checkboxSelectedColor` and `checkboxStrokeColor`. Setting any of the other five draws
    /// the box from its parts instead, so each of Compose's properties has something to style.
    public var checkboxSelectedColor: Color?
    public var checkboxStrokeColor: Color?
    public var checkBoxStrokeWidth: CGFloat?
    public var checkBoxCornerRadius: CGFloat?
    public var checkBoxBackgroundColor: Color?
    public var checkBoxSelectIcon: Image?
    public var checkBoxSelectIconTint: Color?

    public init(backgroundColor: Color? = nil, selectedBackgroundColor: Color? = nil,
                titleColor: Color? = nil, titleFont: Font? = nil,
                subtitleColor: Color? = nil, subtitleFont: Font? = nil,
                separatorColor: Color? = nil, separatorHeight: CGFloat? = nil,
                avatarStyle: AvatarStyle? = nil, statusIndicatorColor: Color? = nil,
                checkboxSelectedColor: Color? = nil, checkboxStrokeColor: Color? = nil,
                checkBoxStrokeWidth: CGFloat? = nil, checkBoxCornerRadius: CGFloat? = nil,
                checkBoxBackgroundColor: Color? = nil, checkBoxSelectIcon: Image? = nil,
                checkBoxSelectIconTint: Color? = nil) {
        self.backgroundColor = backgroundColor; self.selectedBackgroundColor = selectedBackgroundColor
        self.titleColor = titleColor; self.titleFont = titleFont
        self.subtitleColor = subtitleColor; self.subtitleFont = subtitleFont
        self.separatorColor = separatorColor; self.separatorHeight = separatorHeight
        self.avatarStyle = avatarStyle; self.statusIndicatorColor = statusIndicatorColor
        self.checkboxSelectedColor = checkboxSelectedColor; self.checkboxStrokeColor = checkboxStrokeColor
        self.checkBoxStrokeWidth = checkBoxStrokeWidth; self.checkBoxCornerRadius = checkBoxCornerRadius
        self.checkBoxBackgroundColor = checkBoxBackgroundColor
        self.checkBoxSelectIcon = checkBoxSelectIcon; self.checkBoxSelectIconTint = checkBoxSelectIconTint
    }
}

/// The row's style with nothing left to decide. v5's numbers: a 40-pt avatar, a 14-pt presence
/// dot with a 2-pt ring the colour of the list behind it, a 24-pt checkbox, a 64-pt row.
package struct ResolvedUserListItemStyle {
    public let backgroundColor: Color
    public let selectedBackgroundColor: Color
    public let titleColor: Color, titleFont: Font
    public let subtitleColor: Color, subtitleFont: Font
    public let separatorColor: Color, separatorHeight: CGFloat
    public let avatarSize: CGFloat, avatarBackground: Color, avatarTextColor: Color, avatarFont: Font
    public let statusColor: Color, statusRingColor: Color
    public let checkBoxSize: CGFloat
    public let checkBoxCheckedColor: Color, checkBoxStrokeColor: Color
    /// Non-nil when the box is drawn from its parts rather than as v5's SF Symbols.
    public let checkBoxParts: ResolvedGroupListItemStyle.CheckBoxParts?

    /// Where a shown separator starts: under the name, past the avatar and its gap (16 + 40 + 12).
    public var separatorInset: CGFloat { 16 + avatarSize + 12 }

    /// - Parameter listBackground: the colour behind the row, which the dot's ring takes so the
    ///   dot looks cut out of the avatar (V5:207–209).
    init(_ s: UserListItemStyle, theme: CometChatTheme, colorScheme: ColorScheme, listBackground: Color) {
        let c = theme.colors(for: colorScheme); let t = theme.typography
        backgroundColor = s.backgroundColor ?? .clear                    // V5S:148
        selectedBackgroundColor = s.selectedBackgroundColor ?? c.background4   // V5S:162
        titleColor = s.titleColor ?? c.textPrimary                       // V5S:132
        titleFont = s.titleFont ?? t.heading4Medium                      // V5S:135
        subtitleColor = s.subtitleColor ?? c.textSecondary               // V5S:140
        subtitleFont = s.subtitleFont ?? t.bodyRegular                   // V5S:145
        separatorColor = s.separatorColor ?? c.strokeLight
        separatorHeight = s.separatorHeight ?? 1
        let a = s.avatarStyle ?? .init()
        avatarSize = a.size ?? 40                                        // V5:409–410
        avatarBackground = a.backgroundColor ?? c.avatarFallbackBackground
        avatarTextColor = a.textColor ?? c.avatarFallbackText
        avatarFont = a.font ?? t.heading3Bold                            // V5:210
        statusColor = s.statusIndicatorColor ?? c.success                // V5SIS:15
        statusRingColor = listBackground                                 // V5:208
        checkBoxSize = 24                                                // V5LI:184–186
        checkBoxCheckedColor = s.checkboxSelectedColor ?? c.iconTintHighlight   // V5S:160
        checkBoxStrokeColor = s.checkboxStrokeColor ?? c.strokeDefault          // V5S:164
        if s.checkBoxStrokeWidth != nil || s.checkBoxCornerRadius != nil || s.checkBoxBackgroundColor != nil
            || s.checkBoxSelectIcon != nil || s.checkBoxSelectIconTint != nil {
            checkBoxParts = .init(
                strokeWidth: s.checkBoxStrokeWidth ?? 1, cornerRadius: s.checkBoxCornerRadius ?? 4,
                backgroundColor: s.checkBoxBackgroundColor ?? .clear,
                selectIcon: s.checkBoxSelectIcon ?? Image(systemName: "checkmark"),
                selectIconTint: s.checkBoxSelectIconTint ?? c.white)
        } else {
            checkBoxParts = nil
        }
    }
}
