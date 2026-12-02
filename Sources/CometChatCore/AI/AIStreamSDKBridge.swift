import Foundation
import CometChatSDK

/// The SDK registrations ``CometChatAIStreamService`` makes. Stubbed in tests, so
/// no test registers with the real SDK.
struct AIStreamSDK {
    var addAIAssistantListener: @MainActor (String, any AIAssistantEventsDelegate) -> Void
    var removeAIAssistantListener: @MainActor (String) -> Void
    var addMessageListener: @MainActor (String, any CometChatMessageDelegate) -> Void
    var removeMessageListener: @MainActor (String) -> Void
    var addConnectionListener: @MainActor (String, any CometChatConnectionDelegate) -> Void
    var removeConnectionListener: @MainActor (String) -> Void

    static var live: AIStreamSDK {
        AIStreamSDK(
            addAIAssistantListener: { CometChat.addAIAssistantListener($0, $1) },
            removeAIAssistantListener: { CometChat.removeAIAssistantListener($0) },
            addMessageListener: { CometChat.addMessageListener($0, $1) },
            removeMessageListener: { CometChat.removeMessageListener($0) },
            addConnectionListener: { CometChat.addConnectionListener($0, $1) },
            removeConnectionListener: { CometChat.removeConnectionListener($0) })
    }
}

/// Adapts the SDK's three `@objc` delegates to ``CometChatAIStreamService`` —
/// the anonymous `AIAssistantListener`, `MessageListener` and `ConnectionListener`
/// of Android's `attachListener` (`CometChatAIStreamService.kt:437-495`).
///
/// **Threading.** The SDK calls these on a queue of its own, with non-`Sendable`
/// objects. Each callback boxes its payload (``SDKBox``) and hands it to the main
/// actor with `DispatchQueue.main.async`, not `Task { @MainActor in }`: a stream is
/// a run of text deltas whose order *is* the text, and the main queue runs blocks in
/// the order they were submitted, while separate unstructured tasks carry no such
/// promise. The service is held weakly, so a registration the SDK keeps after the
/// service is gone delivers nothing.
final class AIStreamSDKProxy: NSObject, @unchecked Sendable {

    /// Written once, in `init`, before the proxy is registered; read from SDK queues.
    private weak var service: CometChatAIStreamService?

    init(service: CometChatAIStreamService) {
        self.service = service
        super.init()
    }

    private func deliver(_ body: @escaping @MainActor @Sendable (CometChatAIStreamService) -> Void) {
        DispatchQueue.main.async { [weak service] in
            MainActor.assumeIsolated {
                guard let service else { return }
                body(service)
            }
        }
    }
}

// MARK: - 1. AI assistant events

extension AIStreamSDKProxy: AIAssistantEventsDelegate {
    @objc func onAIAssistantEventReceived(_ event: AIAssistantBaseEvent) {
        let box = SDKBox(event)
        deliver { $0.onAIAssistantEventReceived(box.value) }
    }
}

// MARK: - 2. Final messages

extension AIStreamSDKProxy: CometChatMessageDelegate {
    @objc func onAIAssistantMessageReceived(_ message: AIAssistantMessage) {
        let box = SDKBox(message)
        deliver { $0.onAIAssistantMessageReceived(box.value) }
    }

    @objc func onAIToolResultMessageReceived(_ message: AIToolResultMessage) {
        let box = SDKBox(message)
        deliver { $0.onAIToolResultReceived(box.value) }
    }

    @objc func onAIToolArgumentsMessageReceived(_ message: AIToolArgumentMessage) {
        let box = SDKBox(message)
        deliver { $0.onAIToolArgumentsReceived(box.value) }
    }
}

// MARK: - 3. Connection

extension AIStreamSDKProxy: CometChatConnectionDelegate {
    @objc func connected() {
        deliver { $0.onConnected() }
    }

    /// Android's `onConnecting() {}` — nothing.
    @objc func connecting() {}

    @objc func disconnected() {
        deliver { $0.handleDisconnection() }
    }

    /// Android's `onFeatureThrottled() {}` — nothing.
    @objc func onfeatureThrottled() {}

    /// Android's `onConnectionError(error) {}` — nothing.
    @objc func onConnectionError(error: CometChatException) {}
}
