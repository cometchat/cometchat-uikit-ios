import Foundation
import CometChatSDK

/// Where sticker sets come from — Android's `StickerDataSource`
/// (`chatuikit-core/…/data/datasource/StickerDataSource.kt:10-18`).
///
/// The Kit's own implementation calls the stickers extension; supply another (a
/// cache, a bundled set, a test double) through
/// ``StickerRepositoryImpl/init(dataSource:)``.
///
/// `Sendable`, because the store calls it from the main actor and it runs off it.
public protocol StickerDataSource: Sendable {
    /// Fetches every sticker set. A failure is the SDK's error, or
    /// `ERR_EXTENSION_NOT_ENABLED` when the stickers extension is off.
    func fetchStickers() async -> Result<[StickerSet], CometChatError>
}

// MARK: - The SDK implementation

/// Android's `StickerDataSourceImpl` (`chatuikit-core/…/data/datasource/StickerDataSourceImpl.kt:16-137`),
/// internal as there. Raw fetching and parsing only.
///
/// ## Where iOS differs from Android, and how it is brought back
///
/// * **The extension check is a callback.** Android's `isExtensionEnabled` returns a
///   `Boolean`; `CometChatSDK` 4.1.9 has only
///   `isExtensionEnabled(extensionId:onSuccess:onError:)`, and with no restriction
///   data it calls `onError` **and then** `onSuccess(false)`
///   (`CometChat.swift:1638-1651`). The first callback wins, and every outcome but
///   `onSuccess(true)` is Android's `false` — so the error integrators see is
///   Android's `ERR_EXTENSION_NOT_ENABLED`, never the SDK's
///   `ERROR_EXTENSION_NOT_FOUND`.
/// * **The SDK unwraps `data`.** Android reads `response.data.defaultStickers`; the
///   iOS SDK hands over the response's `data` object (`ExtensionAPI.swift:58-82`),
///   so ``parseStickerSets(_:)`` reads the two arrays at the top level.
/// * **No `data` is an error on iOS.** When the response has no `data` object the
///   SDK calls `onError(nil)`; Android parses that response as an empty list
///   (`StickerDataSourceImpl.kt:91-116`). `nil` is therefore mapped to success with
///   no sets — the **Empty** state, not Error.
struct SDKStickerDataSource: StickerDataSource {

    static let extensionID = "stickers"
    /// The iOS SDK prefixes the `/` itself (`ExtensionAPI.swift:58`); Android passes
    /// `"/v1/fetch"`.
    static let fetchEndpoint = "v1/fetch"

    /// Android's failure when the extension is off (`StickerDataSourceImpl.kt:34-38`).
    static let extensionNotEnabled = CometChatError(
        code: "ERR_EXTENSION_NOT_ENABLED",
        message: "Enable the stickers extension from CometChat Pro dashboard")

    private let sdk: StickerSDK

    init(sdk: StickerSDK = .live) {
        self.sdk = sdk
    }

    func fetchStickers() async -> Result<[StickerSet], CometChatError> {
        guard await isExtensionEnabled() else {
            return .failure(Self.extensionNotEnabled)
        }
        let outcome = await callExtension()
        switch outcome {
        case .success(let box):
            return .success(Self.parseStickerSets(box.value))
        case .noData:
            return .success([])
        case .failure(let error):
            return .failure(error)
        }
    }

    // MARK: SDK bridges

    /// `true` only for `onSuccess(true)`, and only if it is the first callback.
    private func isExtensionEnabled() async -> Bool {
        let sdk = self.sdk
        return await withCheckedContinuation { continuation in
            // The SDK can call both callbacks; the first wins (`ResumeOnce`).
            let resumed = ResumeOnce()
            sdk.isExtensionEnabled(Self.extensionID,
                                   { enabled in resumed.once { continuation.resume(returning: enabled) } },
                                   { _ in resumed.once { continuation.resume(returning: false) } })
        }
    }

    private enum CallOutcome: Sendable {
        case success(SDKBox<[String: Any]?>)
        case noData
        case failure(CometChatError)
    }

    private func callExtension() async -> CallOutcome {
        let sdk = self.sdk
        return await withCheckedContinuation { continuation in
            let resumed = ResumeOnce()
            sdk.callExtension(Self.extensionID, .get, Self.fetchEndpoint, nil,
                              { data in
                                  let box = SDKBox(data)
                                  resumed.once { continuation.resume(returning: .success(box)) }
                              },
                              { exception in
                                  // Mapped here: the exception is not Sendable.
                                  let outcome: CallOutcome = exception.map { .failure(CometChatError($0)) } ?? .noData
                                  resumed.once { continuation.resume(returning: outcome) }
                              })
        }
    }

    // MARK: Parsing

    private struct ParseFailure: Error {}

    /// `parseStickerSets` (`StickerDataSourceImpl.kt:86-122`), reading the `data`
    /// object the iOS SDK hands over.
    ///
    /// `defaultStickers` then `customStickers`, each optional. Present but not an
    /// array of objects — `null` included, as `getJSONArray` throws on it — fails the
    /// whole parse, and a failed parse is an empty list, not an error. Sets are
    /// grouped by set name in order of first appearance; `stickerSetOrder` is not
    /// read, so nothing is sorted (`:119-121`).
    static func parseStickerSets(_ data: [String: Any]?) -> [StickerSet] {
        guard let data else { return [] }

        var stickers: [Sticker] = []
        do {
            for key in ["defaultStickers", "customStickers"] where data[key] != nil {
                guard let array = data[key] as? [Any] else { throw ParseFailure() }
                for element in array {
                    guard let object = element as? [String: Any] else { throw ParseFailure() }
                    stickers.append(parseSticker(object))
                }
            }
        } catch {
            return []
        }

        // Kotlin's `groupBy` keeps first-appearance order of the keys.
        var order: [String] = []
        var bySet: [String: [Sticker]] = [:]
        for sticker in stickers {
            if bySet[sticker.setName] == nil { order.append(sticker.setName) }
            bySet[sticker.setName, default: []].append(sticker)
        }
        return order.map { StickerSet(name: $0, stickers: bySet[$0] ?? []) }
    }

    /// `parseSticker` (`StickerDataSourceImpl.kt:130-136`).
    static func parseSticker(_ object: [String: Any]) -> Sticker {
        Sticker(name: optString(object, "stickerName"),
                url: optString(object, "stickerUrl"),
                setName: optString(object, "stickerSetName"))
    }

    /// org.json's `optString(name, "")`: `""` when the key is absent; otherwise the
    /// value as text — a string as itself, JSON `null` as `"null"`, a number or a
    /// boolean as its literal.
    static func optString(_ object: [String: Any], _ key: String) -> String {
        guard let value = object[key] else { return "" }
        switch value {
        case let string as String:
            return string
        case is NSNull:
            return "null"
        case let number as NSNumber:
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                return number.boolValue ? "true" : "false"
            }
            return CFNumberIsFloatType(number) ? "\(number.doubleValue)" : "\(number.int64Value)"
        default:
            guard JSONSerialization.isValidJSONObject(value),
                  let data = try? JSONSerialization.data(withJSONObject: value),
                  let text = String(data: data, encoding: .utf8) else { return "" }
            return text
        }
    }
}

/// The two SDK calls the data source makes, with the SDK's own shapes — stubbed in
/// tests so no test reaches the network, and so a test can reproduce the SDK
/// calling both of `isExtensionEnabled`'s callbacks.
struct StickerSDK: Sendable {
    var isExtensionEnabled: @Sendable (
        _ extensionID: String,
        _ onSuccess: @escaping @Sendable (Bool) -> Void,
        _ onError: @escaping @Sendable (CometChatException?) -> Void) -> Void

    var callExtension: @Sendable (
        _ slug: String,
        _ type: HTTPMethod,
        _ endPoint: String,
        _ body: [String: Any]?,
        _ onSuccess: @escaping @Sendable ([String: Any]?) -> Void,
        _ onError: @escaping @Sendable (CometChatException?) -> Void) -> Void

    static var live: StickerSDK {
        StickerSDK(
            isExtensionEnabled: { id, onSuccess, onError in
                CometChat.isExtensionEnabled(extensionId: id, onSuccess: onSuccess, onError: onError)
            },
            callExtension: { slug, type, endPoint, body, onSuccess, onError in
                CometChat.callExtension(slug: slug, type: type, endPoint: endPoint, body: body,
                                        onSuccess: onSuccess, onError: onError)
            })
    }
}
