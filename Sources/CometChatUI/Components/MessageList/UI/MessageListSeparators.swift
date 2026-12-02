import SwiftUI
import CometChatCore

/// The date between days — v5's `CometChatDate` pill: the label padded `p1` / `p2`, centred in
/// v5's 40 pt section footer (`CometChatMessageList.swift:1571-1595`, `:2275-2277`). The same view
/// draws the sticky date over the list, as Compose draws both from one style
/// (`MessageListHelpers.kt:63-103`, `:428-468`).
///
/// Dynamic Type: the font scales (`CometChatTypeScale`) and 40 pt is a minimum, not v5's fixed
/// height, so a large size grows the row instead of overflowing it; no line limit, so nothing
/// truncates (CometChatUI.md §2.1).
struct DateSeparatorView: View {
    let label: String
    let style: ResolvedDateSeparatorStyle
    /// What VoiceOver reads: Compose's English description (android-bugs.md L83).
    let accessibilityText: String
    /// The list's `chromeBackgroundIsMaterial` (plan D7): a separator is chrome and follows the
    /// container, so on the glass path the pill is Liquid Glass and the style's background and
    /// border are not drawn — the composer's rule for its container (`ComposerContainerBackground`).
    var material = false

    var body: some View {
        Text(label)
            .font(style.font)
            .foregroundStyle(style.textColor)
            .multilineTextAlignment(.center)
            .padding(.vertical, 4)      // p1
            .padding(.horizontal, 8)    // p2
            .background { pill }
            .frame(maxWidth: .infinity, minHeight: 40)     // v5's footer height
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
            .accessibilityAddTraits(.isHeader)
    }

    /// Glass where `GlassRendering` says so (`material`); otherwise v5's filled, stroked pill.
    @ViewBuilder private var pill: some View {
        let shape = RoundedRectangle(cornerRadius: style.cornerRadius)
        if material, #available(iOS 26.0, *) {
            shape.fill(.clear).glassEffect(.regular, in: shape)
        } else {
            shape.fill(style.backgroundColor)
                .overlay { shape.strokeBorder(style.borderColor, lineWidth: style.borderWidth) }
        }
    }
}

/// The "New" separator before the first unread message — v5's `UnreadSeparatorCell`: line ·
/// label · line, 8 apart, inset `p4` at the sides and the style's padding above and below
/// (`UnreadMessageSeparatorCell.swift:35-52`). Compose's layout is the same row
/// (`MessageListHelpers.kt:483-523`); its 5 dp insets are not taken — v5 governs the look.
///
/// The description is Compose's, declared on the row's content inside its vertical padding
/// (`MessageListHelpers.kt:488`, `:494`), so the accessibility element is the label's own height —
/// well under a touch target, on both platforms: Compose adds no `minimumInteractiveComponentSize`
/// to a row that is not clickable, and v5's cell leaves the bare `UILabel` as the element
/// (`UnreadMessageSeparatorCell.swift:13-18`, `:34-48`). Copied, not enlarged (android-bugs L300).
struct UnreadSeparatorView: View {
    let style: ResolvedUnreadSeparatorStyle

    var body: some View {
        HStack(spacing: 8) {
            Rectangle().fill(style.lineColor).frame(height: style.lineHeight)
            Text(CometChatStrings.newMessagesSeparator)
                .font(style.font)
                .foregroundStyle(style.textColor)
                .fixedSize()
            Rectangle().fill(style.lineColor).frame(height: style.lineHeight)
        }
        .padding(.horizontal, 16)                   // p4
        .padding(.vertical, style.verticalPadding)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CometChatStrings.newMessagesSeparatorAccessibilityLabel)
    }
}

/// The loading state: alternating incoming and outgoing bubble shapes — Android's
/// `CometChatMessageListShimmer` (`MessageListHelpers.kt:114-125`).
struct MessageListShimmer: View {
    let surface: Color

    private let rows: [(outgoing: Bool, width: CGFloat, height: CGFloat)] = [
        (false, 220, 56), (true, 180, 40), (false, 260, 72), (true, 140, 40),
        (false, 200, 40), (true, 240, 56), (false, 160, 40), (true, 210, 72),
    ]

    var body: some View {
        VStack(spacing: 8) {
            Spacer(minLength: 0)
            ForEach(rows.indices, id: \.self) { i in
                let row = rows[i]
                HStack {
                    if row.outgoing { Spacer(minLength: 0) }
                    RoundedRectangle(cornerRadius: 12).fill(surface)
                        .frame(width: row.width, height: row.height)
                    if !row.outgoing { Spacer(minLength: 0) }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CometChatStrings.loadingMessages)
    }
}
