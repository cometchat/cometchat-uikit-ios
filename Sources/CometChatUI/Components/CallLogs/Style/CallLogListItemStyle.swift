import SwiftUI
import UIKit

/// Sparse per-row overrides for the call log — Compose's `CometChatCallLogsListItemStyle`
/// (CIS:73-93), all twenty properties, under the spellings the Kit's other row styles use
/// (`titleColor` for `titleTextColor`, `titleFont` for `titleTextStyle`). Every property
/// Optional and resolved at render; the defaults they fall back to are **iOS v5's**
/// `CallLogStyle` (cited `V5CLS:` in the resolver), not Compose's.
///
/// Every property is applied (ledger CA21): Compose's dead `subtitleTextColor` /
/// `subtitleTextStyle` style the date here, as v5's `listItemSubTitle*` do, with `dateStyle`
/// winning when both are set — v5's precedence.
public struct CallLogListItemStyle: Equatable, Sendable {
    /// The row's fill. Default `background1`, opaque, as v5's.
    public var backgroundColor: Color?
    public var titleColor: Color?
    public var titleFont: Font?
    /// The title's colour on a missed call.
    public var missedCallTitleColor: Color?
    /// The date line. `dateStyle` wins over these two.
    public var subtitleColor: Color?
    public var subtitleFont: Font?
    /// The 16-pt direction icons. An icon slot on the component wins over these.
    public var incomingCallIcon: Image?
    public var incomingCallIconTint: Color?
    public var outgoingCallIcon: Image?
    public var outgoingCallIconTint: Color?
    public var missedCallIcon: Image?
    public var missedCallIconTint: Color?
    /// The trailing call-back glyphs.
    public var audioCallIcon: Image?
    public var audioCallIconTint: Color?
    public var videoCallIcon: Image?
    public var videoCallIconTint: Color?
    public var avatarStyle: AvatarStyle?
    public var dateStyle: DateStyle?
    /// The row separator, hidden unless the component is asked to show it (ledger CA52).
    public var separatorColor: Color?
    public var separatorHeight: CGFloat?

    public init(backgroundColor: Color? = nil,
                titleColor: Color? = nil, titleFont: Font? = nil,
                missedCallTitleColor: Color? = nil,
                subtitleColor: Color? = nil, subtitleFont: Font? = nil,
                incomingCallIcon: Image? = nil, incomingCallIconTint: Color? = nil,
                outgoingCallIcon: Image? = nil, outgoingCallIconTint: Color? = nil,
                missedCallIcon: Image? = nil, missedCallIconTint: Color? = nil,
                audioCallIcon: Image? = nil, audioCallIconTint: Color? = nil,
                videoCallIcon: Image? = nil, videoCallIconTint: Color? = nil,
                avatarStyle: AvatarStyle? = nil, dateStyle: DateStyle? = nil,
                separatorColor: Color? = nil, separatorHeight: CGFloat? = nil) {
        self.backgroundColor = backgroundColor
        self.titleColor = titleColor; self.titleFont = titleFont
        self.missedCallTitleColor = missedCallTitleColor
        self.subtitleColor = subtitleColor; self.subtitleFont = subtitleFont
        self.incomingCallIcon = incomingCallIcon; self.incomingCallIconTint = incomingCallIconTint
        self.outgoingCallIcon = outgoingCallIcon; self.outgoingCallIconTint = outgoingCallIconTint
        self.missedCallIcon = missedCallIcon; self.missedCallIconTint = missedCallIconTint
        self.audioCallIcon = audioCallIcon; self.audioCallIconTint = audioCallIconTint
        self.videoCallIcon = videoCallIcon; self.videoCallIconTint = videoCallIconTint
        self.avatarStyle = avatarStyle; self.dateStyle = dateStyle
        self.separatorColor = separatorColor; self.separatorHeight = separatorHeight
    }
}

/// The row's style with nothing left to decide. v5's numbers: a 48-pt avatar
/// (V5CL:264-265), 16-pt direction icons, a 24-pt call-back glyph.
package struct ResolvedCallLogListItemStyle {
    /// The host app's `missedCall` asset, when it ships one (v5 `CallLogStyle.swift`:114-116).
    static var hostMissedCallIcon: Image? {
        UIImage(named: "missedCall").map { Image(uiImage: $0.withRenderingMode(.alwaysTemplate)) }
    }

    public let backgroundColor: Color
    public let titleColor: Color, titleFont: Font
    public let missedCallTitleColor: Color
    public let dateColor: Color, dateFont: Font
    public let incomingCallIcon: Image, incomingCallIconTint: Color
    public let outgoingCallIcon: Image, outgoingCallIconTint: Color
    public let missedCallIcon: Image, missedCallIconTint: Color
    /// SF Symbols are drawn at a point size, art is stretched to the box (traps.md); these
    /// say which the resolved icon is.
    public let incomingIconIsSymbol: Bool, outgoingIconIsSymbol: Bool, missedIconIsSymbol: Bool
    public let audioCallIcon: Image, audioCallIconTint: Color
    public let videoCallIcon: Image, videoCallIconTint: Color
    public let avatarSize: CGFloat, avatarBackground: Color, avatarTextColor: Color, avatarFont: Font
    public let separatorColor: Color, separatorHeight: CGFloat

    init(_ s: CallLogListItemStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme); let t = theme.typography
        // v5's `listItemBackground`, opaque background1 (V5CLS:23): a list styled another colour
        // keeps it, the rows keep theirs.
        backgroundColor = s.backgroundColor ?? c.background1
        titleColor = s.titleColor ?? c.textPrimary                                  // V5CLS:13
        titleFont = s.titleFont ?? t.heading4Medium                                 // V5CLS:15
        missedCallTitleColor = s.missedCallTitleColor ?? c.error                    // V5CLS:111
        dateColor = s.dateStyle?.textColor ?? s.subtitleColor ?? c.textSecondary    // V5CLS:18
        dateFont = s.dateStyle?.font ?? s.subtitleFont ?? t.bodyRegular             // V5CLS:21
        incomingCallIcon = s.incomingCallIcon ?? Image(systemName: "arrow.down.left")    // V5CLS:103
        incomingIconIsSymbol = s.incomingCallIcon == nil
        incomingCallIconTint = s.incomingCallIconTint ?? c.success                  // V5CLS:105
        outgoingCallIcon = s.outgoingCallIcon ?? Image(systemName: "arrow.up.right")     // V5CLS:107
        outgoingIconIsSymbol = s.outgoingCallIcon == nil
        outgoingCallIconTint = s.outgoingCallIconTint ?? c.success                  // V5CLS:109
        // v5 asks the host app for `missedCall` first, then the Kit's art (gaps.md CX8) — as the
        // UIKit row does (`CometChatCallLogListItem`), drawn as a template either way.
        missedCallIcon = s.missedCallIcon ?? Self.hostMissedCallIcon ?? Image(.callMissed)   // V5CLS:114-116
        missedIconIsSymbol = false
        missedCallIconTint = s.missedCallIconTint ?? c.error                        // V5CLS:118
        audioCallIcon = s.audioCallIcon ?? Image(systemName: "phone")               // V5CLS:120
        audioCallIconTint = s.audioCallIconTint ?? c.iconTintPrimary                // V5CLS:122
        videoCallIcon = s.videoCallIcon ?? Image(systemName: "video")               // V5CLS:124
        videoCallIconTint = s.videoCallIconTint ?? c.iconTintPrimary                // V5CLS:126
        let a = s.avatarStyle ?? .init()
        avatarSize = a.size ?? 48                                                   // V5CL:264-265
        avatarBackground = a.backgroundColor ?? c.extendedPrimary500
        avatarTextColor = a.textColor ?? c.white
        avatarFont = a.font ?? t.heading2Bold
        separatorColor = s.separatorColor ?? c.strokeLight
        separatorHeight = s.separatorHeight ?? 1
    }
}
