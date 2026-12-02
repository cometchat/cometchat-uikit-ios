import SwiftUI

/// One set's page: a 4-column grid of stickers — Compose's `StickerGrid`
/// (`StickerGrid.kt:52-76`) in v5's geometry: square cells a quarter of the grid
/// less three 16 pt gaps, 20 between rows, 16 at the sides and 20 on top
/// (V5K:40-51, 231-232, 541-557).
struct StickerGrid: View {
    let stickers: [Sticker]
    let style: ResolvedStickerKeyboardStyle
    let onStickerClick: (Sticker) -> Void

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: StickerKeyboardMetrics.cellSpacing),
              count: StickerKeyboardMetrics.columns)
    }

    var body: some View {
        ScrollView(.vertical) {
            LazyVGrid(columns: columns, spacing: StickerKeyboardMetrics.rowSpacing) {
                // Compose keys by set, name and URL (`:67`); two identical stickers
                // are still two cells, so the position is the identity here.
                ForEach(Array(stickers.enumerated()), id: \.offset) { _, sticker in
                    StickerGridItem(sticker: sticker, style: style) { onStickerClick(sticker) }
                }
            }
            .padding(.horizontal, StickerKeyboardMetrics.gridSideInset)
            .padding(.top, StickerKeyboardMetrics.gridTopInset)
        }
        .scrollIndicators(.hidden)
    }
}

/// One sticker — Compose's `StickerGridItem` (`StickerGrid.kt:89-146`): tapping
/// reports it at once and nothing else; the keyboard stays as it is.
struct StickerGridItem: View {
    let sticker: Sticker
    let style: ResolvedStickerKeyboardStyle
    let onClick: () -> Void

    /// `cometchat_a11y_sticker` unless the sticker has a name (`:96`).
    static func accessibilityLabel(for sticker: Sticker) -> String {
        sticker.name.isEmpty ? CometChatStrings.a11ySticker : sticker.name
    }

    var body: some View {
        Button(action: onClick) {
            StickerImage(url: sticker.url, spinnerSize: .regular) {
                // Compose's error slot (`:132-143`), drawn as v5's: `default-sticker-image`
                // aspect-fit in the cell (`CometChatStickerKeyboardItem.swift:84-97`; spec 18.7).
                style.failedStickerImage
                    .resizable()
                    .scaledToFit()
            }
            .frame(maxWidth: style.stickerItemSize ?? .infinity)
            .aspectRatio(1, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: StickerKeyboardMetrics.cornerRadius))
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Self.accessibilityLabel(for: sticker))
        .accessibilityIdentifier(StickerKeyboardAccessibilityID.sticker)
    }
}
