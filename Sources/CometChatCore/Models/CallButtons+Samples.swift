import Foundation

/// Fixtures for the call buttons' stories and tests — semantic values only.
///
/// The buttons render the same for every subject; the subject matters only to
/// the click callbacks, which hand it back.
public enum CallButtonsSample {
    public static let user = ChatUser(id: "andrew", name: "Andrew Joseph")
    public static let group = ChatGroup(id: "design", name: "Design Team", type: .public,
                                        membersCount: 12)
    /// Short labels, as an integrator sets them for state 4.
    public static let voiceLabel = "Voice"
    public static let videoLabel = "Video"
    /// Long localised labels for state 5 — German runs longest in the catalogue.
    public static let longVoiceLabel = "Sprachanruf starten"
    public static let longVideoLabel = "Videoanruf starten"
    /// Right-to-left labels for state 5.
    public static let rtlVoiceLabel = "مكالمة صوتية"
    public static let rtlVideoLabel = "مكالمة فيديو"
}
