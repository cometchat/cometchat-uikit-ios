import SwiftUI
import UIKit
import CometChatCore

/// Hosts the view the Calls SDK draws the call into — Core's `OngoingCallStore.containerView`.
///
/// It is **reparented** here, never created: the store joined into it before any screen existed
/// (an answer from the lock screen connects audio first), and a screen that comes later embeds
/// it. Leaving this view lets the call view go and does not end the call — the coordinator
/// ends calls. The call UI is UIKit's, so the screen gives it the whole display
/// (`ignoresSafeArea()`); inset, the SDK's own controls sit under the home indicator.
struct CallContainerView: UIViewRepresentable {
    let store: OngoingCallStore

    /// Holds one call view, edge to edge.
    final class Host: UIView {
        private(set) weak var callView: UIView?

        func attach(_ view: UIView) {
            if let callView, callView !== view, callView.superview === self { callView.removeFromSuperview() }
            callView = view
            guard view.superview !== self else { return }
            // `addSubview` takes it from wherever it was — the screen it was answered under,
            // or the outgoing screen that just became this one.
            view.frame = bounds
            view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            addSubview(view)
        }

        /// Lets the call view go, unless another screen already took it.
        func detach() {
            if let callView, callView.superview === self { callView.removeFromSuperview() }
            callView = nil
        }
    }

    func makeUIView(context: Context) -> Host {
        let host = Host()
        host.backgroundColor = .clear
        host.accessibilityIdentifier = "cometchat.ongoingCall.container"
        host.attach(store.containerView)
        return host
    }

    func updateUIView(_ host: Host, context: Context) {
        host.attach(store.containerView)
    }

    static func dismantleUIView(_ host: Host, coordinator: ()) {
        host.detach()
    }
}
