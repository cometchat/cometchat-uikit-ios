import Foundation

// The multi-line composer's strings — Android's keys and translations (chatuikit-compose
// `values*/strings.xml` at ff3d94b42), used by `MultilineButtonRow.kt:81`. A file of its
// own so the composer's parallel branches do not collide in `CometChatStrings.swift`.

extension CometChatStrings {
    /// The second row of the multi-line layout, read as one group, "Composer action buttons" —
    /// `cometchat_a11y_composer_action_buttons`.
    public static var composerActionButtons: String {
        s("cometchat_a11y_composer_action_buttons", "Composer action buttons")
    }
}
