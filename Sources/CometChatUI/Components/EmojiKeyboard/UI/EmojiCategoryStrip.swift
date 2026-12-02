import SwiftUI

/// The strip of category icons at the top — v5's geometry (V5K:99-102, :207, :214): 50 tall,
/// 15 in from each side, tabs `screen / 8 × 0.75` wide and 24 tall, 10 apart, template icons
/// tinted unselected / selected, no selected background and no indicator.
///
/// It scrolls the selected tab into view whenever the selection changes — the effect of v5's
/// `didEndDisplaying` (V5K:240-244) — and when it first appears.
struct EmojiCategoryStrip: View {
    let categories: [ChatEmojiCategory]
    let selectedIndex: Int
    let style: ResolvedEmojiKeyboardStyle
    let onTabSelected: (Int) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: EmojiKeyboardMetrics.tabSpacing) {
                    ForEach(categories.indices, id: \.self) { index in
                        EmojiCategoryTab(category: categories[index], isSelected: index == selectedIndex,
                                         style: style) { onTabSelected(index) }
                            .id(index)
                    }
                }
                .padding(.horizontal, EmojiKeyboardMetrics.stripSideInset)
                .frame(height: EmojiKeyboardMetrics.stripHeight)
            }
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(selectedIndex) }
            .onChange(of: selectedIndex) { _, index in
                withAnimation { proxy.scrollTo(index) }
            }
        }
        .frame(height: EmojiKeyboardMetrics.stripHeight)
        .accessibilityElement(children: .contain)
    }
}

/// One tab: the category's icon, aspect-fit in v5's `screen / 8 × 0.75` × 24 cell, the hit area
/// the strip's full height. Announced as a button named after the category, selected or not
/// (Compose `EmojiCategoryTabBar.kt:94-98`).
struct EmojiCategoryTab: View {
    let category: ChatEmojiCategory
    let isSelected: Bool
    let style: ResolvedEmojiKeyboardStyle
    let onClick: () -> Void

    var body: some View {
        Button(action: onClick) {
            Group {
                if let icon = style.icon(for: category) {
                    icon.resizable().renderingMode(.template).scaledToFit()
                } else {
                    Color.clear
                }
            }
            .foregroundStyle(isSelected ? style.selectedCategoryIconTint : style.categoryIconTint)
            .frame(height: style.tabIconSize)
            .containerRelativeFrame(.horizontal) { width, _ in
                EmojiKeyboardMetrics.tabWidth(screenWidth: width)
            }
            .frame(height: EmojiKeyboardMetrics.stripHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: category.name))
        .accessibilityAddTraits(Self.accessibilityTraits(isSelected: isSelected))
        .accessibilityIdentifier(Self.accessibilityIdentifier(for: category))
    }

    /// `cometchat.emojiKeyboard.tab.<id>` — the UIKit toolkit's identifier too.
    static func accessibilityIdentifier(for category: ChatEmojiCategory) -> String {
        "cometchat.emojiKeyboard.tab.\(category.id)"
    }

    /// A button, selected on the current tab.
    static func accessibilityTraits(isSelected: Bool) -> AccessibilityTraits {
        isSelected ? [.isButton, .isSelected] : [.isButton]
    }
}
