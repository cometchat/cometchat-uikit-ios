import SwiftUI
import CometChatSwiftUI
import CometChatSDK

/// The thread screen's top-bar bell — **the Sample's own**, as every Kotlin app builds its own (MAK
/// `:300-350`; SAK `:269-319`): the Kit ships no public bell. Built over Core's
/// public API only — `CometChatThreadSubscription`, `CometChatEvents.threadEvents`, the Kit's strings —
/// with v5's look: `bell` / `bell.slash` in `iconTintPrimary` / `iconTintHighlight`, 24 pt in a 44 pt
/// hit area. The UIKit twin is `ThreadBarBellButton`.
struct ThreadBarBell: View {
    let parent: BaseMessage
    @Binding var toast: CometChatToastMessage?
    @State private var subscribed: Bool
    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    init(parent: BaseMessage, toast: Binding<CometChatToastMessage?>) {
        self.parent = parent
        _toast = toast
        // Off the message, never a cache (MAK `:308-309`).
        _subscribed = State(initialValue: parent.threadSubscribed)
    }

    var body: some View {
        let c = theme.colors(for: colorScheme)
        // The gate, else nothing (MAK `:303-306`).
        if CometChatThreadSubscription.isAvailableForThread(parent) {
            Button { Task { await toggle() } } label: {
                Image(systemName: subscribed ? "bell.slash" : "bell")
                    .font(.system(size: 17))
                    .foregroundStyle(subscribed ? c.iconTintHighlight : c.iconTintPrimary)
                    .frame(width: 24, height: 24)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(subscribed ? CometChatStrings.threadMute : CometChatStrings.threadUnmute)
            // Any surface's toggle — the strip's, the list's menu, another screen (MAK `:328-338`).
            .task(id: parent.id) {
                for await event in CometChatEvents.shared.threadEvents {
                    guard case let .subscriptionChanged(id, value) = event, id == parent.id else { continue }
                    parent.threadSubscribed = value         // stamp the held parent (MAK `:334`)
                    subscribed = value
                }
            }
        }
    }

    /// Core owns the debounce, the in-flight lock, the optimistic publish and the revert; the
    /// optimistic flip reaches this bell through the bus above (MAK `:312-313`).
    private func toggle() async {
        guard let result = await CometChatThreadSubscription.toggle(parent, currentlySubscribed: subscribed)
        else { return }                                      // refused — nothing, as the strip
        switch result {
        case .success(_, let now):
            toast = CometChatToastMessage(now ? CometChatStrings.threadSubscribedToast
                                              : CometChatStrings.threadUnsubscribedToast)
        case .failure:
            toast = CometChatToastMessage(CometChatStrings.threadSubscriptionFailed)
        @unknown default:
            break
        }
    }
}
