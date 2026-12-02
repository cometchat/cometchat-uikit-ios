import Foundation

// The list's toasts (plan §4, state 44) — shared by the thread-subscription option and the pin /
// save actions. Android shows each from the list with `Toast.makeText(…, LENGTH_SHORT)` (Compose
// `CometChatMessageList.kt:1008`; Kotlin `CometChatMessageList.kt:4048`); here the store publishes
// the value in ``MessageListStore/toast`` and each toolkit presents it — SwiftUI through
// `.cometChatToast(_:)`, UIKit through `CometChatToast` (CometChatUI.md §2).

extension MessageListStore {

    /// Shows `text` as the list's toast, replacing the one showing — a new value each time, so the
    /// same text twice restarts the timer, as a second Android toast would show again.
    public func showToast(_ text: String) {
        toast = CometChatToastMessage(text)
    }

    /// The toast has been shown and dismissed — the presenter clears it.
    public func clearToast() {
        toast = nil
    }
}
