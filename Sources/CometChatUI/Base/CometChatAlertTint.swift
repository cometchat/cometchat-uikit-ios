import SwiftUI

// The Kit's confirmation alerts are native `.alert`s. SwiftUI draws an alert's buttons in the tint
// of the view that presents it, so a host's root `.tint(…)` (MasterApp's `primary`) turned Cancel
// purple, and with no tint at all Cancel took the system blue. No theme token names an alert
// colour; the Kit's decision (ENG-57722) is that every non-destructive button — Cancel, OK, the
// default action — is drawn in the theme's `textPrimary`. A destructive button keeps its role's red.

/// Draws the buttons of an alert this view presents in the theme's `textPrimary`.
///
/// Apply it to the view that presents the alert and to nothing else: each Kit alert hangs on a
/// clear presenter in its screen's background, so the tint reaches only the alert's buttons and
/// the screen's own controls keep the host's tint.
///
/// ```swift
/// content.background {
///     Color.clear
///         .alert(title, isPresented: $shown) { … }
///         .cometChatAlertTint()
/// }
/// ```
struct CometChatAlertTint: ViewModifier {
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        content.tint(Self.color(theme, colorScheme))
    }

    /// The colour of an alert's non-destructive buttons.
    static func color(_ theme: CometChatTheme, _ scheme: ColorScheme) -> Color {
        theme.colors(for: scheme).textPrimary
    }
}

extension View {
    /// Draws the non-destructive buttons of the alerts this view presents in the theme's
    /// `textPrimary`, whatever tint the host sets — see ``CometChatAlertTint``.
    package func cometChatAlertTint() -> some View {
        modifier(CometChatAlertTint())
    }
}
