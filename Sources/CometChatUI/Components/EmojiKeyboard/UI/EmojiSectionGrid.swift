import SwiftUI
import Observation

/// A grid section's scroll identity — its own type, so a `ScrollViewReader` above both the strip
/// and the grid never confuses a section with a tab.
struct EmojiSectionID: Hashable {
    let index: Int
}

/// The grid's scroll state, in one small model written by modifiers that build nothing
/// (traps.md: per-row `@State` written from scroll callbacks hangs a list). Every write is
/// guarded — `@Observable` notifies on every set.
@MainActor
@Observable
final class EmojiScrollModel {
    /// Whether the grid is moving — Kotlin's `isScrolling` (`SCROLL_STATE_IDLE` or not).
    private(set) var isScrolling = false
    /// The measured section-header height; 30 until Dynamic Type grows it.
    private(set) var headerHeight = EmojiKeyboardMetrics.headerHeight

    func setScrolling(_ value: Bool) {
        if isScrolling != value { isScrolling = value }
    }

    func setHeaderHeight(_ value: CGFloat) {
        if value > 0, abs(headerHeight - value) > 0.5 { headerHeight = value }
    }
}

/// The vertical scroller of sections — one per category: a 30 pt header, then the category's
/// emojis in as many 30 pt columns as fit, 10 apart, inset (5, 15, 5, 15) (V5K:203-238).
///
/// Reports the last visible section on every geometry change (Kotlin's `onScrolled`, EK13); the
/// value only reaches the callback when it changes.
struct EmojiSectionGrid: View {
    let categories: [ChatEmojiCategory]
    let style: ResolvedEmojiKeyboardStyle
    let model: EmojiScrollModel
    let onClick: (ChatEmoji) -> Void
    let onLongClick: (ChatEmoji) -> Void
    let onLastVisibleSection: (Int) -> Void

    var body: some View {
        let counts = categories.map(\.emojis.count)
        ScrollView(.vertical) {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(categories.indices, id: \.self) { section in
                    EmojiSection(category: categories[section], style: style, model: model,
                                 onClick: onClick, onLongClick: onLongClick)
                        .id(EmojiSectionID(index: section))
                }
            }
        }
        .onScrollPhaseChange { _, phase in
            model.setScrolling(phase != .idle)
        }
        .onScrollGeometryChange(for: Int.self) { geometry in
            EmojiScrollSync.lastVisibleSection(
                counts: counts, width: geometry.containerSize.width,
                visibleMaxY: geometry.visibleRect.maxY - geometry.contentInsets.bottom,
                headerHeight: model.headerHeight)
        } action: { _, section in
            guard !counts.isEmpty else { return }
            onLastVisibleSection(section)
        }
        .frame(maxHeight: .infinity)
    }
}

/// One category: its name, then its grid.
struct EmojiSection: View {
    let category: ChatEmojiCategory
    let style: ResolvedEmojiKeyboardStyle
    let model: EmojiScrollModel
    let onClick: (ChatEmoji) -> Void
    let onLongClick: (ChatEmoji) -> Void

    private static let columns = [GridItem(.adaptive(minimum: EmojiKeyboardMetrics.cellSize),
                                           spacing: EmojiKeyboardMetrics.cellSpacing)]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // The name verbatim — "symbols" lower-case (EK6). Grows with Dynamic Type and never
            // truncates (scales down to three quarters first).
            Text(verbatim: category.name)
                .font(style.categoryTextStyle)
                .foregroundStyle(style.categoryTextColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.leading, EmojiKeyboardMetrics.headerLeadingInset)
                .frame(maxWidth: .infinity, minHeight: EmojiKeyboardMetrics.headerHeight, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { model.setHeaderHeight($0) }
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(Self.headerIdentifier(for: category))

            LazyVGrid(columns: Self.columns, spacing: EmojiKeyboardMetrics.cellSpacing) {
                ForEach(category.emojis) { emoji in
                    EmojiCell(emoji: emoji, onClick: { onClick(emoji) }, onLongClick: { onLongClick(emoji) })
                }
            }
            .padding(EmojiKeyboardMetrics.gridInsets)
        }
    }

    /// `cometchat.emojiKeyboard.header.<id>` — the UIKit toolkit's identifier too.
    static func headerIdentifier(for category: ChatEmojiCategory) -> String {
        "cometchat.emojiKeyboard.header.\(category.id)"
    }
}

/// One emoji: the glyph at the 30 pt system font in a 30 × 30 cell — fixed, not Dynamic Type
/// (v5, V5K:289). Always tappable (Kotlin's per-cell listener); a long press reports too.
struct EmojiCell: View {
    let emoji: ChatEmoji
    let onClick: () -> Void
    let onLongClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            Text(verbatim: emoji.emoji)
                .font(.system(size: EmojiKeyboardMetrics.glyphPointSize))
                .frame(width: EmojiKeyboardMetrics.cellSize, height: EmojiKeyboardMetrics.cellSize)
                // The 40 pt pitch is the hit area.
                .contentShape(Rectangle().inset(by: -EmojiKeyboardMetrics.cellSpacing / 2))
        }
        .buttonStyle(.plain)
        .onLongPressGesture(perform: onLongClick)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: emoji.emoji))
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier(Self.accessibilityIdentifier(for: emoji))
    }

    /// `cometchat.emojiKeyboard.emoji.<glyph>` — the UIKit toolkit's identifier too. XCUI taps by
    /// this, never by the glyph (traps.md).
    static func accessibilityIdentifier(for emoji: ChatEmoji) -> String {
        "cometchat.emojiKeyboard.emoji.\(emoji.emoji)"
    }
}
