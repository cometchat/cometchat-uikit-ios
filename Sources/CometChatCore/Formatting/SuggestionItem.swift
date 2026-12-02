import Foundation
import CometChatSDK

/// One row of a formatter's suggestion list. Android: `SuggestionItem`, a data class
/// declared next to `CometChatTextFormatter` in each toolkit (Compose
/// `CometChatTextFormatter.kt:150-164`; View `CometChatTextFormatter.kt:247-261`, identical).
///
/// The composer renders the list; this is only the value. Two Android fields are adapted,
/// because they hold Android resources:
/// - `promptTextStyle: PromptTextStyle?` → `promptTextStyleSlot`: Core names the style
///   Android would put here, the toolkit holds its value (see `MentionStyleSlot`).
/// - `leadingIcon: Int` (a drawable id) → `leadingIconName: String?`. `leadingIconStyle`
///   (a style resource id) is not carried; styles are the toolkit's.
public struct SuggestionItem: Hashable, Sendable {
    public var id: String
    public var name: String
    public var leadingIconUrl: String?
    /// The user's status as Android spells it: `"online"` / `"offline"`.
    public var status: String?
    /// What the composer shows once the item is picked — `@Name`.
    public var promptText: String
    /// What goes on the wire in its place — `<@uid:X>` or `<@all:all>`.
    public var underlyingText: String
    /// The user's JSON for a user or member; `["infoText": …]` for mention-all.
    public var data: [String: DataValue]?
    public var promptTextStyleSlot: MentionStyleSlot?
    public var leadingIconName: String?
    public var hideLeadingIcon: Bool

    public init(id: String, name: String, leadingIconUrl: String? = nil, status: String? = nil,
                promptText: String, underlyingText: String, data: [String: DataValue]? = nil,
                promptTextStyleSlot: MentionStyleSlot? = nil, leadingIconName: String? = nil,
                hideLeadingIcon: Bool = false) {
        self.id = id
        self.name = name
        self.leadingIconUrl = leadingIconUrl
        self.status = status
        self.promptText = promptText
        self.underlyingText = underlyingText
        self.data = data
        self.promptTextStyleSlot = promptTextStyleSlot
        self.leadingIconName = leadingIconName
        self.hideLeadingIcon = hideLeadingIcon
    }

    /// Android: `getPromptTextAppearance()`.
    public var promptTextAppearance: MentionStyleSlot? { promptTextStyleSlot }

    /// A JSON value, `Sendable`. Android keeps `data` as an `org.json.JSONObject`.
    public indirect enum DataValue: Hashable, Sendable {
        case string(String)
        case int(Int)
        case double(Double)
        case bool(Bool)
        case array([DataValue])
        case object([String: DataValue])
        case null
    }
}

// MARK: - User ⇄ JSON, as Android's SDK does it

/// Android stores a user in a `SuggestionItem` as `user.toJson()` and reads it back with
/// `User.fromJson(...)` (CMF:293, 382; KMF:530, 617; Kotlin `TagSpan.onClick`). This is
/// that pair, with the Android SDK's keys (`CometChatConstants.UserKeys`), so the round
/// trip keeps exactly what Android's keeps: a `GroupMember` comes back a plain `User`.
enum SuggestionUserJSON {

    static func data(from user: User) -> [String: SuggestionItem.DataValue] {
        var d: [String: SuggestionItem.DataValue] = [:]
        if let uid = user.uid { d["uid"] = .string(uid) }
        if let name = user.name { d["name"] = .string(name) }
        if let avatar = user.avatar { d["avatar"] = .string(avatar) }
        if let link = user.link { d["link"] = .string(link) }
        if let role = user.role { d["role"] = .string(role) }
        if let metadata = user.metadata { d["metadata"] = .object(metadata.mapValues(value(from:))) }
        d["status"] = .string(statusString(user.status))
        if let statusMessage = user.statusMessage { d["statusMessage"] = .string(statusMessage) }
        d["lastActiveAt"] = .double(user.lastActiveAt)
        d["hasBlockedMe"] = .bool(user.hasBlockedMe)
        d["blockedByMe"] = .bool(user.blockedByMe)
        d["tags"] = .array(user.tags.map { .string($0) })
        if user.deactivatedAt != 0 { d["deactivatedAt"] = .double(user.deactivatedAt) }
        return d
    }

    /// `User.fromJson`: every key optional; a missing `status` means offline, and
    /// `"available"` means online. JSON without a `uid` — mention-all's
    /// `["infoText": …]` — still yields a `User`, with no uid and no name.
    static func user(from data: [String: SuggestionItem.DataValue]) -> User {
        let user = User(uid: "", name: "")
        user.uid = nil
        user.name = nil
        if case .string(let v)? = data["uid"] { user.uid = v }
        if case .string(let v)? = data["name"] { user.name = v }
        if case .string(let v)? = data["avatar"] { user.avatar = v }
        if case .string(let v)? = data["link"] { user.link = v }
        if case .string(let v)? = data["role"] { user.role = v }
        if case .object(let v)? = data["metadata"] { user.metadata = v.mapValues(any(from:)) }
        if case .string(let v)? = data["status"] {
            user.status = (v.lowercased() == "available" || v == "online") ? .online : .offline
        } else {
            user.status = .offline
        }
        if case .string(let v)? = data["statusMessage"] { user.statusMessage = v }
        if let v = number(data["lastActiveAt"]) { user.lastActiveAt = v }
        if case .bool(let v)? = data["hasBlockedMe"] { user.hasBlockedMe = v }
        if case .bool(let v)? = data["blockedByMe"] { user.blockedByMe = v }
        if case .array(let v)? = data["tags"] {
            user.tags = v.compactMap { if case .string(let s) = $0 { return s } else { return nil } }
        }
        if let v = number(data["deactivatedAt"]) { user.deactivatedAt = v }
        return user
    }

    /// Android's `User.status` is a string; the iOS SDK's is an enum.
    static func statusString(_ status: CometChat.UserStatus) -> String {
        switch status {
        case .online: "online"
        case .available: "available"
        default: "offline"
        }
    }

    static func value(from any: Any) -> SuggestionItem.DataValue {
        switch any {
        case let s as String: return .string(s)
        case let n as NSNumber:
            if CFGetTypeID(n) == CFBooleanGetTypeID() { return .bool(n.boolValue) }
            return CFNumberIsFloatType(n) ? .double(n.doubleValue) : .int(n.intValue)
        case let a as [Any]: return .array(a.map(value(from:)))
        case let o as [String: Any]: return .object(o.mapValues(value(from:)))
        default: return .null
        }
    }

    static func any(from value: SuggestionItem.DataValue) -> Any {
        switch value {
        case .string(let s): s
        case .int(let i): i
        case .double(let d): d
        case .bool(let b): b
        case .array(let a): a.map(any(from:))
        case .object(let o): o.mapValues(any(from:))
        case .null: NSNull()
        }
    }

    private static func number(_ value: SuggestionItem.DataValue?) -> Double? {
        switch value {
        case .double(let d)?: d
        case .int(let i)?: Double(i)
        default: nil
        }
    }
}
