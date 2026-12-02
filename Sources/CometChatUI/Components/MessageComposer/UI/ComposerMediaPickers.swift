import SwiftUI
import UIKit
import PhotosUI
import AVFoundation
import UniformTypeIdentifiers

// The system pickers the attachment menu opens — Compose's `rememberMediaSelectionState`
// (`shared/mediaselection/MediaSelectionUtils.kt`, ff3d94b42) on v5's choice of iOS picker
// (`CameraHandler.swift`, `MultiMediaPicker.swift`, origin/master-v5):
//
//   camera            UIImagePickerController, a photo           Compose `TakePicture`
//   image / video     PHPicker, images or videos                 `PickVisualMedia` / `PickMultipleVisualMedia`
//   audio / document  UIDocumentPicker, audio or any item        `GetContent` / `GetMultipleContents`
//
// No SDK: each picker copies what was picked out to a file of the composer's own and
// reports it as Android's `MediaSelectionResult` — the file, its name, size and MIME type.
// What happens next (stage into the tray, or send at once) is the composer's.

/// A picked file, copied out of the picker — Android's `MediaSelectionResult`.
struct ComposerPickedFile: Hashable, Sendable {
    /// `nil` when the copy failed — Android's `result.file == null` (MC:736).
    let file: URL?
    let name: String
    let size: Int64
    let mimeType: String
}

/// Which picker, and so which category a pick is staged or sent as (MC:823-851).
enum ComposerPickerKind: String, Hashable, Sendable {
    case camera, image, video, audio, document

    /// The category a staged pick gets: the picker decides, not the MIME type — except
    /// the visual-media pickers, which derive it per item (`nil`, MC:848-851).
    var stageCategory: String? {
        switch self {
        case .camera: return "image"
        case .image, .video: return nil
        case .audio: return "audio"
        case .document: return "file"
        }
    }

    /// The message type a single pick is sent as when multiple attachments are off
    /// (MC:823-844): the picker's, always.
    var sendType: String {
        switch self {
        case .camera, .image: return "image"
        case .video: return "video"
        case .audio: return "audio"
        case .document: return "file"
        }
    }
}

// MARK: - Files

enum ComposerMediaFiles {

    /// Android's `result.mimeType ?: "application/octet-stream"` (MC:740), from the extension.
    static func mimeType(forFileExtension ext: String) -> String {
        UTType(filenameExtension: ext.lowercased())?.preferredMIMEType ?? "application/octet-stream"
    }

    /// A MIME type for a type identifier, when the type has one.
    static func mimeType(forTypeIdentifier identifier: String) -> String? {
        UTType(identifier)?.preferredMIMEType
    }

    /// Android's staging rule for pasted and dropped media: a MIME type starting `image/`,
    /// `video/`, `audio/` or `application/` (MC:796-800, 1106-1109).
    static func isStageableMIME(_ mime: String) -> Bool {
        let m = mime.lowercased()
        return m.hasPrefix("image/") || m.hasPrefix("video/") || m.hasPrefix("audio/") || m.hasPrefix("application/")
    }

    /// The composer's own directory for picked copies — the app's temporary directory,
    /// as Android copies into its cache (`copyUriToFile`).
    static func stagingDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("cometchat-composer", isDirectory: true)
    }

    /// Copies `source` to a fresh folder under ``stagingDirectory()``, keeping its name.
    static func copyOut(_ source: URL, name: String? = nil) -> URL? {
        let folder = stagingDirectory().appendingPathComponent(UUID().uuidString, isDirectory: true)
        let fileName = (name?.isEmpty == false ? name! : source.lastPathComponent)
        let target = folder.appendingPathComponent(fileName)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: source, to: target)
            return target
        } catch {
            return nil
        }
    }

    /// Writes `data` to a fresh folder under ``stagingDirectory()``.
    static func write(_ data: Data, name: String) -> URL? {
        let folder = stagingDirectory().appendingPathComponent(UUID().uuidString, isDirectory: true)
        let target = folder.appendingPathComponent(name)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: target)
            return target
        } catch {
            return nil
        }
    }

    static func fileSize(_ url: URL) -> Int64 {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
        return Int64(size)
    }

    /// A picked file on disk, described.
    static func picked(_ url: URL?, name: String? = nil, mimeType: String? = nil) -> ComposerPickedFile {
        guard let url else {
            return ComposerPickedFile(file: nil, name: name ?? "", size: 0,
                                      mimeType: mimeType ?? "application/octet-stream")
        }
        return ComposerPickedFile(file: url, name: name ?? url.lastPathComponent, size: fileSize(url),
                                  mimeType: mimeType ?? Self.mimeType(forFileExtension: url.pathExtension))
    }

    /// Loads an item provider's file for `typeIdentifier` and copies it out — the file the
    /// provider hands over lives only for the callback.
    @MainActor
    static func load(_ provider: NSItemProvider, typeIdentifier: String) async -> ComposerPickedFile {
        let suggested = provider.suggestedName
        let mime = mimeType(forTypeIdentifier: typeIdentifier)
        let ext = UTType(typeIdentifier)?.preferredFilenameExtension
        return await withCheckedContinuation { continuation in
            _ = provider.loadFileRepresentation(forTypeIdentifier: typeIdentifier) { url, _ in
                guard let url else {
                    continuation.resume(returning: picked(nil, name: suggested, mimeType: mime))
                    return
                }
                var name = suggested ?? url.deletingPathExtension().lastPathComponent
                if let ext, (name as NSString).pathExtension.isEmpty { name += ".\(ext)" }
                let copy = copyOut(url, name: name)
                continuation.resume(returning: picked(copy, name: name, mimeType: mime))
            }
        }
    }

    /// Android's `extractMediaDurationMillis` (`MediaDurationUtils.kt:13-32`): a video's or
    /// audio's duration, read once at staging; `nil` for anything else or when unreadable.
    static func durationMillis(of file: URL, mimeType: String) async -> Int64? {
        let mime = mimeType.lowercased()
        guard mime.hasPrefix("video/") || mime.hasPrefix("audio/") else { return nil }
        guard let duration = try? await AVURLAsset(url: file).load(.duration) else { return nil }
        let seconds = CMTimeGetSeconds(duration)
        guard seconds.isFinite, seconds > 0 else { return nil }
        let millis = Int64((seconds * 1000).rounded())
        return millis > 0 ? millis : nil
    }

    /// Android's `stageResultsAs` (MC:733-756): a file that is missing is reported and
    /// skipped; the rest become staging inputs with the category given, or the MIME type's.
    @MainActor
    static func stagingInputs(_ results: [ComposerPickedFile], category: String?,
                              onMissing: (ComposerPickedFile) -> Void) async -> [StagedAttachmentInput] {
        var inputs: [StagedAttachmentInput] = []
        for result in results {
            guard let file = result.file, FileManager.default.fileExists(atPath: file.path) else {
                onMissing(result)
                continue
            }
            let mime = result.mimeType
            let size = result.size > 0 ? result.size : fileSize(file)
            inputs.append(StagedAttachmentInput(
                file: file, name: result.name, size: size, mimeType: mime,
                category: category ?? defaultAttachmentCategory(mime), source: .picker,
                durationMillis: await durationMillis(of: file, mimeType: mime)))
        }
        return inputs
    }

    /// The first registered type of `provider` whose MIME type is stageable — how a pasted
    /// or dropped item is read. An item with any text representation is text, not media
    /// (android-bugs D-59).
    static func stageableType(of provider: NSItemProvider) -> String? {
        stageableType(in: provider.registeredTypeIdentifiers)
    }

    /// The same rule over one item's type identifiers.
    static func stageableType(in types: [String]) -> String? {
        if types.contains(where: { UTType($0)?.conforms(to: .text) == true }) { return nil }
        return types.first { id in
            guard let type = UTType(id), !type.conforms(to: .url) else { return false }
            return type.preferredMIMEType.map(isStageableMIME) ?? false
        }
    }
}

// MARK: - PHPicker

/// The photo library — v5's `MultiMediaPicker.presentMediaLibrary` (PHPicker), images or
/// videos, up to `selectionLimit`.
struct ComposerPhotoPicker: UIViewControllerRepresentable {
    let kind: ComposerPickerKind
    let selectionLimit: Int
    let onFinish: ([NSItemProvider]) -> Void

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var config = PHPickerConfiguration()
        config.selectionLimit = selectionLimit
        config.filter = kind == .video ? .videos : .images
        let picker = PHPickerViewController(configuration: config)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {
        context.coordinator.onFinish = onFinish
    }

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        var onFinish: ([NSItemProvider]) -> Void
        init(onFinish: @escaping ([NSItemProvider]) -> Void) { self.onFinish = onFinish }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            onFinish(results.map(\.itemProvider))
        }
    }

    /// The type a picked item is read as — its image or movie representation.
    static func typeIdentifier(for provider: NSItemProvider, kind: ComposerPickerKind) -> String? {
        let wanted: UTType = kind == .video ? .movie : .image
        return provider.registeredTypeIdentifiers.first { UTType($0)?.conforms(to: wanted) == true }
    }
}

// MARK: - UIDocumentPicker

/// Audio or any document — v5's `presentAudioLibrary` / `presentDocuments`
/// (UIDocumentPicker), imported as copies.
struct ComposerDocumentPicker: UIViewControllerRepresentable {
    let kind: ComposerPickerKind
    let allowsMultipleSelection: Bool
    let onFinish: ([URL]) -> Void

    /// Compose's `"audio/*"` and `"*/*"` (MSU:531-555).
    var contentTypes: [UTType] { kind == .audio ? [.audio] : [.item] }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: contentTypes, asCopy: true)
        picker.allowsMultipleSelection = allowsMultipleSelection
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {
        context.coordinator.onFinish = onFinish
    }

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        var onFinish: ([URL]) -> Void
        init(onFinish: @escaping ([URL]) -> Void) { self.onFinish = onFinish }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            onFinish(urls)
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
            onFinish([])
        }
    }
}

// MARK: - Camera

/// The camera, for a photo — v5's `CameraHandler.presentCamera` (UIImagePickerController).
struct ComposerCameraPicker: UIViewControllerRepresentable {
    let onFinish: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.mediaTypes = [UTType.image.identifier]
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {
        context.coordinator.onFinish = onFinish
    }

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        var onFinish: (UIImage?) -> Void
        init(onFinish: @escaping (UIImage?) -> Void) { self.onFinish = onFinish }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onFinish(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinish(nil)
        }
    }

    /// Why the camera cannot open, or `nil` — Compose raises its permission refusal as
    /// `MEDIA_SELECTION_ERROR` (MSU:308; MC:852-853).
    static func unavailableReason(sourceAvailable: Bool, authorization: AVAuthorizationStatus) -> String? {
        if !sourceAvailable { return "Camera not available" }
        switch authorization {
        case .denied, .restricted: return "Camera permission denied"
        default: return nil
        }
    }

    /// Compose writes the capture to `photo_<time>.jpg` as JPEG (`createTempFileForCapture`;
    /// MSU:458-465).
    static func captureFile(_ image: UIImage, now: Date = Date()) -> ComposerPickedFile {
        let name = "photo_\(Int64(now.timeIntervalSince1970 * 1000)).jpg"
        let url = image.jpegData(compressionQuality: 0.9).flatMap { ComposerMediaFiles.write($0, name: name) }
        return ComposerMediaFiles.picked(url, name: name, mimeType: "image/jpeg")
    }
}
