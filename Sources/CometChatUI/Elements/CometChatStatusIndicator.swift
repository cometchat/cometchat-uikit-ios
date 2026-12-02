import SwiftUI

// MARK: - Status indicator (presence)

/// Hidden from documentation, but **still public API** — visibility is unchanged.
///
/// `docc` crashes extracting symbols for this module when this type is public:
///
///     Fatal error: Symbol with identifier
///     's:7SwiftUI4ViewPAAE22accessibilityDragPoint…::SYNTHESIZED::
///      s:11CometChatUI0aB15StatusIndicatorV' has no reference.
///
/// It is a SwiftDocC bug on a SwiftUI protocol-extension member we never call,
/// synthesized onto this type. Bisected 2026-08-12: `public` triggers it and
/// `internal` does not, the DocC catalogue is irrelevant (it crashes with the
/// catalogue deleted), and Xcode 26.3 and 26.6 both crash — so it is not a
/// version we can wait out. Nothing structural separates this type from the
/// other public elements, which is why the fix is targeted rather than
/// principled.
///
/// This attribute removes it from the documentation graph without touching the
/// API, which is the smallest change that lets the whole module build docs.
/// Revisit when the upstream bug is fixed: delete this and re-add
/// ``CometChatStatusIndicator`` to the catalogue's "Shared elements" topic.
@_documentation(visibility: internal)
public struct CometChatStatusIndicator: View {
    private let isOnline: Bool
    private let ringColor: Color
    /// Defaults to the theme's `success`. Kept overridable because presence sits
    /// on top of arbitrary avatar artwork, and an integrator whose avatars clash
    /// needs a way out that is not "restyle the whole theme".
    private let color: Color?

    public init(isOnline: Bool, ringColor: Color, color: Color? = nil) {
        self.isOnline = isOnline; self.ringColor = ringColor; self.color = color
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    public var body: some View {
        // Was `Color.green` — hardcoded, so it ignored the theme entirely. Same
        // bug as the retry button taking SwiftUI's default accent: an integrator
        // restyling the Kit found this one dot stubbornly iOS-system-green.
        //
        // It is also why three rounds of token changes never moved the audit
        // finding. The failing colour was #34C759, which is not in our palette at
        // all, so nothing done to `success` could affect it.
        //
        // Contrast here is NOT against the page. The dot sits on an avatar, so it
        // is measured against whatever that avatar happens to be — #34C759 on a
        // teal avatar was 1.31:1. The ring is what guarantees separation from
        // arbitrary artwork; the fill now comes from the theme so it is dark
        // enough to hold up on light avatars too.
        Circle().fill(color ?? theme.colors(for: colorScheme).success)
            .frame(width: 12, height: 12)
            .overlay(Circle().stroke(ringColor, lineWidth: 2))
            .opacity(isOnline ? 1 : 0)
            .accessibilityHidden(true)
    }
}

// MARK: - Previews

#Preview("Status indicator") {
    HStack(spacing: 20) {
        CometChatStatusIndicator(isOnline: true, ringColor: .white)
        CometChatStatusIndicator(isOnline: false, ringColor: .white)
    }.padding().background(.white)
}
