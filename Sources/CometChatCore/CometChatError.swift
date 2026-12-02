import Foundation
import CometChatSDK

/// Plan foundation **F4** — the Kit's error type, and the one place
/// `CometChatException` is translated.
///
/// This is not ceremony: `CometChatException` conforms to the SDK's own
/// `CustomError` protocol, **not** to Swift's `Error`, so it cannot be thrown or
/// used with `async`/`await` at all. Anything above this line would otherwise
/// have to invent its own bridge.
public struct CometChatError: Error, Equatable, Sendable {
    public let code: String
    public let message: String
    /// The SDK's `errorParams`, stringified.
    ///
    /// Some server errors carry the number a message needs: the pin-conversation limit comes
    /// back as `errorParams["limit"]`, and Android's toast reads it rather than hard-coding a
    /// cap (C:455–468). Stringified because `errorParams` is `[String: Any]`, which is neither
    /// `Sendable` nor `Equatable`.
    public let params: [String: String]

    public init(code: String, message: String) {
        self.init(code: code, message: message, params: [:])
    }

    public init(code: String, message: String, params: [String: String]) {
        self.code = code
        self.message = message
        self.params = params
    }

    init(_ exception: CometChatException?) {
        self.code = exception?.errorCode ?? "ERR_UNKNOWN"
        self.message = exception?.errorDescription ?? "Something went wrong."
        self.params = (exception?.errorParams ?? [:]).reduce(into: [:]) { out, pair in
            out[pair.key] = String(describing: pair.value)
        }
    }

    /// A whole number the server sent with the error, such as the pin limit.
    public func number(_ key: String) -> Int? {
        guard let raw = params[key] else { return nil }
        return Int(raw) ?? Int(Double(raw) ?? .nan)
    }

    public static let unknown = CometChatError(code: "ERR_UNKNOWN",
                                               message: "Something went wrong.")
}

extension CometChatError: LocalizedError {
    public var errorDescription: String? { message }
}
