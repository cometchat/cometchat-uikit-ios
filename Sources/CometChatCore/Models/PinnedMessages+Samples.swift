import Foundation

// The pinned-messages screen's fixtures (plans/ios-uikit-v6-pinnedmessages plan §6) — semantic
// values only, from the conversation fixtures, so the storybook and the snapshot suite share them.
// A file of its own: `Message+Samples.swift` is an append-only list every branch touches.

extension ChatMessage {

    /// A 1-1 chat's pinned messages, newest pin first: Alice's text, an own reply that carries a quote
    /// and three replies (both hidden on this screen), Alice's image with reactions, an own text.
    /// No receipt anywhere — the screen draws none.
    public static let samplePinned: [ChatMessage] = {
        let byID = Dictionary(uniqueKeysWithValues: samples.map { ($0.id, $0) })
        return [(101, 10), (105, 20), (104, 30), (102, 40)].compactMap { id, minutesAgo in
            byID[id]?.replacing {
                $0.pinnedAt = sampleNow.addingTimeInterval(-Double(minutesAgo) * 60)
                $0.pinnedBy = sampleMe.id
                $0.receipt = nil
            }
        }
    }()

    /// The extremes: a sender's name long enough to truncate, and a long message.
    public static let samplePinnedExtremes: [ChatMessage] = [
        ChatMessage(id: 9_001, kind: .text, conversationID: sampleConversationID,
                    sender: ChatUser(id: "long", name: "Alexandria Montgomery-Fitzwilliam the Third of Somewhere"),
                    sentAt: sampleNow.addingTimeInterval(-3 * 1440 * 60),
                    text: String(repeating: "Pinned because it matters. ", count: 12),
                    pinnedAt: sampleNow.addingTimeInterval(-60), pinnedBy: sampleMe.id),
    ]
}
