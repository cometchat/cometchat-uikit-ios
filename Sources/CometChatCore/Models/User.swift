import Foundation

// L1 value types for the Users list. No SDK types, no UI framework.
//
// `ChatUser` itself lives in Conversation.swift — it is shared with the
// conversations row, and one definition is what lets a presence event update
// both lists through the same mapper.

/// One alphabetical group in the Users list.
///
/// Android groups users by the first letter of their name and renders a sticky
/// header per group. Grouping happens **in the store, not the view**, so the
/// SwiftUI and UIKit toolkits render byte-identical sections — one store, two
/// renderings (blueprint §4).
public struct UserListSection: Identifiable, Equatable, Sendable {
    /// Unique within a list. The letter for its first run; a letter that comes back further
    /// down — an online user moved to the top lands ahead of the alphabet (Android, ledger US9)
    /// — starts a run of its own, `"<letter>-<n>"`.
    public let id: String
    /// The header letter, uppercased; `#` for names that do not start with a letter.
    public let title: String
    public let users: [ChatUser]

    public init(id: String, users: [ChatUser]) {
        self.init(id: id, title: id, users: users)
    }

    public init(id: String, title: String, users: [ChatUser]) {
        self.id = id; self.title = title; self.users = users
    }
}

public struct UsersError: Equatable, Sendable {
    public let message: String
    public init(_ message: String) { self.message = message }
}

/// One value, not `isLoading`/`items`/`error` flags — flags admit impossible
/// combinations, an enum makes the state inventory an exhaustive `switch`.
///
/// Four of the five are Android's `UsersUIState` (`Loading`, `Content`, `Empty`, `Error`);
/// `.paginating` is the footer spinner iOS shows while the next page loads. A search that
/// finds nothing is `.empty`, as on Android (VM:246–247). `.populated` can hold **no rows**:
/// Android keeps the list and the screen in two streams, and its list operations empty the
/// first without touching the second (ledger US13).
public enum UsersState: Equatable, Sendable {
    case loading
    case populated([UserListSection], hasMore: Bool)
    case paginating([UserListSection])
    case empty
    case error(UsersError)

    public var sections: [UserListSection] {
        switch self {
        case .populated(let s, _), .paginating(let s): return s
        default: return []
        }
    }

    /// Every user across every section, in list order.
    public var users: [ChatUser] { sections.flatMap(\.users) }
}

// MARK: - Sectioning

/// Groups users by first letter **preserving order** — Android's
/// `groupUsersByFirstLetterPreservingOrder`.
///
/// Order-preserving rather than sorted, because the server already sorts and
/// a client re-sort would disagree with it on locale rules (ß, accented
/// initials, CJK). Consecutive runs sharing a letter become one section; a
/// non-letter initial — or no name — falls under `#` (CU:86–89).
public enum UserSectioner {

    public static let otherKey = "#"

    public static func sections(_ users: [ChatUser]) -> [UserListSection] {
        var result: [UserListSection] = []
        var runs: [String: Int] = [:]
        func close(_ key: String?, _ members: [ChatUser]) {
            guard let key, !members.isEmpty else { return }
            let n = runs[key, default: 0]
            runs[key] = n + 1
            result.append(UserListSection(id: n == 0 ? key : "\(key)-\(n)", title: key, users: members))
        }
        var currentKey: String?
        var current: [ChatUser] = []
        for user in users {
            let key = sectionKey(for: user.name)
            if key != currentKey {
                close(currentKey, current)
                currentKey = key
                current = [user]
            } else {
                current.append(user)
            }
        }
        close(currentKey, current)
        return result
    }

    /// The header letter for a name. Locale-aware uppercasing rather than
    /// ASCII: "élodie" heads an "É" section, not an "E" one and not `#`.
    public static func sectionKey(for name: String) -> String {
        guard let first = name.trimmingCharacters(in: .whitespacesAndNewlines).first,
              first.isLetter else { return otherKey }
        return String(first).uppercased()
    }
}
