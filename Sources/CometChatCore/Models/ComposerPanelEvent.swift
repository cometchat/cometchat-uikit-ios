import Foundation

/// A panel shown or hidden above or below the composer — Android's `ComposerPanelEvent`
/// (`chatuikit-core/…/core/state/MessageComposerUIState.kt:93-122`), the same four cases.
///
/// The store republishes the event system's `ShowPanel` / `HidePanel` for this composer as
/// these (plan §2.3); on Android nothing draws them, and neither toolkit does here.
/// `content` is the event's `Any` — Android's `(Context) -> View` provider, whose real type
/// belongs to a toolkit Core cannot import — so this type is exempt from `Sendable`.
public enum ComposerPanelEvent {
    /// Show `content` in the top panel.
    case showTopPanel(content: Any)
    /// Show `content` in the bottom panel.
    case showBottomPanel(content: Any)
    /// Hide the top panel.
    case closeTopPanel
    /// Hide the bottom panel.
    case closeBottomPanel
}
