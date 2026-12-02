import SwiftUI

/// Sparse overrides for the call screen's own chrome — the little the Kit draws around the
/// Calls SDK's view. The properties are Compose's `CometChatOngoingCallStyle` (CGS:26-30). The
/// background is v5's — the screen's `backgroundColor03`, which follows the theme (WS-07 OG-1) —
/// and the spinner, which v5 did not have, takes the theme's `primary`. The failure line's two
/// properties are iOS's, for the failure state Android does not have (CA40).
public struct CometChatOngoingCallStyle: Equatable, Sendable {
    public var backgroundColor: Color?
    public var progressIndicatorColor: Color?
    public var cornerRadius: CGFloat?
    public var strokeWidth: CGFloat?
    public var strokeColor: Color?
    public var failureTextColor: Color?
    public var failureTextFont: Font?

    public init(backgroundColor: Color? = nil, progressIndicatorColor: Color? = nil,
                cornerRadius: CGFloat? = nil, strokeWidth: CGFloat? = nil, strokeColor: Color? = nil,
                failureTextColor: Color? = nil, failureTextFont: Font? = nil) {
        self.backgroundColor = backgroundColor; self.progressIndicatorColor = progressIndicatorColor
        self.cornerRadius = cornerRadius; self.strokeWidth = strokeWidth; self.strokeColor = strokeColor
        self.failureTextColor = failureTextColor; self.failureTextFont = failureTextFont
    }
}

package struct ResolvedOngoingCallStyle {
    public let backgroundColor: Color
    public let progressIndicatorColor: Color
    public let cornerRadius: CGFloat, strokeWidth: CGFloat, strokeColor: Color
    public let failureTextColor: Color, failureTextFont: Font

    public init(_ s: CometChatOngoingCallStyle, theme: CometChatTheme, colorScheme: ColorScheme) {
        let c = theme.colors(for: colorScheme); let t = theme.typography
        backgroundColor = s.backgroundColor ?? c.background3                     // v5 `backgroundColor03` (OG-1)
        progressIndicatorColor = s.progressIndicatorColor ?? c.primary          // v5 had none: `primary` (OG-1)
        cornerRadius = s.cornerRadius ?? 0                                      // CGS:52
        strokeWidth = s.strokeWidth ?? 0                                        // CGS:53
        strokeColor = s.strokeColor ?? .clear                                   // CGS:54
        failureTextColor = s.failureTextColor ?? c.textPrimary                  // reads on `background3`
        failureTextFont = s.failureTextFont ?? t.bodyRegular
    }
}

extension CometChatOngoingCallStyle {
    /// The style without its container stroke and corners — the connected screen draws those
    /// around the whole screen (``OngoingCallScreenFrame``), so the chrome must not draw them again.
    package var withoutContainer: CometChatOngoingCallStyle {
        var copy = self
        copy.cornerRadius = nil; copy.strokeWidth = nil; copy.strokeColor = nil
        return copy
    }
}
