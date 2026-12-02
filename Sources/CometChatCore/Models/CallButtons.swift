import Foundation

public enum CallKind: String, Sendable, CaseIterable { case voice, video }

/// Android's three call-button states, exactly (`CallButtonsUIState`).
///
/// `error` is sticky: Android sets it on a failure and does not return to idle,
/// and nothing blocks a second tap while `initiating`. Both are copied.
public enum CallButtonsState: Equatable, Sendable {
    case idle
    case initiating
    case error(CometChatError)
}
