import SwiftUI

/// Which parts of the message composer are hidden — Compose's `hide…` flags
/// (surface.md §2 rows 12–17 and 47–54), collected the way `UsersElement` collects the
/// Users flags.
///
/// The `hide*` initialiser parameters remain — they are the Android-parity surface.
/// This is the SwiftUI-native form, cascading like `.listStyle`:
///
/// ```swift
/// RootView().cometChatMessageComposerHidden([.stickersButton, .voiceRecordingButton])
/// ```
///
/// A flag hides if the initialiser **or** the environment says so: a subtree may hide
/// more, never reveal less. So the three options hidden by default (poll, collaborative
/// document, whiteboard) are revealed only through their initialiser flags.
///
/// Shared by the Phase 2 branches; append-only by convention (plan §6).
public struct ComposerElement: OptionSet, Sendable {
    /// The bit set.
    public let rawValue: Int
    /// Creates a set from its bits.
    public init(rawValue: Int) { self.rawValue = rawValue }

    /// Compose: `hideAttachmentButton` — forced in agent chat (MC:539).
    public static let attachmentButton = ComposerElement(rawValue: 1 << 0)
    /// Compose: `hideVoiceRecordingButton` — forced in agent chat (MC:540).
    public static let voiceRecordingButton = ComposerElement(rawValue: 1 << 1)
    /// Compose: `hideSendButton`.
    public static let sendButton = ComposerElement(rawValue: 1 << 2)
    /// Compose: `hideAuxiliaryButton` — the sticker **and** the mic (MC:1618, 1645).
    public static let auxiliaryButton = ComposerElement(rawValue: 1 << 3)
    /// Compose: `hideStickersButton` — forced in agent chat (MC:541).
    public static let stickersButton = ComposerElement(rawValue: 1 << 4)
    /// Compose: `hideMessagePreview` — the **reply** preview only (MC:1272).
    public static let messagePreview = ComposerElement(rawValue: 1 << 5)
    /// Compose: `hideCameraOption`.
    public static let cameraOption = ComposerElement(rawValue: 1 << 6)
    /// Compose: `hideImageOption`.
    public static let imageOption = ComposerElement(rawValue: 1 << 7)
    /// Compose: `hideVideoOption`.
    public static let videoOption = ComposerElement(rawValue: 1 << 8)
    /// Compose: `hideAudioOption`.
    public static let audioOption = ComposerElement(rawValue: 1 << 9)
    /// Compose: `hideFileOption`.
    public static let fileOption = ComposerElement(rawValue: 1 << 10)
    /// Compose: `hidePollOption` — hidden by default (MC:363).
    public static let pollOption = ComposerElement(rawValue: 1 << 11)
    /// Compose: `hideCollaborativeDocumentOption` — hidden by default (MC:370).
    public static let collaborativeDocumentOption = ComposerElement(rawValue: 1 << 12)
    /// Compose: `hideCollaborativeWhiteboardOption` — hidden by default (MC:377).
    public static let collaborativeWhiteboardOption = ComposerElement(rawValue: 1 << 13)
}

/// The composer's effective visibility: the initialiser's flags, the environment's
/// cascade, and agent chat's forced hides, resolved once per `body`.
///
/// Agent chat — a user whose role is `@agentic` — forces the attachment, voice and
/// sticker buttons hidden (MC:539-541). Nothing else changes.
public struct ComposerVisibility: Equatable, Sendable {
    /// The attachment button is hidden — always in agent chat.
    public let hideAttachmentButton: Bool
    /// The mic is hidden — always in agent chat.
    public let hideVoiceRecordingButton: Bool
    /// The send button is hidden.
    public let hideSendButton: Bool
    /// The sticker button and the mic are hidden.
    public let hideAuxiliaryButton: Bool
    /// The sticker button is hidden — always in agent chat.
    public let hideStickersButton: Bool
    /// The reply preview is hidden.
    public let hideMessagePreview: Bool
    /// The attachment menu's camera option is hidden.
    public let hideCameraOption: Bool
    /// The attachment menu's image option is hidden.
    public let hideImageOption: Bool
    /// The attachment menu's video option is hidden.
    public let hideVideoOption: Bool
    /// The attachment menu's audio option is hidden.
    public let hideAudioOption: Bool
    /// The attachment menu's file option is hidden.
    public let hideFileOption: Bool
    /// The attachment menu's poll option is hidden.
    public let hidePollOption: Bool
    /// The attachment menu's collaborative-document option is hidden.
    public let hideCollaborativeDocumentOption: Bool
    /// The attachment menu's collaborative-whiteboard option is hidden.
    public let hideCollaborativeWhiteboardOption: Bool

    /// Resolves the visibility: an element is hidden if the flags or the environment hide
    /// it, or if agent chat forces it.
    ///
    /// - Parameters:
    ///   - flags: the elements the initialiser hides.
    ///   - environment: the elements a `cometChatMessageComposerHidden` above hides.
    ///   - isAgentChat: the target user is an agent.
    public init(flags: ComposerElement, environment: ComposerElement, isAgentChat: Bool) {
        let hidden = flags.union(environment)
        hideAttachmentButton = isAgentChat || hidden.contains(.attachmentButton)
        hideVoiceRecordingButton = isAgentChat || hidden.contains(.voiceRecordingButton)
        hideSendButton = hidden.contains(.sendButton)
        hideAuxiliaryButton = hidden.contains(.auxiliaryButton)
        hideStickersButton = isAgentChat || hidden.contains(.stickersButton)
        hideMessagePreview = hidden.contains(.messagePreview)
        hideCameraOption = hidden.contains(.cameraOption)
        hideImageOption = hidden.contains(.imageOption)
        hideVideoOption = hidden.contains(.videoOption)
        hideAudioOption = hidden.contains(.audioOption)
        hideFileOption = hidden.contains(.fileOption)
        hidePollOption = hidden.contains(.pollOption)
        hideCollaborativeDocumentOption = hidden.contains(.collaborativeDocumentOption)
        hideCollaborativeWhiteboardOption = hidden.contains(.collaborativeWhiteboardOption)
    }
}

extension EnvironmentValues {
    /// The elements hidden by `cometChatMessageComposerHidden(_:)` above this view.
    @Entry public var cometChatHiddenMessageComposerElements: ComposerElement = []
}

extension View {
    /// Hides parts of every message composer in this subtree. Unions with the
    /// initialiser's `hide*` flags: a subtree may hide more, never reveal less.
    public func cometChatMessageComposerHidden(_ elements: ComposerElement) -> some View {
        environment(\.cometChatHiddenMessageComposerElements, elements)
    }
}
