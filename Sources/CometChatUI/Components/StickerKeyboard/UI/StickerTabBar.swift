import SwiftUI

/// The row of set icons under the grid — Compose's `StickerTabBar`
/// (`StickerTabBar.kt:54-91`) in v5's geometry: 49 tall, 20 in from the leading
/// edge, 32 pt icons 20 apart (V5K:22-37, 220-223, 549-557). No tab is marked as
/// selected — v5 has no indicator, so Android's bar (`:162-171`) is not drawn
/// (appearance spec 18.4, "v5 wins").
///
/// It scrolls the selected tab into view whenever the selection changes, and when
/// it first appears (`:67-71`).
struct StickerTabBar: View {
    let stickerSets: [StickerSet]
    let selectedIndex: Int
    let style: ResolvedStickerKeyboardStyle
    let onTabSelected: (Int) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: StickerKeyboardMetrics.tabSpacing) {
                    ForEach(stickerSets.indices, id: \.self) { index in
                        StickerTabItem(stickerSet: stickerSets[index],
                                       isSelected: index == selectedIndex,
                                       style: style) { onTabSelected(index) }
                            .id(index)
                    }
                }
                .padding(.leading, StickerKeyboardMetrics.tabBarLeadingInset)
                .frame(height: StickerKeyboardMetrics.tabBarHeight)
            }
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(selectedIndex, anchor: .leading) }
            .onChange(of: selectedIndex) { _, index in
                withAnimation { proxy.scrollTo(index, anchor: .leading) }
            }
        }
        .frame(height: StickerKeyboardMetrics.tabBarHeight)
    }
}

/// One tab — Compose's `StickerTabItem` (`StickerTabBar.kt:106-173`): the set's
/// icon, a spinner while it loads, a `background3` square if it fails — v5's look, with
/// no selection bar (spec 18.4). Announced as a selected-or-not tab named
/// `cometchat_a11y_sticker_set` (`:113-124`).
struct StickerTabItem: View {
    let stickerSet: StickerSet
    let isSelected: Bool
    let style: ResolvedStickerKeyboardStyle
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            // v5 centres the icon in the 49-pt bar (V5K:22-37, 549).
            StickerImage(url: stickerSet.iconURL, spinnerSize: .small) {
                RoundedRectangle(cornerRadius: StickerKeyboardMetrics.cornerRadius)
                    .fill(style.failedTabIconColor)
            }
            .frame(width: style.tabIconSize, height: style.tabIconSize)
            .clipShape(RoundedRectangle(cornerRadius: StickerKeyboardMetrics.cornerRadius))
            .frame(height: StickerKeyboardMetrics.tabBarHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CometChatStrings.a11yStickerSet(stickerSet.name))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
        .accessibilityIdentifier(StickerKeyboardAccessibilityID.tab)
    }
}
