import SwiftUI
import CometChatCore

// The unpin / unsave confirmation (plan §4 state 43, D10). Behaviour is Compose's
// (`CometChatMessageList.kt:2206-2248`): title, body, the action as the confirm and Cancel; no icon;
// not dismissed by a tap outside; the confirm is not destructive. The look is v5's
// `PinSaveConfirmation` (`Shared/Utils/PinSaveConfirmation.swift:51-67`): a system alert, Cancel
// (`.cancel`) and the action (`.default`, the preferred action). A system alert is never dismissed
// by a tap outside, which is Compose's `dismissOnClickOutside = false`.
//
// The feedback (state 44) is the Kit's shared toast — `.cometChatToast` over the store's
// `toast` (`Elements/CometChatToast.swift`); nothing pin / save-specific is drawn for it.

extension View {
    /// Presents `confirmation` — the store's `pinSaveConfirmation` — as the unpin / unsave alert.
    ///
    /// - Parameters:
    ///   - confirmation: What to confirm; `nil` shows nothing.
    ///   - onConfirm: The action was tapped, with the confirmation shown — the store's
    ///     `confirmPinSave(_:)`.
    ///   - onDismiss: The alert went away — Cancel, or after the action — the store's
    ///     `dismissPinSaveConfirmation()`.
    public func cometChatPinSaveConfirmation(_ confirmation: PinSaveConfirmation?,
                                             onConfirm: @escaping (PinSaveConfirmation) -> Void,
                                             onDismiss: @escaping () -> Void) -> some View {
        modifier(PinSaveConfirmationAlert(confirmation: confirmation, onConfirm: onConfirm, onDismiss: onDismiss))
    }
}

struct PinSaveConfirmationAlert: ViewModifier {
    let confirmation: PinSaveConfirmation?
    let onConfirm: (PinSaveConfirmation) -> Void
    let onDismiss: () -> Void

    /// The confirmation on screen, kept while the alert animates away — the binding is cleared
    /// before the tapped button's action runs.
    @State private var shown: PinSaveConfirmation?

    func body(content: Content) -> some View {
        content
            // On its own presenter, so both buttons are drawn in `textPrimary` and the list keeps
            // the host's tint (`cometChatAlertTint`, ENG-57722).
            .background {
                Color.clear
                    .alert(
                        shown?.title ?? "",
                        isPresented: Binding(get: { confirmation != nil }, set: { if !$0 { onDismiss() } })
                    ) {
                        // v5 adds Cancel first; a two-button alert puts the `.cancel` one leading either way.
                        Button(shown?.cancelTitle ?? "", role: .cancel) {}
                            .accessibilityIdentifier("cometchat.pinSaveConfirmation.cancel")
                        // v5's `preferredAction`: the default action, drawn bold.
                        Button(shown?.confirmTitle ?? "") { if let shown { onConfirm(shown) } }
                            .keyboardShortcut(.defaultAction)
                            .accessibilityIdentifier("cometchat.pinSaveConfirmation.confirm")
                    } message: {
                        Text(shown?.body ?? "")
                    }
                    .cometChatAlertTint()
            }
            .onChange(of: confirmation, initial: true) { _, new in if let new { shown = new } }
    }
}
