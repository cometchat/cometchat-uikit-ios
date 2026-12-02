import Foundation
import CometChatSDK

// The SDK calls the composer's view model makes directly — not through its data source —
// behind one seam, so a store test runs with no session and no network: the upload
// request, the file-count setting, typing, the extension call and the logged-in user
// (VM:337-341, 1187-1199, 1695-1721, 1950, 2011, 2072, 1885). The shipping values are
// `ComposerSDK.live`.

/// The upload request's callbacks, on the main actor — Android's `UploadFileListener`
/// (VM:1413-1457), with the SDK's exceptions translated.
struct ComposerUploadListener {
    var onFileProgress: @MainActor (_ fileId: String, _ loaded: Int64, _ total: Int64, _ percent: Int) -> Void
    var onFileUploaded: @MainActor (_ fileId: String, _ attachment: Attachment) -> Void
    var onFileFailure: @MainActor (_ fileId: String, _ error: CometChatError) -> Void
    var onFileError: @MainActor (_ fileId: String, _ error: CometChatError) -> Void
    var onComplete: @MainActor (_ rejected: [(fileId: String, error: CometChatError)],
                                _ failed: [(fileId: String, error: CometChatError)]) -> Void
}

/// One upload batch — the SDK's `UploadFileRequest`, as the store uses it.
@MainActor
protocol ComposerUploadRequest: AnyObject {
    /// The batch id the request was created with.
    var batchId: String { get }
    /// `uploadAttachments` with caller-minted file ids. Throws when a file cannot be read.
    func uploadAttachments(_ items: [(fileId: String, file: URL)], listener: ComposerUploadListener) throws
    /// `uploadAttachment` under an existing file id — the SDK's retry. Throws when the file
    /// cannot be read.
    func uploadAttachment(fileId: String, file: URL, listener: ComposerUploadListener) throws
    func removeAttachment(fileId: String)
    func clearAll()
}

/// A scheduled action that can be called off.
@MainActor
final class ComposerTimerToken {
    private var onCancel: (() -> Void)?
    init(onCancel: @escaping () -> Void) { self.onCancel = onCancel }
    func cancel() {
        onCancel?()
        onCancel = nil
    }
}

struct ComposerSDK {
    /// `CometChat.createUploadFileRequest(receiverId, receiverType).setBatchId(batchId)`
    /// and, for a thread, `.setParentMessageId(id)` (VM:1187-1190).
    var createUploadRequest: @MainActor (_ receiverId: String, _ receiverType: String,
                                         _ batchId: String, _ parentMessageId: Int?) -> any ComposerUploadRequest
    /// The server's file-count setting — Android's `SettingsRepo…fileCount`, the iOS SDK's
    /// `CometChat.getMaxFileCount()`.
    var maxFileCount: @MainActor () -> Int
    var startTyping: @MainActor (_ receiverId: String, _ receiverType: String) -> Void
    var endTyping: @MainActor (_ receiverId: String, _ receiverType: String) -> Void
    /// `CometChat.callExtension(slug, POST, endPoint, body)`; the error is `nil` when the
    /// SDK reports none.
    var callExtension: @MainActor (_ slug: String, _ endPoint: String, _ body: [String: Any],
                                   _ onSuccess: @escaping @MainActor () -> Void,
                                   _ onError: @escaping @MainActor (CometChatError?) -> Void) -> Void
    var loggedInUser: @MainActor () -> User?
    /// Runs `action` after `milliseconds` unless the token is cancelled — the typing
    /// debounce's `delay` (VM:1702-1705).
    var schedule: @MainActor (_ milliseconds: Int, _ action: @escaping @MainActor () -> Void) -> ComposerTimerToken
    /// A new batch id — Android's `UUID.randomUUID()`.
    var makeBatchId: @MainActor () -> String

    static var live: ComposerSDK { ComposerSDK(
        createUploadRequest: { receiverId, receiverType, batchId, parentMessageId in
            SDKUploadRequest(receiverId: receiverId, receiverType: receiverType,
                             batchId: batchId, parentMessageId: parentMessageId)
        },
        maxFileCount: { CometChat.getMaxFileCount() },
        startTyping: { receiverId, receiverType in
            CometChat.startTyping(indicator: TypingIndicator(receiverID: receiverId,
                                                             receiverType: ComposeMessages.receiverType(receiverType)))
        },
        endTyping: { receiverId, receiverType in
            CometChat.endTyping(indicator: TypingIndicator(receiverID: receiverId,
                                                           receiverType: ComposeMessages.receiverType(receiverType)))
        },
        callExtension: { slug, endPoint, body, onSuccess, onError in
            let boxedBody = SDKBox(body)
            liveCallExtension(slug, endPoint, boxedBody, onSuccess: onSuccess, onError: onError)
        },
        loggedInUser: { CometChat.getLoggedInUser() },
        schedule: { milliseconds, action in
            let task = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(milliseconds))
                guard !Task.isCancelled else { return }
                action()
            }
            return ComposerTimerToken { task.cancel() }
        },
        makeBatchId: { UUID().uuidString }) }

    /// A seeded store's seams: no SDK call, ever.
    static var inert: ComposerSDK {
        ComposerSDK(createUploadRequest: { _, _, batchId, _ in InertUploadRequest(batchId: batchId) },
                    maxFileCount: { 0 },
                    startTyping: { _, _ in },
                    endTyping: { _, _ in },
                    callExtension: { _, _, _, _, _ in },
                    loggedInUser: { nil },
                    schedule: { _, _ in ComposerTimerToken {} },
                    makeBatchId: { "" })
    }

    /// `nonisolated`: the SDK calls back on its own queue, and a main-actor closure there
    /// traps (traps.md). Results hop to the main queue in arrival order.
    nonisolated private static func liveCallExtension(_ slug: String, _ endPoint: String, _ body: SDKBox<[String: Any]>,
                                                      onSuccess: @escaping @MainActor () -> Void,
                                                      onError: @escaping @MainActor (CometChatError?) -> Void) {
        let success = SDKBox(onSuccess)
        let failure = SDKBox(onError)
        CometChat.callExtension(slug: slug, type: .post, endPoint: endPoint, body: body.value, onSuccess: { _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { success.value() } }
        }, onError: { exception in
            let error = exception.map { CometChatError($0) }
            DispatchQueue.main.async { MainActor.assumeIsolated { failure.value(error) } }
        })
    }
}

/// An upload request that uploads nothing.
@MainActor
final class InertUploadRequest: ComposerUploadRequest {
    let batchId: String
    init(batchId: String) { self.batchId = batchId }
    func uploadAttachments(_ items: [(fileId: String, file: URL)], listener: ComposerUploadListener) throws {}
    func uploadAttachment(fileId: String, file: URL, listener: ComposerUploadListener) throws {}
    func removeAttachment(fileId: String) {}
    func clearAll() {}
}

/// The SDK's `UploadFileRequest` behind ``ComposerUploadRequest``.
@MainActor
final class SDKUploadRequest: ComposerUploadRequest {
    private let request: UploadFileRequest
    let batchId: String
    /// Android keeps one listener for every batch (VM:357-358); the SDK holds a listener per
    /// call, so the adapter is kept and reused.
    private var adapter: UploadListenerAdapter?

    init(receiverId: String, receiverType: String, batchId: String, parentMessageId: Int?) {
        var request = CometChat.createUploadFileRequest(receiverId: receiverId,
                                                        receiverType: ComposeMessages.receiverType(receiverType))
            .setBatchId(batchId)
        if let parentMessageId { request = request.setParentMessageId(parentMessageId) }
        self.request = request
        self.batchId = request.getBatchId()
    }

    func uploadAttachments(_ items: [(fileId: String, file: URL)], listener: ComposerUploadListener) throws {
        let files = try items.map { UploadFileItem(fileId: $0.fileId, file: try Self.file($0.file)) }
        request.uploadAttachments(files, listener: adapter(for: listener))
    }

    func uploadAttachment(fileId: String, file: URL, listener: ComposerUploadListener) throws {
        request.uploadAttachment(fileId: fileId, file: try Self.file(file), listener: adapter(for: listener))
    }

    func removeAttachment(fileId: String) { request.removeAttachment(fileId: fileId) }

    func clearAll() { request.clearAll() }

    private func adapter(for listener: ComposerUploadListener) -> UploadListenerAdapter {
        if let adapter { return adapter }
        let made = UploadListenerAdapter(listener)
        adapter = made
        return made
    }

    /// The SDK uploads bytes, so the file is read here — Android hands the SDK a `File`.
    private static func file(_ url: URL) throws -> File {
        File(name: url.lastPathComponent, data: try Data(contentsOf: url))
    }
}

/// The SDK's `UploadFileListener`, forwarding to the store on the main queue in the order
/// the SDK reported. Nonisolated: the SDK calls it on its own queue.
final class UploadListenerAdapter: NSObject, UploadFileListener, @unchecked Sendable {
    private let listener: SDKBox<ComposerUploadListener>

    init(_ listener: ComposerUploadListener) {
        self.listener = SDKBox(listener)
    }

    private func onMain(_ body: @escaping @MainActor (ComposerUploadListener) -> Void) {
        let listener = self.listener
        let work = SDKBox(body)
        DispatchQueue.main.async { MainActor.assumeIsolated { work.value(listener.value) } }
    }

    func onFileProgress(fileId: String, loaded: Int64, total: Int64, percent: Int) {
        onMain { $0.onFileProgress(fileId, loaded, total, percent) }
    }

    func onFileUploaded(fileId: String, attachment: Attachment) {
        let boxed = SDKBox(attachment)
        onMain { $0.onFileUploaded(fileId, boxed.value) }
    }

    func onFileFailure(fileId: String, error: CometChatException) {
        let mapped = CometChatError(error)
        onMain { $0.onFileFailure(fileId, mapped) }
    }

    func onFileError(fileId: String, error: CometChatException) {
        let mapped = CometChatError(error)
        onMain { $0.onFileError(fileId, mapped) }
    }

    func onComplete(result: UploadResult) {
        let rejected = result.rejected.map { (fileId: $0.fileId, error: CometChatError($0.error)) }
        let failed = result.failed.map { (fileId: $0.fileId, error: CometChatError($0.error)) }
        onMain { $0.onComplete(rejected, failed) }
    }
}
