import UIKit

/// The text view's edit menu with formatting — Compose's `RichTextSelectionToolbar`
/// (`RichTextSelectionToolbar.kt`), which keeps the system items (Cut, Copy, Paste,
/// Select All) and adds Bold, Italic, Strikethrough and Code after them.
///
/// Copied as Compose has it (android-bugs #44, #65): the four items are added
/// **unconditionally** — whatever `enabledFormats` holds, and whether or not the format
/// can apply here (the editor ignores an incompatible toggle) — with **hard-coded
/// English** titles (`RichTextSelectionToolbar.kt:62-65`). The composer installs it
/// whenever `enabledFormats` is non-empty, whatever `enableRichTextFormatting` says
/// (MC:2398).
enum RichTextSelectionMenu {

    /// The four items, in Compose's order (`RichTextSelectionToolbar.kt:62-65`).
    static let items: [(title: String, format: RichTextFormat)] = [
        ("Bold", .bold),
        ("Italic", .italic),
        ("Strikethrough", .strikethrough),
        ("Code", .inlineCode),
    ]

    /// The system's suggested items first, then the formatting items (Compose adds its
    /// items with order 10–13, after the defaults' 0–3).
    @MainActor
    static func menu(suggestedActions: [UIMenuElement],
                     onFormat: @escaping (RichTextFormat) -> Void) -> UIMenu {
        let formatting = items.map { item in
            UIAction(title: item.title) { _ in onFormat(item.format) }
        }
        return UIMenu(children: suggestedActions + formatting)
    }
}
