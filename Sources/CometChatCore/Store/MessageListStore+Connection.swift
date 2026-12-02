import Foundation

// The UIKit list's `connect()` / `disconnect()` (v5 `CometChatMessageList + Properties.swift`
// `connect()`, `disconnect()`): the store's listeners removed and added again without touching the
// request, the rows or the paging — what v5's view model's `connect` / `disconnect` did. Android's
// view model ties the listeners to its lifecycle and has no such calls; v5's surface keeps them
// (surface.md §2 "imperative").

extension MessageListStore {

    /// Adds the SDK and Kit-bus listeners again for the current chat. Nothing for a seeded store, a
    /// test store without listeners, or before `setUser` / `setGroup`.
    public func connectListeners() {
        guard enableListeners, !isSeeded, user != nil || group != nil else { return }
        removeLocalEventListeners()
        addLocalEventListeners()
        removeListeners()
        addListeners()
    }

    /// Removes the SDK and Kit-bus listeners; the rows stay as they are.
    public func disconnectListeners() {
        guard enableListeners, !isSeeded else { return }
        removeLocalEventListeners()
        removeListeners()
    }
}
