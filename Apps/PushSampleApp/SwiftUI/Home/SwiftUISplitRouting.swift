import SwiftUI
import AppSupport
import CometChatSwiftUI

// iPad: what the home opens goes to the split's detail column — AppSupport's `splitDetail(open:)` /
// `splitDestination(item:route:destination:)` with this app's routes. The home (SwiftUIHome.swift)
// sets `splitDetail` on iPad; with no split — every iPhone — the destinations push.

/// What the detail column shows.
enum SplitRoute: Hashable {
    /// A chat — or, for a search hit inside a thread, that thread (`ChatTarget.threadParent`).
    case chat(ChatTarget)
    case callLog(OpenedCallLog)
}

/// The screen for a route, at the root of the detail column. `onClose` is its back button's —
/// shown only once the split has collapsed (`appSplitShowsBack`).
struct SplitRouteScreen: View {
    let route: SplitRoute
    let onClose: () -> Void

    var body: some View {
        switch route {
        case .chat(let target):
            if let parent = target.threadParent {
                ThreadScreen(parent: parent, target: ChatTarget.thread(parent, in: target),
                             goToMessageID: target.messageID, onClose: onClose)
            } else {
                ChatScreen(target: target, onClose: onClose)
            }
        case .callLog(let opened):
            CometChatCallLogDetails(callLog: opened.log,
                                    onError: { print("call log details error:", $0.message) })
        }
    }
}

extension View {
    /// A chat opened from the sidebar — the common case of `splitDestination(item:route:destination:)`.
    func chatDestination(item: Binding<ChatTarget?>) -> some View {
        splitDestination(item: item, route: SplitRoute.chat) { ChatScreen(target: $0) }
    }
}
