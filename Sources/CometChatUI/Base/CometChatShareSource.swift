import SwiftUI
import CometChatCore

// The share sheet on a regular width (WS-13 K1s, K3). On iPad the system share sheet is a popover
// with its arrow at what asked for it — the UIKit toolkit anchors it to the bubble or the button
// (`CometChatMessageList+Menu.swift`, `CometChatMediaViewer.swift`), and v5 to the button
// (`CometChatMediaViewer.swift:297`, 0ae93423b). SwiftUI anchors a popover to the view it is
// attached to, so the popover is attached to the source itself: the bubble, the Download button,
// the Share button. The connected toolkit owns what is shared and hands this layer, through the
// environment, which source is presenting and what to show (`cometChatShare`); on a compact width
// it hands nothing and presents its own sheet, as before.

/// Which source's share sheet is up, and what it shows.
package struct CometChatSharePresenter {
    /// The id of the source presenting — `nil` when none is.
    package let presenting: Binding<String?>
    package let content: () -> AnyView

    package init(presenting: Binding<String?>, content: @escaping () -> AnyView) {
        self.presenting = presenting
        self.content = content
    }
}

/// The sources' ids.
package enum CometChatShareSource {
    /// A message's bubble — the option menu's Share.
    package static func message(_ id: MessageID) -> String { "cometchat.message.\(id)" }

    /// The image and video viewers' Share button.
    package static let mediaViewer = "cometchat.mediaViewer.share"

    /// A call recording's Download button — the share sheet follows the save.
    package static func recording(_ id: String) -> String { "cometchat.callLogDetails.recording.\(id)" }
}

extension EnvironmentValues {
    /// Set by the connected toolkit on a regular width; `nil` elsewhere, where nothing is attached.
    @Entry package var cometChatSharePresenter: CometChatSharePresenter?
}

extension View {
    /// The share sheet's popover, attached here when this source, `id`, is the one presenting.
    package func cometChatShareSource(_ id: String) -> some View {
        modifier(ShareSourcePopover(id: id))
    }
}

private struct ShareSourcePopover: ViewModifier {
    let id: String
    @Environment(\.cometChatSharePresenter) private var presenter

    func body(content: Content) -> some View {
        if let presenter {
            content.popover(isPresented: Binding(
                get: { presenter.presenting.wrappedValue == id },
                set: { if !$0, presenter.presenting.wrappedValue == id { presenter.presenting.wrappedValue = nil } })) {
                presenter.content()
            }
        } else {
            content
        }
    }
}
