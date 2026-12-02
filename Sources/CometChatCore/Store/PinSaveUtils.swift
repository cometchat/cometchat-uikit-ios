import Foundation
import CometChatSDK

// Android's `PinSaveUtils` (`chatuikit-core/…/utils/PinSaveUtils.kt` at ff3d94b42): the pin / save
// rules the list shares with the thread header and the Pinned / Saved panels (plan D10). The
// carry-forward half is `MessageCarryForward.pinSave` (`PinSaveRules.swift`), exposed here under
// Android's name; the classifier is the other half.
//
// **The SDK-forced differences** (plan D10). CometChatSDK 4.1.9 has no `getPinMessageLimit()` /
// `getSaveMessageLimit()`, so the classifier's third source yields nothing and a limit error with no
// number in its params or text takes the number-less copy; and `CometChatException` has no
// `details`, so the text heuristic reads `errorDescription` alone (Android reads `message`, then
// `details`).

/// The pin / save rules — Android's `PinSaveUtils` (`PinSaveUtils.kt:28-140`).
public enum PinSaveUtils {

    /// `PINNED_MESSAGES_LIMIT_EXCEEDED` (`UIKitConstants.kt:585`).
    public static let pinnedMessagesLimitExceeded = "ERR_PINNED_MESSAGES_LIMIT_EXCEEDED"
    /// `SAVED_MESSAGES_LIMIT_EXCEEDED` (`UIKitConstants.kt:586`).
    public static let savedMessagesLimitExceeded = "ERR_SAVED_MESSAGES_LIMIT_EXCEEDED"
    /// `PERMISSION_DENIED` (`UIKitConstants.kt:587`).
    public static let permissionDenied = "ERR_PERMISSION_DENIED"
    /// `PARAM_LIMIT` — the `errorParams` key carrying the cap that was hit (`UIKitConstants.kt:590`).
    public static let paramLimit = "limit"

    /// Which cap a limit error refers to (`PinSaveUtils.kt:61`).
    public enum LimitScope: Hashable, Sendable { case pinnedMessages, savedMessages }

    /// A classified pin / save failure, ready to be turned into a toast (`PinSaveUtils.kt:64-73`).
    public enum Failure: Hashable, Sendable {
        /// The cap was hit; `limit` is the cap when it could be resolved.
        case limitReached(LimitScope, limit: Int?)
        /// RBAC / SBAC denial — the shared "you don't have permission" copy.
        case permissionDenied
        /// Anything else; `code` is logged.
        case other(code: String?)
    }

    /// `carryPinSaveForward` (`PinSaveUtils.kt:43-58`): `incoming` with the held pin / save state
    /// carried over when it lacks it — for any replacement that is not a pin / save event.
    public static func carryPinSaveForward(existing: ChatMessage?, incoming: ChatMessage) -> ChatMessage {
        guard let existing else { return incoming }
        return MessageCarryForward.pinSave(held: existing, payload: incoming)
    }

    /// `classifyFailure` (`PinSaveUtils.kt:81-103`): a limit code is a limit whatever the error carries
    /// — the cap from `errorParams`, else the text, else the SDK's cached setting (none on iOS), else
    /// `nil`; the permission code is a denial; anything else, or no error, is `other` and logged.
    public static func classifyFailure(_ e: CometChatException?) -> Failure {
        switch e?.errorCode {
        case pinnedMessagesLimitExceeded?:
            return .limitReached(.pinnedMessages, limit: limitFromError(e) ?? limitFromErrorText(e) ?? pinnedMessagesLimit())
        case savedMessagesLimitExceeded?:
            return .limitReached(.savedMessages, limit: limitFromError(e) ?? limitFromErrorText(e) ?? savedMessagesLimit())
        case permissionDenied?:
            return .permissionDenied
        default:
            // Android logs the code, message and details (`:97-100`); the Kit's log never carries
            // text, so the code alone.
            CometChatLog.emit(.warning, .data, "pin/save action failed", [.errorCode(e?.errorCode ?? "nil")])
            return .other(code: e?.errorCode)
        }
    }

    /// `limitFromError` (`PinSaveUtils.kt:106-109`): `errorParams["limit"]` when it is a number
    /// (Kotlin's `as? Number`, so not a string or a Boolean) above 0, truncated to an `Int` as
    /// Kotlin's `toInt()`.
    public static func limitFromError(_ e: CometChatException?) -> Int? {
        // Every Swift number bridges to `NSNumber`; a Boolean bridges to a `CFBoolean`, which Kotlin
        // would not call a `Number`.
        guard let number = e?.errorParams?[paramLimit] as? NSNumber,
              CFGetTypeID(number) != CFBooleanGetTypeID() else { return nil }
        let limit = CFNumberIsFloatType(number) ? kotlinToInt(number.doubleValue)
                                                : Int32(truncatingIfNeeded: number.int64Value)
        return limit > 0 ? Int(limit) : nil
    }

    /// `limitFromErrorText` (`PinSaveUtils.kt:117-127`): "limit of N" anywhere in the text — taken
    /// as it is, 0 included (android-bugs.md L190) — else a trailing number, accepted only in
    /// 1…1000 so an id or a timestamp is never read as the cap. A number past Kotlin's `Int` is not
    /// a number (`toIntOrNull`).
    public static func limitFromErrorText(_ e: CometChatException?) -> Int? {
        let texts = [e?.errorDescription].compactMap { $0 }.filter { !$0.allSatisfy(\.isWhitespace) }
        for text in texts {
            if let digits = firstGroup(phrasedLimit, in: text), let value = Int32(digits) { return Int(value) }
        }
        for text in texts {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let digits = firstGroup(trailingNumber, in: trimmed), let value = Int32(digits) else { continue }
            if (1...maxPlausibleLimit).contains(value) { return Int(value) }
        }
        return nil
    }

    /// `pinnedMessagesLimit()` (`PinSaveUtils.kt:134-135`) — CometChatSDK 4.1.9 serves no pin limit,
    /// so always `nil` (plan D10).
    public static func pinnedMessagesLimit() -> Int? { nil }

    /// `savedMessagesLimit()` (`PinSaveUtils.kt:138-139`) — likewise `nil`.
    public static func savedMessagesLimit() -> Int? { nil }

    // MARK: - Private

    /// `limit of\s+(\d+)`, ignoring case (`:129`). Java's `\d` and `\s` are ASCII; ICU's are not.
    private static let phrasedLimit = try! NSRegularExpression(pattern: #"limit of[ \t\n\x0B\f\r]+([0-9]+)"#,
                                                               options: [.caseInsensitive])
    /// `(\d+)\s*\.?\s*$` (`:130`).
    private static let trailingNumber = try! NSRegularExpression(
        pattern: #"([0-9]+)[ \t\n\x0B\f\r]*\.?[ \t\n\x0B\f\r]*$"#)
    /// `MAX_PLAUSIBLE_LIMIT` (`:131`).
    private static let maxPlausibleLimit: Int32 = 1000

    private static func firstGroup(_ regex: NSRegularExpression, in text: String) -> String? {
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              let group = Range(match.range(at: 1), in: text) else { return nil }
        return String(text[group])
    }

    /// Kotlin's `Double.toInt()`: towards zero, clamped to `Int`'s range, NaN is 0.
    private static func kotlinToInt(_ value: Double) -> Int32 {
        if value.isNaN { return 0 }
        if value >= Double(Int32.max) { return .max }
        if value <= Double(Int32.min) { return .min }
        return Int32(value.rounded(.towardZero))
    }
}
