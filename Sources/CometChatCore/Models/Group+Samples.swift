import Foundation

// Sample VALUES for the groups list, below the pure layer — same reasoning as
// Conversation+Samples: a CometChatUI file cannot import CometChatUIPreview without a cycle,
// and `#Preview` next to the component is where people look.
//
// Values only — names, counts, types, membership. Never a formatted "12 Members": the row's
// text is `GroupsText`'s to write, so a fixture cannot disagree with it.

extension ChatGroup {
    /// One of each type, joined and not, with and without an avatar.
    public static let samples: [ChatGroup] = [
        .init(id: "design", name: "Design Team", avatarURL: URL(string: "poc://avatar/design"),
              type: .public, membersCount: 12, hasJoined: true, scope: .admin, ownerUID: "alice"),
        .init(id: "eng", name: "Engineering", type: .private, membersCount: 48,
              hasJoined: true, scope: .moderator, ownerUID: "bob"),
        .init(id: "finance", name: "Finance", type: .password, membersCount: 7,
              hasJoined: false, ownerUID: "carla"),
        .init(id: "hikers", name: "Weekend Hikers", avatarURL: URL(string: "poc://avatar/hikers"),
              type: .public, membersCount: 143, hasJoined: true, scope: .participant),
        .init(id: "founders", name: "Founders", type: .private, membersCount: 1,
              hasJoined: true, scope: .admin, ownerUID: "me"),
        .init(id: "book", name: "Book Club", type: .public, membersCount: 26, hasJoined: false),
    ]

    /// Where the row's layout and its text actually break: no members, one, a count wider than
    /// the row expects, a name that cannot fit, and scripts that are not Latin.
    public static let sampleExtremes: [ChatGroup] = [
        .init(id: "x0", name: "Nobody Here Yet", type: .public, membersCount: 0, hasJoined: false),
        .init(id: "x1", name: "Just Me", type: .private, membersCount: 1, hasJoined: true,
              scope: .admin),
        .init(id: "x2", name: "Everyone", type: .password, membersCount: 9_999, hasJoined: true,
              scope: .participant),
        .init(id: "x3",
              name: "A group name that is far longer than the row can possibly display without "
                  + "truncating, on any phone that has ever shipped",
              type: .public, membersCount: 320, hasJoined: true, scope: .participant),
        .init(id: "x4", name: "日本語のグループ", type: .private, membersCount: 5, hasJoined: true,
              scope: .moderator),
        .init(id: "x5", name: "مجموعة التصميم", type: .password, membersCount: 18, hasJoined: false),
        .init(id: "x6", name: "🎉 emoji only 🚀🔥", type: .public, membersCount: nil, hasJoined: false),
    ]

    /// `n` groups cycling through the three types — a list long enough to page and scroll.
    public static func sampleMany(_ n: Int) -> [ChatGroup] {
        let types: [GroupType] = [.public, .private, .password]
        return (0..<n).map { i in
            .init(id: "g\(i)", name: "Group \(i)", type: types[i % types.count],
                  membersCount: (i * 7) % 250, hasJoined: i % 2 == 0,
                  scope: i % 2 == 0 ? .participant : nil)
        }
    }
}
