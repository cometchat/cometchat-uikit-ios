import Foundation

/// How the composer lays out its input and buttons — Android's `ComposerLayoutMode`
/// (`chatuikit-core/…/core/domain/model/ComposerLayoutMode.kt`).
public enum ComposerLayoutMode: CaseIterable, Hashable, Sendable {
    /// One row: the input and the buttons share it. The default.
    case singleLine
    /// Two rows: the full-width input, then the buttons, `Aa` and send; `Aa` swaps the
    /// second row for the formatting toolbar and a close button.
    case multiLine
}
