import SwiftUI
import CometChatCore

// Modifier-based slot injection for the message-information sheet — the contract every
// component's slots follow, namespaced `cometChatMessageInformation*`:
//
//   · these ADD to the initialiser parameters and never replace them
//   · an explicit initialiser argument WINS over a modifier
//
// One slot: Compose's `bubbleView` (`CometChatMessageInformation.kt:99`). Neither Android toolkit
// has a row slot or state-view slots; v5's `setListItemView` is the UIKit toolkit's alone (MI-D2).

extension EnvironmentValues {
    /// The view `.cometChatMessageInformationBubbleView(_:)` sets; replaces the inspected bubble
    /// inside its container.
    @Entry public var cometChatMessageInformationBubbleView: ((ChatMessage) -> AnyView)?
}

extension View {

    /// Replaces the inspected message's bubble. The container and its insets stay; the view is
    /// yours, so it is not touch-blocked.
    public func cometChatMessageInformationBubbleView<V: View>(
        @ViewBuilder _ content: @escaping (ChatMessage) -> V
    ) -> some View {
        environment(\.cometChatMessageInformationBubbleView) { message in AnyView(content(message)) }
    }
}
