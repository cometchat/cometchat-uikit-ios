import SwiftUI

// Styles are SPARSE OVERRIDES: every property is Optional, resolved at render.
//
// This is the deliberate divergence from Android, whose `.default()` is a
// @Composable that reads theme values and BAKES THEM IN at construction — so a
// style built under one theme is stale under another. Optional resolution means
// a style carries only what the integrator deliberately changed, and theme
// changes still flow through everything they didn't touch. Required for the
// gallery to render two themes side by side. (plan §6.3)

public struct AvatarStyle: Equatable, Sendable {
    public var size: CGFloat?
    public var backgroundColor: Color?
    public var textColor: Color?
    public var font: Font?
    public init(size: CGFloat? = nil, backgroundColor: Color? = nil,
                textColor: Color? = nil, font: Font? = nil) {
        self.size = size; self.backgroundColor = backgroundColor
        self.textColor = textColor; self.font = font
    }
}

extension CometChatColorScheme {
    /// The no-image avatar's disc, the same for every avatar in the Kit — users and groups
    /// alike. v5's `AvatarStyle` (`AvatarStyle.swift:12-27`: `extendedPrimaryColor500`) and
    /// Android's `CometChatAvatarStyle` (`CometChatAvatarStyle.kt:98-102`). A component
    /// chooses only its initials' font; v5 lowers it per component (Users: Heading3 bold).
    ///
    /// One place, because each component resolving its own let the Conversations, Users,
    /// Search, Saved Messages and Message Header rows drift to a pale `extendedPrimary100`
    /// with `primary` initials while groups stayed right (bug bash 1, #13).
    var avatarFallbackBackground: Color { extendedPrimary500 }
    /// The no-image avatar's initials: white (v5 `CometChatTheme.white`; Android
    /// `primaryButtonIconTint`, `CometChatAvatarStyle.kt:121-124`).
    var avatarFallbackText: Color { white }
}

public struct BadgeStyle: Equatable, Sendable {
    public var backgroundColor: Color?
    public var textColor: Color?
    public var font: Font?
    public init(backgroundColor: Color? = nil, textColor: Color? = nil, font: Font? = nil) {
        self.backgroundColor = backgroundColor; self.textColor = textColor; self.font = font
    }
}

public struct DateStyle: Equatable, Sendable {
    public var textColor: Color?
    public var font: Font?
    public init(textColor: Color? = nil, font: Font? = nil) {
        self.textColor = textColor; self.font = font
    }
}

public struct ReceiptStyle: Equatable, Sendable {
    public var sentTint: Color?, deliveredTint: Color?, readTint: Color?, failedTint: Color?
    public init(sentTint: Color? = nil, deliveredTint: Color? = nil,
                readTint: Color? = nil, failedTint: Color? = nil) {
        self.sentTint = sentTint; self.deliveredTint = deliveredTint
        self.readTint = readTint; self.failedTint = failedTint
    }
}


public struct StateViewStyle: Equatable, Sendable {
    public var titleColor: Color?, titleFont: Font?
    public var subtitleColor: Color?, subtitleFont: Font?
    public var iconTint: Color?
    /// Overrides the retry control's tint. Added as an OPTIONAL with a default so
    /// existing call sites keep compiling — deleting or reordering a public
    /// initialiser parameter is a source break for every integrator.
    public var retryColor: Color?
    public init(titleColor: Color? = nil, titleFont: Font? = nil,
                subtitleColor: Color? = nil, subtitleFont: Font? = nil, iconTint: Color? = nil,
                retryColor: Color? = nil) {
        self.titleColor = titleColor; self.titleFont = titleFont
        self.subtitleColor = subtitleColor; self.subtitleFont = subtitleFont; self.iconTint = iconTint
        self.retryColor = retryColor
    }
}



public struct ResolvedStateViewStyle {
    public let titleColor: Color, titleFont: Font
    public let subtitleColor: Color, subtitleFont: Font
    public let iconTint: Color
    /// The retry control's tint. A resolved token rather than SwiftUI's default
    /// accent, so restyling the Kit restyles this too — it was system blue before,
    /// immune to the theme and failing contrast at 3.52:1.
    public let retryColor: Color
    init(_ s: StateViewStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme); let t = theme.typography
        titleColor = s.titleColor ?? c.textPrimary
        titleFont = s.titleFont ?? t.heading3Bold
        subtitleColor = s.subtitleColor ?? c.textSecondary
        subtitleFont = s.subtitleFont ?? t.bodyRegular
        iconTint = s.iconTint ?? c.iconTintTertiary
        retryColor = s.retryColor ?? c.textHighlight
    }
}

/// Compose's `CometChatStatusIndicatorStyle`, field for field. The message header
/// draws its private / password group badge with it.
public struct StatusIndicatorStyle: Equatable, Sendable {
    public var strokeWidth: CGFloat?
    public var strokeColor: Color?
    public var cornerRadius: CGFloat?
    /// When set, the badge's disc for every group type; otherwise `success` for a
    /// private group and `warning` for a password one — v5's colours.
    public var backgroundColor: Color?
    public var onlineIcon: Image?
    public var privateGroupIcon: Image?
    public var protectedGroupIcon: Image?
    public var size: CGFloat?

    public init(strokeWidth: CGFloat? = nil, strokeColor: Color? = nil, cornerRadius: CGFloat? = nil,
                backgroundColor: Color? = nil, onlineIcon: Image? = nil, privateGroupIcon: Image? = nil,
                protectedGroupIcon: Image? = nil, size: CGFloat? = nil) {
        self.strokeWidth = strokeWidth; self.strokeColor = strokeColor; self.cornerRadius = cornerRadius
        self.backgroundColor = backgroundColor; self.onlineIcon = onlineIcon
        self.privateGroupIcon = privateGroupIcon; self.protectedGroupIcon = protectedGroupIcon
        self.size = size
    }
}

/// Compose's `CometChatPopupMenuStyle`, field for field.
///
/// Declared so a component that carries Android's `popupMenuStyle` misses nothing,
/// but the Kit's menus are system `Menu`s, which the master plan leaves to
/// Cupertino — there is nothing these fields could style. A component that holds
/// one says so where it holds it.
public struct PopupMenuStyle: Equatable, Sendable {
    public var elevation: CGFloat?
    public var cornerRadius: CGFloat?
    public var backgroundColor: Color?
    public var strokeColor: Color?
    public var strokeWidth: CGFloat?
    public var itemTextColor: Color?
    public var itemTextStyle: Font?
    public var startIconTint: Color?
    public var endIconTint: Color?
    public var itemPaddingHorizontal: CGFloat?
    public var itemPaddingVertical: CGFloat?
    public var minWidth: CGFloat?

    public init() {}
}
