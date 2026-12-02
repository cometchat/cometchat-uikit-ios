import Foundation
import Observation

/// The sessions a host's own call screen is showing. A presenter leaves those alone: two
/// screens cannot both hold the one call view (`OngoingCallStore.containerView`).
///
/// One registry for both toolkits, so in an app that mixes them a call screen of either keeps
/// both presenters — `.cometChatCallPresenter()` and `CometChatCallPresenter` — away from its
/// call. Keyed by coordinator as well, so a test's injected coordinator never sees the shared
/// one's claims.
@MainActor
@Observable
package final class CallScreenClaims {
    package static let shared = CallScreenClaims()

    private struct Key: Hashable {
        let coordinator: ObjectIdentifier
        let sessionID: String
    }

    private var counts: [Key: Int] = [:]

    package init() {}

    package func claim(_ sessionID: String, on coordinator: CallCoordinator) {
        counts[Key(coordinator: ObjectIdentifier(coordinator), sessionID: sessionID), default: 0] += 1
    }

    /// One main-actor turn later, so a host swapping one of its call screens for the next never
    /// leaves the call unclaimed in between — the presenter would flash a screen.
    package func release(_ sessionID: String, on coordinator: CallCoordinator) {
        let key = Key(coordinator: ObjectIdentifier(coordinator), sessionID: sessionID)
        Task { @MainActor [weak self] in
            guard let self, let count = self.counts[key] else { return }
            self.counts[key] = count > 1 ? count - 1 : nil
        }
    }

    package func isClaimed(_ sessionID: String?, on coordinator: CallCoordinator) -> Bool {
        guard let sessionID else { return false }
        return counts[Key(coordinator: ObjectIdentifier(coordinator), sessionID: sessionID)] != nil
    }
}
