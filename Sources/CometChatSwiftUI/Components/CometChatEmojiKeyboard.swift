import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif

/// **The connected emoji keyboard** — Compose's `CometChatEmojiKeyboard`
/// (`chatuikit-compose/…/emojikeyboard/ui/CometChatEmojiKeyboard.kt:49-54`), with the Kotlin
/// View toolkit's behaviour where the two differ.
///
/// Owns a ``CometChatEmojiKeyboardStore`` (or is given one), loads the bundled emoji set when it
/// appears — at once when the cache is warm — and renders the pure
/// `CometChatUI.CometChatEmojiKeyboard` with the store's values. All appearance lives in the
/// pure layer.
///
/// ```swift
/// CometChatEmojiKeyboard(onClick: { emoji in
///     react(with: emoji)            // the keyboard neither closes nor reacts itself
/// })
/// .presentationDetents([.height(400)])
/// ```
///
/// ## Android's behaviour, copied
///
/// - Scrolling selects the tab of the **last** visible category (android-bugs.md EK13).
/// - A tab tap while the grid is still moving only recolours the tab (EK14).
/// - A failed parse leaves the keyboard blank: there is no error state and no `onError` (EK16).
public struct CometChatEmojiKeyboard: View {

    @State private var store: CometChatEmojiKeyboardStore

    private let style: CometChatEmojiKeyboardStyle
    private let onClick: ((String) -> Void)?
    private let onLongClick: ((String) -> Void)?

    /// Compose's four parameters, less `modifier`, plus the store.
    ///
    /// - Parameters:
    ///   - store: inject one to seed state, share it, or supply a subclass. By default the
    ///     keyboard makes its own over the bundled emoji set, and starts it when it appears.
    ///   - style: the keyboard's appearance.
    ///   - onClick: an emoji was tapped — the glyph, as Compose hands it back.
    ///   - onLongClick: an emoji was long-pressed.
    public init(
        store: CometChatEmojiKeyboardStore? = nil,
        style: CometChatEmojiKeyboardStyle = .init(),
        onClick: ((String) -> Void)? = nil,
        onLongClick: ((String) -> Void)? = nil
    ) {
        // Never loads here: `State(wrappedValue:)` keeps only the first initialiser's store,
        // and the store starts in `.task`.
        _store = State(wrappedValue: store ?? CometChatEmojiKeyboardStore())
        self.style = style
        self.onClick = onClick
        self.onLongClick = onLongClick
    }

    /// The pure keyboard over the store's values; sets the store's handlers and starts it
    /// when it appears.
    public var body: some View {
        CometChatUI.CometChatEmojiKeyboard(
            uiState: store.uiState,
            categories: store.categories,
            selectedCategoryIndex: store.selectedCategoryIndex,
            style: style,
            onClick: { store.onEmojiClicked($0) },
            onLongClick: { store.onEmojiLongClicked($0) },
            onCategorySelected: { store.selectCategory($0) },
            onLastVisibleCategoryChanged: { store.categoryScrolledIntoView(lastVisible: $0) }
        )
        .task {
            Self.apply(onClick: onClick, onLongClick: onLongClick, to: store)
            store.start()
        }
    }

    /// Compose passes its callbacks straight through (CK:136-137): the store's handlers are
    /// set as given, `nil` included, unwrapped to the glyph.
    static func apply(onClick: ((String) -> Void)?, onLongClick: ((String) -> Void)?,
                      to store: CometChatEmojiKeyboardStore) {
        store.onClick = onClick.map { callback in { callback($0.emoji) } }
        store.onLongClick = onLongClick.map { callback in { callback($0.emoji) } }
    }
}
