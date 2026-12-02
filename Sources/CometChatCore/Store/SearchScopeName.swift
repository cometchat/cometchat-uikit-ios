import Foundation
import CometChatSDK

/// The name a Search scoped to one chat puts in its field — v5's "Search for <name>" for a user
/// and "Search in <name>" for a group (`V5 CometChatSearch.swift:247-253`). Android leaves the
/// generic "Search" there; appearance is v5's (Ashfaq, 2026-10-21: "V5 is correct").
///
/// One rule for both toolkits. A scope given only by id has its name fetched; until it arrives,
/// and if it never does, the field reads the plain "Search" — never the raw uid or guid, which
/// is what the SwiftUI field showed before.
public enum SearchScopeName {

    /// The placeholder for a scope. `nil` when the search is not scoped, so the caller's own
    /// default stands; `uid` wins when both are set, as v5.
    public static func placeholder(uid: String?, guid: String?, name: String?) -> String? {
        guard uid != nil || guid != nil else { return nil }
        guard let name, !name.isEmpty else { return CometChatStrings.searchPlaceholder }
        return uid != nil ? CometChatStrings.searchForUser(name) : CometChatStrings.searchInGroup(name)
    }

    /// The scoped user's or group's display name, fetched. `nil` when unscoped or on failure.
    public static func resolve(uid: String?, guid: String?) async -> String? {
        if let uid {
            return await withCheckedContinuation { (continuation: CheckedContinuation<String?, Never>) in
                CometChat.getUser(UID: uid, onSuccess: { continuation.resume(returning: $0?.name) },
                                  onError: { _ in continuation.resume(returning: nil) })
            }
        }
        if let guid {
            return await withCheckedContinuation { (continuation: CheckedContinuation<String?, Never>) in
                CometChat.getGroup(GUID: guid, onSuccess: { continuation.resume(returning: $0.name) },
                                   onError: { _ in continuation.resume(returning: nil) })
            }
        }
        return nil
    }
}
