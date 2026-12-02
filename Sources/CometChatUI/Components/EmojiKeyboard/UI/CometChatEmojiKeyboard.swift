import SwiftUI

// The pure emoji keyboard: renders the store's values and reports taps and scrolls. No SDK,
// no file — the connected `CometChatSwiftUI.CometChatEmojiKeyboard` owns the store
// (emojikeyboard/CometChatUI.md).
//
// Behaviour is the Kotlin View toolkit's `EmojiKeyBoardView` where Compose differs; appearance
// is v5's keyboard — strip at the top, 30 pt glyphs in as many columns as fit.

/// A categorised emoji picker: a strip of eight category icons at the top whose selection
/// follows the scroll, over one vertical scroller of sections.
///
/// ```swift
/// CometChatEmojiKeyboard(uiState: .content,
///                        categories: categories,
///                        selectedCategoryIndex: selected,
///                        onClick: { react(with: $0.emoji) },
///                        onCategorySelected: { selected = $0 },
///                        onLastVisibleCategoryChanged: { selected = $0 })
/// ```
///
/// The keyboard fills the space it is given; the message list presents it in a 400 pt sheet
/// (``EmojiKeyboardMetrics/sheetHeight``).
public struct CometChatEmojiKeyboard: View {

    // Data
    let uiState: EmojiKeyboardUIState
    let categories: [ChatEmojiCategory]
    let selectedCategoryIndex: Int
    // Style
    let style: CometChatEmojiKeyboardStyle
    // Callbacks
    let onClick: ((ChatEmoji) -> Void)?
    let onLongClick: ((ChatEmoji) -> Void)?
    let onCategorySelected: ((Int) -> Void)?
    let onLastVisibleCategoryChanged: ((Int) -> Void)?

    /// Creates a keyboard that draws the given state and reports taps; it holds no data of
    /// its own.
    ///
    /// - Parameters:
    ///   - uiState: what to show — the store's `uiState`. `.loading` draws nothing.
    ///   - categories: the categories, in order; one tab and one section each.
    ///   - selectedCategoryIndex: the highlighted tab. The strip scrolls it into view.
    ///   - style: the keyboard's appearance.
    ///   - onClick: an emoji was tapped. The keyboard neither closes nor reacts.
    ///   - onLongClick: an emoji was long-pressed.
    ///   - onCategorySelected: a tab was tapped — the category to select. Unless the grid is
    ///     scrolling, the keyboard also scrolls that category to the top (Kotlin, EK14).
    ///   - onLastVisibleCategoryChanged: the grid scrolled and its last visible category
    ///     changed — the tab to select (Kotlin, EK13).
    public init(
        uiState: EmojiKeyboardUIState,
        categories: [ChatEmojiCategory] = [],
        selectedCategoryIndex: Int = 0,
        style: CometChatEmojiKeyboardStyle = .init(),
        onClick: ((ChatEmoji) -> Void)? = nil,
        onLongClick: ((ChatEmoji) -> Void)? = nil,
        onCategorySelected: ((Int) -> Void)? = nil,
        onLastVisibleCategoryChanged: ((Int) -> Void)? = nil
    ) {
        self.uiState = uiState
        self.categories = categories
        self.selectedCategoryIndex = selectedCategoryIndex
        self.style = style
        self.onClick = onClick
        self.onLongClick = onLongClick
        self.onCategorySelected = onCategorySelected
        self.onLastVisibleCategoryChanged = onLastVisibleCategoryChanged
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @State private var scroll = EmojiScrollModel()

    var resolved: ResolvedEmojiKeyboardStyle {
        .init(style, theme: theme, colorScheme: colorScheme)
    }

    /// What the body draws, as a value so tests can read it. Not a `switch` in `body`: the
    /// selection changes on every scroll, and both states share one view tree.
    enum Region: Equatable {
        case nothing, content
    }

    var region: Region { uiState == .loading ? .nothing : .content }

    /// The categories the strip and grid draw: none while loading.
    var shownCategories: [ChatEmojiCategory] { region == .content ? categories : [] }

    /// The strip over the grid, on the keyboard's background, inside its border.
    public var body: some View {
        let s = resolved
        let shown = shownCategories
        let shape = RoundedRectangle(cornerRadius: s.cornerRadius)
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                EmojiCategoryStrip(categories: shown, selectedIndex: selectedCategoryIndex, style: s) { index in
                    // Tab → scroll (KV:121-124): to the category's top, unless the grid is moving.
                    if let section = EmojiScrollSync.sectionToScroll(tapped: index, isScrolling: scroll.isScrolling,
                                                                     current: selectedCategoryIndex) {
                        proxy.scrollTo(EmojiSectionID(index: section), anchor: .top)
                    }
                    onCategorySelected?(index)
                }
                if let separator = s.separatorColor {
                    Rectangle().fill(separator).frame(height: 1)
                }
                EmojiSectionGrid(categories: shown, style: s, model: scroll,
                                 onClick: { onClick?($0) },
                                 onLongClick: { onLongClick?($0) },
                                 onLastVisibleSection: { section in
                                     // Scroll → tab (KV:114-116): the last visible category.
                                     guard EmojiScrollSync.tabToSelect(lastVisibleSection: section,
                                                                       current: selectedCategoryIndex) != nil
                                     else { return }
                                     onLastVisibleCategoryChanged?(section)
                                 })
            }
            .onAppear {
                // A keyboard that opens on a later category shows it — the seeded stories 2, 3.
                if selectedCategoryIndex > 0, shown.indices.contains(selectedCategoryIndex) {
                    proxy.scrollTo(EmojiSectionID(index: selectedCategoryIndex), anchor: .top)
                }
            }
        }
        .background(s.backgroundColor)
        .clipShape(shape)
        .overlay {
            if s.strokeWidth > 0 { shape.strokeBorder(s.strokeColor, lineWidth: s.strokeWidth) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Previews

#Preview("Emoji keyboard") {
    VStack(spacing: 0) {
        Spacer(minLength: 0)
        CometChatEmojiKeyboard(uiState: .content, categories: ChatEmojiCategory.samples)
            .frame(height: EmojiKeyboardMetrics.sheetHeight)
    }
}
