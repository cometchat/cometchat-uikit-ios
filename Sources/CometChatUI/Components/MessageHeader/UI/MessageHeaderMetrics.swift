import SwiftUI

/// The message header's sizes — the iOS-standard layout frozen in ENG-57382 §3:
///
/// ```
/// [ ‹ ]  [ (avatar●) Name            ]  [ 📹  📞  ⋯ ]
///         status / last seen / typing
/// ```
///
/// Three separate elements float over the content: a back circle, an identity pill that
/// takes the remaining width, and a trailing pill of 44pt-wide buttons. The UIKit toolkit
/// keeps the same values in its own `CometChatMessageHeader.Metrics`; both are checked
/// against `Tests/AppearanceSpec/appearance-spec.json` (`messageHeader`), so they cannot drift.
package enum MessageHeaderMetrics {
    /// Leading and trailing margin, outside the elements.
    package static let sideMargin: CGFloat = 16
    /// Between two elements.
    package static let elementSpacing: CGFloat = 8
    /// Above and below the elements.
    package static let verticalPadding: CGFloat = 8
    /// Every element's height at the default text size. The identity pill grows with
    /// Dynamic Type; the circle and the trailing pill keep it.
    package static let elementHeight: CGFloat = 44
    /// The header's height at the default text size: the elements plus the padding.
    package static let headerHeight: CGFloat = elementHeight + 2 * verticalPadding
    /// The back circle's diameter.
    package static let backDiameter: CGFloat = 44
    package static let backGlyphPointSize: CGFloat = 17
    /// Identity pill: leading inset, before the avatar.
    package static let identityLeadingInset: CGFloat = 6
    /// Identity pill: trailing inset, after the text.
    package static let identityTrailingInset: CGFloat = 16
    /// Identity pill: above and below the text, so a taller text grows the pill instead of
    /// touching its edge.
    package static let identityVerticalInset: CGFloat = 4
    package static let avatarSize: CGFloat = 32
    package static let avatarToText: CGFloat = 8
    package static let titleToSubtitle: CGFloat = 2
    /// Each trailing button's width, which is its hit target too; a pill holding one button
    /// is a 44pt circle.
    package static let trailingButtonWidth: CGFloat = 44
    package static let trailingGlyphPointSize: CGFloat = 20
    package static let badgeInset: CGFloat = 1

    /// The one-row layout the call log details screen keeps (v5's measurements,
    /// `CometChatMessageHeader.swift:390-449` on master-v5), where the header is page content
    /// rather than the screen's bar.
    package enum Row {
        package static let minHeight: CGFloat = 50
        package static let verticalInset: CGFloat = 5      // 50 − 40 avatar, split
        package static let edgeInset: CGFloat = 16
        package static let backToAvatar: CGFloat = 12
        package static let avatarSize: CGFloat = 40
        package static let avatarToTitle: CGFloat = 12
        package static let titleToSubtitle: CGFloat = 2
        package static let trailingSpacing: CGFloat = 16
        package static let trailingMaxWidth: CGFloat = 120
        package static let badgeInset: CGFloat = 1
        package static let aiButtonSize: CGFloat = 30
        package static let aiButtonSpacing: CGFloat = 8
        package static let menuButtonSize: CGFloat = 24
        package static let glyphPointSize: CGFloat = 17
    }
}

extension CometChatCallButtonsStyle {
    /// The call buttons inside the trailing pill: each 44pt wide around a 20pt glyph, with no
    /// gap, so they sit on the pill's 44pt grid like the header's own buttons.
    package static let messageHeaderPill: CometChatCallButtonsStyle = {
        let button = CallButtonStyle(
            iconSize: MessageHeaderMetrics.trailingGlyphPointSize,
            buttonPadding: (MessageHeaderMetrics.trailingButtonWidth - MessageHeaderMetrics.trailingGlyphPointSize) / 2)
        return CometChatCallButtonsStyle(voiceCallButtonStyle: button, videoCallButtonStyle: button,
                                         marginBetweenButtons: 0)
    }()
}

// MARK: - Element shape

/// One header element's outline: fully round (a circle or a capsule) when `cornerRadius` is
/// `nil`, else a rounded rectangle whose radius never exceeds half the shorter side.
package struct MessageHeaderElementShape: InsettableShape {
    package var cornerRadius: CGFloat?
    var inset: CGFloat = 0

    package init(cornerRadius: CGFloat?) { self.cornerRadius = cornerRadius }

    package func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        let round = max(0, min(r.width, r.height) / 2)
        let radius = cornerRadius.map { min(max(0, $0 - inset), round) } ?? round
        return RoundedRectangle(cornerRadius: radius, style: .circular).path(in: r)
    }

    package func inset(by amount: CGFloat) -> MessageHeaderElementShape {
        var s = self
        s.inset += amount
        return s
    }
}

/// Draws one element's surface: Liquid Glass where `elementIsMaterial` says so, else the
/// solid fill; then the outline. `GlassRendering` made that call in the resolved style, so
/// `#available` here only unlocks the API.
struct MessageHeaderElementBackground: ViewModifier {
    let style: ResolvedMessageHeaderStyle

    func body(content: Content) -> some View {
        let shape = MessageHeaderElementShape(cornerRadius: style.elementCornerRadius)
        Group {
            if style.elementIsMaterial, #available(iOS 26.0, *) {
                content.glassEffect(.regular, in: shape)
            } else {
                content.background(shape.fill(style.elementFill))
            }
        }
        .overlay {
            if style.elementStrokeWidth > 0 {
                shape.strokeBorder(style.elementStrokeColor, lineWidth: style.elementStrokeWidth)
                    .allowsHitTesting(false)
            }
        }
    }
}

extension View {
    func messageHeaderElement(_ style: ResolvedMessageHeaderStyle) -> some View {
        modifier(MessageHeaderElementBackground(style: style))
    }
}
