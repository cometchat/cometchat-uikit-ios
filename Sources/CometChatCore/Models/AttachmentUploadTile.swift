import Foundation

/// Where a staged attachment came from — Android's `AttachmentSource`
/// (`chatuikit-core/…/core/models/AttachmentUploadTile.kt`). Carried on the tile; send
/// composition buckets by ``AttachmentUploadTile/category`` and does not read it, and both
/// toolkits stage with `.picker` only.
public enum AttachmentSource: CaseIterable, Hashable, Sendable {
    /// Chosen through a picker (camera, photo library, files).
    case picker
    /// Captured by the in-composer recorder.
    case recorder
}

/// A staged attachment's upload status — Android's `AttachmentUploadStatus`
/// (`AttachmentUploadTile.kt:34`), mapped from the SDK's upload callbacks.
public enum AttachmentUploadStatus: CaseIterable, Hashable, Sendable {
    /// In flight (`onFileProgress`) — cancel is offered.
    case uploading
    /// Uploaded (`onFileUploaded`) — sendable; remove is offered.
    case done
    /// The transfer failed (`onFileFailure`) — retry is offered.
    case failed
    /// The SDK refused the file (`onFileError`, e.g. size or type) — not retryable.
    case rejected
    /// Declared on Android and never assigned (android-bugs #29).
    case cancelled
}

/// Android's `defaultAttachmentCategory(mimeType)`: `image`, `video` or `audio` by the MIME
/// type's prefix, ignoring case; anything else `file`. Pickers override it — see
/// ``AttachmentUploadTile/category``.
public func defaultAttachmentCategory(_ mimeType: String) -> String {
    let mime = mimeType.lowercased()
    if KotlinText.startsWith(mime, "image/") { return "image" }
    if KotlinText.startsWith(mime, "video/") { return "video" }
    if KotlinText.startsWith(mime, "audio/") { return "audio" }
    return "file"
}

/// An uploaded attachment, as the SDK's `onFileUploaded` reports it — the five fields of the
/// SDK's `Attachment`, as a value.
///
/// Android keeps the SDK's `Attachment` on the tile. v6 keeps this value there, so the tile
/// stays `Sendable` and the pure layer can render the tray without the SDK; the store keeps
/// the SDK's own objects beside the tiles, by file id, and sends those — the SDK's
/// `Attachment` cannot be rebuilt with its size.
public struct UploadedAttachment: Hashable, Sendable {
    /// The file's name.
    public let fileName: String
    /// The file's extension.
    public let fileExtension: String
    /// The file's size, as the SDK reports it.
    public let fileSize: Double
    /// The file's MIME type.
    public let fileMimeType: String
    /// The uploaded file's remote URL.
    public let fileUrl: String

    /// An uploaded attachment from the SDK's five fields.
    public init(fileName: String, fileExtension: String, fileSize: Double, fileMimeType: String, fileUrl: String) {
        self.fileName = fileName
        self.fileExtension = fileExtension
        self.fileSize = fileSize
        self.fileMimeType = fileMimeType
        self.fileUrl = fileUrl
    }
}

/// One staged attachment in the composer's tray — Android's `AttachmentUploadTile`
/// (`chatuikit-core/…/core/models/AttachmentUploadTile.kt`), with its defaults.
///
/// Identity is ``fileId``: a tray re-created with the same ids keeps each tile's view (and
/// its progress animation).
public struct AttachmentUploadTile: Identifiable, Equatable, Sendable {
    /// `"<batchId>_<seq>"`, minted before upload; the SDK reports progress under it.
    public let fileId: String
    /// The display name.
    public let name: String
    /// The declared size, in bytes.
    public let size: Int64
    /// The file's MIME type.
    public let mimeType: String
    /// `image`, `video`, `audio` or `file` — decided by the picker the file came through,
    /// not its MIME type: a photo picked as a document stays `file`.
    public let category: String
    /// Upload progress, 0…100.
    public let percent: Int
    /// Bytes uploaded so far.
    public let loaded: Int64
    /// Bytes to upload; defaults to ``size``.
    public let total: Int64
    /// Where the upload stands.
    public let status: AttachmentUploadStatus
    /// Where the file came from.
    public let source: AttachmentSource
    /// A local preview path or URL, until the uploaded attachment's URL replaces it.
    public let localUri: String?
    /// A video's or audio's duration, when known.
    public let durationMillis: Int64?
    /// Set when the upload finishes; what gets sent.
    public let attachment: UploadedAttachment?
    /// Why a `failed` or `rejected` tile failed.
    public let error: CometChatError?

    /// ``fileId``.
    public var id: String { fileId }

    /// A tile — by default `uploading` from a picker, with no progress. `category` defaults
    /// to ``defaultAttachmentCategory(_:)`` of `mimeType`, and `total` to `size`.
    public init(fileId: String, name: String, size: Int64, mimeType: String,
                category: String? = nil, percent: Int = 0, loaded: Int64 = 0, total: Int64? = nil,
                status: AttachmentUploadStatus = .uploading, source: AttachmentSource = .picker,
                localUri: String? = nil, durationMillis: Int64? = nil,
                attachment: UploadedAttachment? = nil, error: CometChatError? = nil) {
        self.fileId = fileId
        self.name = name
        self.size = size
        self.mimeType = mimeType
        self.category = category ?? defaultAttachmentCategory(mimeType)
        self.percent = percent
        self.loaded = loaded
        self.total = total ?? size
        self.status = status
        self.source = source
        self.localUri = localUri
        self.durationMillis = durationMillis
        self.attachment = attachment
        self.error = error
    }

    /// Kotlin's data-class `copy`. A doubly optional argument sets the field to `nil` when
    /// passed `.some(nil)`.
    public func copy(name: String? = nil, size: Int64? = nil, mimeType: String? = nil, category: String? = nil,
                     percent: Int? = nil, loaded: Int64? = nil, total: Int64? = nil,
                     status: AttachmentUploadStatus? = nil, source: AttachmentSource? = nil,
                     localUri: String?? = nil, durationMillis: Int64?? = nil,
                     attachment: UploadedAttachment?? = nil, error: CometChatError?? = nil) -> AttachmentUploadTile {
        AttachmentUploadTile(fileId: fileId, name: name ?? self.name, size: size ?? self.size,
                             mimeType: mimeType ?? self.mimeType, category: category ?? self.category,
                             percent: percent ?? self.percent, loaded: loaded ?? self.loaded,
                             total: total ?? self.total, status: status ?? self.status,
                             source: source ?? self.source, localUri: localUri ?? self.localUri,
                             durationMillis: durationMillis ?? self.durationMillis,
                             attachment: attachment ?? self.attachment, error: error ?? self.error)
    }
}

/// A picked or captured file about to be staged and uploaded — Android's
/// `StagedAttachmentInput` (`AttachmentUploadTile.kt`), the hand-off from a picker to the
/// store's `stageAttachments`.
public struct StagedAttachmentInput: Hashable, Sendable {
    /// The file on disk, copied out of the picker.
    public let file: URL
    /// The display name.
    public let name: String
    /// The size, in bytes.
    public let size: Int64
    /// The file's MIME type.
    public let mimeType: String
    /// Decided by the picker; see ``AttachmentUploadTile/category``.
    public let category: String
    /// Where the file came from.
    public let source: AttachmentSource
    /// A local preview path or URL; the store uses ``file``'s path when `nil`.
    public let localUri: String?
    /// A video's or audio's duration, when known.
    public let durationMillis: Int64?

    /// An input from a picker by default; `category` defaults to
    /// ``defaultAttachmentCategory(_:)`` of `mimeType`.
    public init(file: URL, name: String, size: Int64, mimeType: String, category: String? = nil,
                source: AttachmentSource = .picker, localUri: String? = nil, durationMillis: Int64? = nil) {
        self.file = file
        self.name = name
        self.size = size
        self.mimeType = mimeType
        self.category = category ?? defaultAttachmentCategory(mimeType)
        self.source = source
        self.localUri = localUri
        self.durationMillis = durationMillis
    }
}
