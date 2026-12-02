import Foundation

// Sample VALUES for the Users list, below the pure layer — same reasoning as
// Conversation+Samples: a CometChatUI file cannot import CometChatUIPreview
// without a cycle, and `#Preview` next to the component is where people look.
//
// Names are chosen so the alphabetical grouping is exercised on purpose: two
// runs that share a letter, one non-letter initial that must land under `#`,
// one blocked user that must render offline whatever its status says.

extension ChatUser {
    public static let samples: [ChatUser] = [
        .init(id: "alice", name: "Alice Nguyen", avatarURL: URL(string: "poc://avatar/alice"), isOnline: true),
        .init(id: "amir", name: "Amir Haddad"),
        .init(id: "bob", name: "Bob Martinez", isOnline: true),
        .init(id: "carla", name: "Carla Souza"),
        .init(id: "dan", name: "Dan Okafor", isOnline: true,
              isBlockedByMe: true, hasBlockedMe: false),
        .init(id: "elodie", name: "Élodie Martin"),
        .init(id: "num", name: "42 Squad"),
    ]

    /// `samples` after Carla came online: Android moves her row to the top, so the "C" run
    /// comes before "A" and "B", and nothing else moves (ledger US9).
    public static var samplesOnlineMoved: [ChatUser] {
        let carla = ChatUser(id: "carla", name: "Carla Souza", isOnline: true)
        return [carla] + samples.filter { $0.id != carla.id }
    }

    /// Where row layout actually breaks.
    public static let sampleExtremes: [ChatUser] = [
        .init(id: "x1", name: "A user name that is far longer than the row can possibly display without truncating", isOnline: true),
        .init(id: "x2", name: "日本語のユーザー"),
        .init(id: "x3", name: "🎉 emoji only 🚀🔥"),
        .init(id: "x4", name: "أحمد محمود", isOnline: true),
        // A digit and no name at all both land under `#` (CU:86–89).
        .init(id: "x5", name: "2nd shift lead"),
        .init(id: "x6", name: ""),
    ]

    /// `n` users spread across the alphabet so every section is more than one
    /// row deep — the shape a long directory actually has.
    public static func sampleMany(_ n: Int) -> [ChatUser] {
        let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        return (0..<n).map { i in
            let letter = letters[(i * letters.count) / max(n, 1)]
            return .init(id: "m\(i)", name: "\(letter)erson \(i)", isOnline: i % 3 == 0)
        }
    }
}

extension UserListSection {
    public static let samples: [UserListSection] = UserSectioner.sections(ChatUser.samples)
}
