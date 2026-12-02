import UIKit

/// The UIKit toolkit's system alerts (ENG-57723), the twin of the SwiftUI toolkit's
/// `cometChatAlertTint()`.
///
/// A `UIAlertController` draws its non-destructive buttons in its view's tint, which it inherits
/// from the presenting window: system blue in an app that sets none, the brand colour under a
/// window tinted `primary` (v5's apps). No theme token names an alert colour, so the Kit's alerts
/// set their own: the theme's `textPrimary`, the light / dark pair the alert's trait collection
/// resolves, whatever the host's tint. Destructive buttons keep the system red of their style.
enum CometChatAlert {

    /// An alert whose non-destructive buttons are `theme.textPrimary`, in light and in dark. The
    /// caller adds its actions and presents it as before.
    @MainActor
    static func controller(title: String?, message: String?, style: UIAlertController.Style,
                           theme: CometChatUIKitTheme) -> UIAlertController {
        let alert = UIAlertController(title: title, message: message, preferredStyle: style)
        alert.view.tintColor = theme.textPrimary
        return alert
    }
}
