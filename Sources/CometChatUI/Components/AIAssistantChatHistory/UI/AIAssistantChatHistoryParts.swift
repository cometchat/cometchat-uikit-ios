import SwiftUI
import CometChatCore

// The chat history's pieces, each v5's look (aiassistantchathistory/plan.md §3.2): the New Chat
// bar, the row, the date header and the shimmer.

/// v5's New Chat bar (V5 `:33-56`, `:208-256`): a 1-pt `strokeDefault` line at the top of the
/// content, then the `plus` glyph (24 pt, `iconTintSecondary`) and "New Chat" (`buttonRegular`,
/// `textPrimary`) 8 apart, at (16, 12) — the line lies over the top of the 12, as v5 pins both to
/// the safe-area top — the list 12 below. **Fixed** — it is not a row and does
/// not scroll (plan §10). Android's row (C `:300-336`) is the behaviour: one tap target.
public struct AIAssistantChatHistoryNewChatBar: View {
    private let style: ResolvedAIAssistantChatHistoryStyle
    private let action: () -> Void

    /// The drawn glyph inside v5's 24-pt box.
    static let glyphSize: CGFloat = 18

    public init(style: ResolvedAIAssistantChatHistoryStyle, action: @escaping () -> Void) {
        self.style = style
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                // v5's image view is 24 pt and aspect-fits the symbol with its own padding, so the
                // glyph draws ~17⅓ pt, centred; an 18-pt resizable symbol draws the same (measured,
                // `ChatHistoryParityTests`).
                style.newChatIcon
                    .resizable().renderingMode(.template).scaledToFit()
                    .frame(width: Self.glyphSize, height: Self.glyphSize)
                    .frame(width: 24, height: 24)
                    .foregroundStyle(style.newChatIconTint)
                    .accessibilityHidden(true)
                Text(CometChatStrings.newChatTitle)
                    .font(style.newChatTextFont)
                    .foregroundStyle(style.newChatTextColor)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .background(style.newChatBackgroundColor)
        .overlay(alignment: .top) {
            Rectangle().fill(style.separatorColor).frame(height: 1)
                .accessibilityHidden(true)
        }
        .accessibilityLabel(CometChatStrings.newChatTitle)
        .accessibilityIdentifier("cometchat.aiAssistantChatHistory.newChat")
    }
}

/// One past conversation — v5's cell (V5C `:15-36`): the text in `bodyRegular` / `textPrimary`,
/// 12 on every side, clear, **two lines** then an ellipsis (V5C `:22`; plan D3 — Android's is one).
public struct AIAssistantChatHistoryListItem: View {
    private let entry: ChatHistoryEntry
    private let style: ResolvedAIAssistantChatHistoryStyle

    /// v5's `numberOfLines`.
    public static let lineLimit = 2

    public init(entry: ChatHistoryEntry, style: ResolvedAIAssistantChatHistoryStyle) {
        self.entry = entry
        self.style = style
    }

    public var body: some View {
        Text(verbatim: entry.text)
            .font(style.itemTextFont)
            .foregroundStyle(style.itemTextColor)
            .lineLimit(Self.lineLimit)
            .truncationMode(.tail)
            .frame(maxWidth: .infinity, minHeight: 20, alignment: .leading)
            .padding(12)
            .background(style.itemBackgroundColor)
            .contentShape(.rect)
    }
}

/// v5's date header (V5 `:462-502`): `caption1Medium`, `textTertiary`, 12 leading, the label 8
/// above the bottom of a 28-pt header. In a plain `List` it pins — Android's sticky header (D4).
/// Its fill defaults to the page, so a pinned header never shows rows through it.
struct AIAssistantChatHistoryDateHeader: View {
    let text: String
    let style: ResolvedAIAssistantChatHistoryStyle
    let fill: Color

    var body: some View {
        Text(verbatim: text)
            .font(style.dateSeparatorTextFont)
            .foregroundStyle(style.dateSeparatorTextColor)
            .padding(.leading, 12)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, minHeight: 28, alignment: .bottomLeading)
            .background(fill)
            .accessibilityAddTraits(.isHeader)
    }
}

/// v5's shimmer row (V5SH): a 22-pt capsule, 60 % of the width, `background3` — **thirty** of
/// them, the View toolkit's count (K `:440`, H20), each Android's 44 pt tall.
public struct AIAssistantChatHistoryShimmer: View {
    private let surface: Color
    /// The View toolkit's 30.
    public static let rowCount = 30

    public init(surface: Color) { self.surface = surface }

    public var body: some View {
        GeometryReader { geometry in
            VStack(alignment: .leading, spacing: 0) {
                ForEach(0..<Self.rowCount, id: \.self) { _ in
                    Capsule().fill(surface)
                        .frame(width: geometry.size.width * 0.6, height: 22)
                        .padding(.horizontal, 12)
                        .frame(height: 44, alignment: .leading)
                }
            }
        }
        .padding(.top, 12)
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CometChatStrings.audioLoadingAccessibility)
        .accessibilityIdentifier("cometchat.aiAssistantChatHistory.shimmer")
    }
}
