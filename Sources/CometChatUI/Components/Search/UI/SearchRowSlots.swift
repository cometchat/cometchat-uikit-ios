import SwiftUI
import CometChatCore

/// The eleven row slots, bundled for the journey from the screen down to the row —
/// [surface.md](../../../../../plans/ios-uikit-v6-search/surface.md) §3.1.
///
/// The **public** surface is eleven separate parameters on ``CometChatSearch``, because that is
/// what the surface specifies and what Android's eleven listeners map onto one for one. This type
/// is internal: threading eleven closures through `section(_:)` and into the conversation row by
/// hand is eleven chances to drop one.
///
/// They take the **value types**, `ChatConversation` and `ChatMessage`, not SDK models — the pure
/// layer declares no `CometChatSDK` dependency, which is the whole point of it. The UIKit
/// toolkit's eleven take SDK models instead, because v5's did and its audience is migrating
/// from v5.
struct SearchRowSlots {
    var conversationItem: ((ChatConversation) -> AnyView)?
    var conversationLeading: ((ChatConversation) -> AnyView)?
    var conversationTitle: ((ChatConversation) -> AnyView)?
    var conversationSubtitle: ((ChatConversation) -> AnyView)?
    var conversationTrailing: ((ChatConversation) -> AnyView)?
    var textMessageItem: ((ChatMessage) -> AnyView)?
    var imageMessageItem: ((ChatMessage) -> AnyView)?
    var videoMessageItem: ((ChatMessage) -> AnyView)?
    var audioMessageItem: ((ChatMessage) -> AnyView)?
    var documentMessageItem: ((ChatMessage) -> AnyView)?
    var linkMessageItem: ((ChatMessage) -> AnyView)?

    /// The whole-row slot for a message hit, chosen by the case the **mapper** already decided —
    /// never by `messageType`, so the URL regex and the action/card fallbacks stay in Core and
    /// the two toolkits cannot classify a hit differently.
    func message(for entry: SearchMessageEntry) -> AnyView? {
        switch entry {
        case let .text(message, _): textMessageItem?(message)
        case let .image(message, _): imageMessageItem?(message)
        case let .video(message, _): videoMessageItem?(message)
        case let .audio(message, _): audioMessageItem?(message)
        case let .document(message, _): documentMessageItem?(message)
        // A link row asks the link slot ONLY. Android picks one view type per row and does not
        // fall through to the text slot, even though a link hit is a `TextMessage`.
        case let .link(message, _): linkMessageItem?(message)
        }
    }

    /// Whether any conversation **section** slot is set. The whole-row slot shadows all four, so
    /// the row only asks this when that one is absent.
    var hasConversationSectionSlot: Bool {
        conversationLeading != nil || conversationTitle != nil
            || conversationSubtitle != nil || conversationTrailing != nil
    }
}
