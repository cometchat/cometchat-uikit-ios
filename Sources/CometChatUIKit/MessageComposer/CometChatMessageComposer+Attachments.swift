import UIKit
import AVFoundation
import PhotosUI
import UniformTypeIdentifiers
import CometChatSDK
import CometChatCore

// Attachments — KT:391-503, 2571-3263, 3563-3591: the menu (as v5's sheet), each option's
// callback then its default, the pickers, staging into the tray or sending at once, the
// cap's toasts, the tray's taps, and paste / drop.

extension CometChatMessageComposer {

    /// KT:2913, 3109.
    static let mediaSelectionErrorCode = "MEDIA_SELECTION_ERROR"

    // MARK: - The tray (KT:443-503)

    /// `setupAttachmentTray` (KT:443-455).
    func setupAttachmentTray() {
        attachmentTray.onCancel = { [weak self] in self?.messageComposerStore.removeAttachment($0) }
        attachmentTray.onRemove = { [weak self] in self?.messageComposerStore.removeAttachment($0) }
        attachmentTray.onRetry = { [weak self] in self?.messageComposerStore.retryAttachment($0) }
        attachmentTray.onClick = { [weak self] in self?.openStagedAttachmentPreview($0) }
        attachmentTray.onRejected = { [weak self] in self?.showAttachmentErrorSnackbar($0) }
    }

    /// `updateAttachmentTray` (KT:496-503).
    func updateAttachmentTray(_ tiles: [AttachmentUploadTile]) {
        let show = enableMultipleAttachments && !tiles.isEmpty
        attachmentTray.isHidden = !show
        attachmentTray.submit(tiles)
        updateSendButtonState(KotlinString.isNotBlank(textView.model.string))
        updateButtonVisibility()
        updateMultilineRow2Visibility()
        invalidateIntrinsicContentSize()
    }

    /// `openStagedAttachmentPreview` (KT:463-493): an image in the Kit's viewer, a video in
    /// the system player — the local copy while it exists, else the uploaded URL.
    func openStagedAttachmentPreview(_ tile: AttachmentUploadTile) {
        switch tile.category {
        case "image":
            guard let model = tile.localUri ?? tile.attachment?.fileUrl else { return }
            let url = model.hasPrefix("/") ? "file://\(model)" : model
            let viewer = CometChatMediaViewer(request: MediaViewerRequest(url: url, fileName: tile.name,
                                                                          mimeType: tile.mimeType))
            MediaViewerPresenter.present(viewer, from: self)
        case "video":
            let url: URL?
            if let local = tile.localUri, local.hasPrefix("/"), FileManager.default.fileExists(atPath: local) {
                url = URL(fileURLWithPath: local)
            } else {
                url = (tile.localUri ?? tile.attachment?.fileUrl).flatMap(URL.init(string:))
            }
            if let url { SystemVideoPlayer.present(url: url, from: self) }
        default:
            break
        }
    }

    /// `showAttachmentErrorSnackbar` (KT:433-437): the SDK's reason, verbatim.
    func showAttachmentErrorSnackbar(_ tile: AttachmentUploadTile) {
        let reason = tile.error?.message
        let message = reason.flatMap { KotlinString.isBlank($0) ? nil : $0 } ?? CometChatStrings.attachmentUploadFailed
        ComposerSnackbar.show(message, above: self, theme: theme)
    }

    // MARK: - The cap (KT:409-424, 3074-3139)

    /// Gate A (KT:409-416): a full tray refuses the picker, with the limit toast.
    func canOpenAttachmentPicker() -> Bool {
        if !enableMultipleAttachments { return true }
        let maxCount = messageComposerStore.maxAttachmentCount
        if messageComposerStore.attachmentTiles.count + pendingStagingCount < maxCount { return true }
        showAttachmentLimitToast(maxCount)
        return false
    }

    func showAttachmentLimitToast(_ maxCount: Int) {
        showToast(CometChatStrings.attachmentCountExceeded(maxCount))
    }

    /// `remainingAttachmentSlots` (KT:3074-3078).
    func remainingAttachmentSlots() -> Int {
        max(messageComposerStore.maxAttachmentCount - messageComposerStore.attachmentTiles.count - pendingStagingCount, 0)
    }

    /// `toastRemainingSlotsHint` (KT:3128-3139): only when part of the cap is used.
    func toastRemainingSlotsHint() {
        if !enableMultipleAttachments { return }
        let remaining = remainingAttachmentSlots()
        if remaining >= 1 && remaining < messageComposerStore.maxAttachmentCount {
            showToast(CometChatStrings.attachmentRemainingSlots(remaining))
        }
    }

    // MARK: - The menu (KT:2577-2739)

    /// `toggleAttachmentPopup` — as v5's sheet (android-bugs D-73).
    func toggleAttachmentPopup() {
        if isAttachmentPopupOpen {
            presentedAttachmentSheet?.dismiss(animated: true)
            return
        }
        guard let host = presentingController else { return }
        // The button does not change while the menu is open, as v5's (CCMC:1121-1159; spec 4.4).
        isAttachmentPopupOpen = true
        let options = messageComposerStore.getDefaultAttachmentOptions(
            cameraTitle: CometChatStrings.composerCamera, cameraIcon: "camera.fill",
            imageTitle: CometChatStrings.composerAttachImage, imageIcon: "photo.fill",
            videoTitle: CometChatStrings.composerAttachVideo, videoIcon: "video.fill",
            audioTitle: CometChatStrings.composerAttachAudio, audioIcon: "music.note",
            fileTitle: CometChatStrings.composerAttachDocument, fileIcon: "doc.on.doc.fill",
            // v5's extension glyphs, from the Kit's catalog (spec 11.10).
            pollTitle: CometChatStrings.poll, pollIcon: CometChatAsset.poll.rawValue,
            collaborativeDocumentTitle: CometChatStrings.composerCollaborativeDocument,
            collaborativeDocumentIcon: CometChatAsset.collaborativeDocument.rawValue,
            collaborativeWhiteboardTitle: CometChatStrings.composerCollaborativeWhiteboard,
            collaborativeWhiteboardIcon: CometChatAsset.collaborativeWhiteboard.rawValue)
        // The menu's surface follows the composer's one gate, not a second reading of it.
        let sheet = ComposerAttachmentSheet(options: options, theme: theme, isMaterial: chromeIsMaterial)
        sheet.onSelect = { [weak self] option in self?.attachmentOptionSelected(option) }
        sheet.onDismiss = { [weak self] in
            guard let self else { return }
            self.isAttachmentPopupOpen = false
            self.presentedAttachmentSheet = nil
        }
        presentedAttachmentSheet = sheet
        endEditing(true)
        host.present(sheet, animated: true)
    }

    /// Each option's callback, then its default (KT:2662-2729).
    func attachmentOptionSelected(_ option: ComposerAttachmentOption) {
        switch option.id {
        case ComposerAttachmentOption.idCamera:
            if onCameraClick?() != true { launchCamera() }
        case ComposerAttachmentOption.idImage:
            if onImageClick?() != true { launchPhotoPicker(.image) }
        case ComposerAttachmentOption.idVideo:
            if onVideoClick?() != true { launchPhotoPicker(.video) }
        case ComposerAttachmentOption.idAudio:
            if onAudioClick?() != true { launchDocumentPicker(.audio) }
        case ComposerAttachmentOption.idDocument:
            if onDocumentClick?() != true { launchDocumentPicker(.document) }
        case ComposerAttachmentOption.idPoll:
            if onPollClick?() != true { showCreatePollBottomSheet() }
        case ComposerAttachmentOption.idCollaborativeDocument:
            if onCollaborativeDocumentClick?() != true {
                messageComposerStore.createCollaborativeDocument(onSuccess: {}, onError: { [weak self] error in
                    self?.collaborativeCallFailed(error)
                })
            }
        case ComposerAttachmentOption.idCollaborativeWhiteboard:
            if onCollaborativeWhiteboardClick?() != true {
                messageComposerStore.createCollaborativeWhiteboard(onSuccess: {}, onError: { [weak self] error in
                    self?.collaborativeCallFailed(error)
                })
            }
        default:
            onAttachmentOptionClick?(option)
        }
    }

    /// KT:2695-2701: a toast with the reason, then `onError`.
    func collaborativeCallFailed(_ error: CometChatError) {
        showToast(error.message.isEmpty ? CometChatStrings.somethingWentWrong : error.message)
        reportError(error)
    }

    // MARK: - Poll (KT:2749-2821)

    /// `showCreatePollBottomSheet`: the form; a failure shows in it and reaches `onError`.
    func showCreatePollBottomSheet() {
        guard let host = presentingController else { return }
        let form = CometChatCreatePoll()
        let nav = UINavigationController(rootViewController: form)
        form.set(onSubmitClick: { [weak self, weak form, weak nav] question, options in
            guard let self, let form else { return }
            form.set(progressVisible: true)
            form.set(errorStateVisible: false)
            self.messageComposerStore.createPoll(question: question, options: options, onSuccess: {
                // Closed once the progress alert is gone: dismissing during its animation
                // would take down only the alert (KT:2772-2775 always closes).
                form.set(progressVisible: false) { [weak self] in
                    if let nav { self?.closePollSheet(nav) }
                }
            }, onError: { [weak self] error in
                form.set(progressVisible: false)
                form.set(errorStateVisible: true)
                form.set(errorMessage: error.message.isEmpty ? CometChatStrings.somethingWentWrong : error.message)
                self?.reportError(error)
            })
        })
        form.set(onBack: { [weak nav] in nav?.dismiss(animated: true) })
        nav.modalPresentationStyle = .pageSheet
        host.present(nav, animated: true)
    }

    // MARK: - Pickers (KT:3000-3263)

    enum PickerKind { case camera, image, video, audio, document }

    /// `launchCameraWithMediaHelper` (KT:3000-3025). A device with no camera, or a refusal,
    /// is `MEDIA_SELECTION_ERROR` (android-bugs D-61).
    func launchCamera() {
        if !canOpenAttachmentPicker() { return }
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else {
            reportError(CometChatError(code: Self.mediaSelectionErrorCode, message: "Camera not available"))
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .denied, .restricted:
            return
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor [weak self] in if granted { self?.presentCamera() } }
            }
        default:
            presentCamera()
        }
    }

    private func presentCamera() {
        guard let host = presentingController else { return }
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.mediaTypes = [UTType.image.identifier]
        let delegate = ComposerPickerDelegate()
        delegate.onImage = { [weak self] image in
            guard let image else { return }
            self?.handleCameraResult(image)
        }
        picker.delegate = delegate
        pickerDelegate = delegate
        host.present(picker, animated: true)
    }

    /// Image and video (KT:3031-3067, 3145-3181): the photo picker, capped at the free
    /// slots but never under two with multiple attachments on (`coerceIn(2, …)`).
    func launchPhotoPicker(_ kind: PickerKind) {
        if !canOpenAttachmentPicker() { return }
        guard let host = presentingController else { return }
        var config = PHPickerConfiguration()
        config.filter = kind == .video ? .videos : .images
        config.selectionLimit = enableMultipleAttachments ? max(remainingAttachmentSlots(), 2) : 1
        let picker = PHPickerViewController(configuration: config)
        let delegate = ComposerPickerDelegate()
        delegate.onPhotos = { [weak self] results in self?.handlePhotoResults(results, kind: kind) }
        picker.delegate = delegate
        pickerDelegate = delegate
        host.present(picker, animated: true)
    }

    /// Audio and documents (KT:3187-3263): the remaining-slots hint, then the picker.
    func launchDocumentPicker(_ kind: PickerKind) {
        if !canOpenAttachmentPicker() { return }
        toastRemainingSlotsHint()
        guard let host = presentingController else { return }
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: kind == .audio ? [.audio] : [.item],
                                                    asCopy: true)
        picker.allowsMultipleSelection = enableMultipleAttachments
        let delegate = ComposerPickerDelegate()
        delegate.onDocuments = { [weak self] urls in self?.handleDocumentResults(urls, kind: kind) }
        picker.delegate = delegate
        pickerDelegate = delegate
        host.present(picker, animated: true)
    }

    // MARK: - Results (KT:2837-2917)

    func handleCameraResult(_ image: UIImage) {
        let name = "photo_\(Int64(Date().timeIntervalSince1970 * 1000)).jpg"
        let file = image.jpegData(compressionQuality: 0.9).flatMap { ComposerMediaFiles.write($0, name: name) }
        if enableMultipleAttachments {
            if let file, FileManager.default.fileExists(atPath: file.path) {
                messageComposerStore.stageAttachments([ComposerMediaFiles.stagedInput(file, mimeType: "image/jpeg",
                                                                                         category: nil)])
            }
            return
        }
        guard let file, FileManager.default.fileExists(atPath: file.path) else {
            showToast(CometChatStrings.composerFileNotExist)
            return
        }
        messageComposerStore.sendMediaMessage(file, contentType: "image")
    }

    func handlePhotoResults(_ results: [PHPickerResult], kind: PickerKind) {
        guard !results.isEmpty else { return }
        let providers = results.map(\.itemProvider)
        let wanted: UTType = kind == .video ? .movie : .image
        if enableMultipleAttachments {
            let remaining = remainingAttachmentSlots()
            if providers.count > remaining { showAttachmentLimitToast(messageComposerStore.maxAttachmentCount) }
            stageAsync(Array(providers.prefix(remaining)), category: nil) { provider in
                provider.registeredTypeIdentifiers.first { UTType($0)?.conforms(to: wanted) == true }
            }
            return
        }
        // One pick, sent with its MIME type's kind (KT:2900-2905; android-bugs D-11).
        guard let provider = providers.first,
              let type = provider.registeredTypeIdentifiers.first(where: { UTType($0)?.conforms(to: wanted) == true })
        else { return }
        Task { @MainActor [weak self] in
            let picked = await ComposerMediaFiles.load(provider, typeIdentifier: type)
            guard let self, let file = picked.file else {
                self?.reportError(CometChatError(code: Self.mediaSelectionErrorCode, message: "Media selection failed"))
                return
            }
            self.messageComposerStore.sendMediaMessage(file, contentType: ComposerMediaFiles.contentType(picked.mimeType))
        }
    }

    func handleDocumentResults(_ urls: [URL], kind: PickerKind) {
        guard !urls.isEmpty else { return }
        if enableMultipleAttachments {
            let category = kind == .document ? "file" : "audio"
            let remaining = remainingAttachmentSlots()
            if urls.count > remaining { showAttachmentLimitToast(messageComposerStore.maxAttachmentCount) }
            let kept = Array(urls.prefix(remaining))
            pendingStagingCount += kept.count
            Task { @MainActor [weak self] in
                var inputs: [StagedAttachmentInput] = []
                for url in kept {
                    guard let copy = ComposerMediaFiles.copyOut(url) else { continue }
                    inputs.append(await ComposerMediaFiles.stagedInputWithDuration(copy, category: category))
                }
                guard let self else { return }
                if !inputs.isEmpty { self.messageComposerStore.stageAttachments(inputs) }
                self.pendingStagingCount -= kept.count
            }
            return
        }
        guard let url = urls.first, let copy = ComposerMediaFiles.copyOut(url) else { return }
        let contentType = kind == .document ? "file" : ComposerMediaFiles.contentType(
            ComposerMediaFiles.mimeType(forFileExtension: copy.pathExtension))
        messageComposerStore.sendMediaMessage(copy, contentType: contentType)
    }

    /// `stageAsync` (KT:3086-3120): the slots reserved while the files are copied.
    func stageAsync(_ providers: [NSItemProvider], category: String?,
                    type: @escaping (NSItemProvider) -> String?) {
        guard !providers.isEmpty else { return }
        pendingStagingCount += providers.count
        Task { @MainActor [weak self] in
            var inputs: [StagedAttachmentInput] = []
            for provider in providers {
                guard let t = type(provider) else { continue }
                let picked = await ComposerMediaFiles.load(provider, typeIdentifier: t)
                guard let file = picked.file else { continue }
                inputs.append(await ComposerMediaFiles.stagedInputWithDuration(file, mimeType: picked.mimeType,
                                                                                 category: category))
            }
            guard let self else { return }
            if !inputs.isEmpty { self.messageComposerStore.stageAttachments(inputs) }
            self.pendingStagingCount -= providers.count
        }
    }

    // MARK: - Paste and drop (KT:3563-3591)

    /// `setupReceiveContent`: pasted, keyboard-inserted or dropped media is staged with
    /// multiple attachments on and ignored with them off; text pastes as usual.
    func setupReceiveContent() {
        textView.onReceiveMedia = { [weak self] providers in
            guard let self else { return false }
            if self.enableMultipleAttachments { self.stageReceivedContent(providers) }
            return true
        }
    }

    /// `stageReceivedContent` (KT:3580-3591).
    func stageReceivedContent(_ providers: [NSItemProvider]) {
        let remaining = remainingAttachmentSlots()
        if providers.count > remaining { showAttachmentLimitToast(messageComposerStore.maxAttachmentCount) }
        stageAsync(Array(providers.prefix(remaining)), category: nil) { ComposerMediaFiles.stageableType(of: $0) }
    }
}

// MARK: - Picker delegate

@MainActor
final class ComposerPickerDelegate: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate,
                                    PHPickerViewControllerDelegate, UIDocumentPickerDelegate {
    var onImage: ((UIImage?) -> Void)?
    var onPhotos: (([PHPickerResult]) -> Void)?
    var onDocuments: (([URL]) -> Void)?

    func imagePickerController(_ picker: UIImagePickerController,
                               didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        let image = info[.originalImage] as? UIImage
        picker.dismiss(animated: true) { self.onImage?(image) }
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { picker.dismiss(animated: true) }

    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true) { self.onPhotos?(results) }
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        onDocuments?(urls)
    }
}

// MARK: - Files

/// What the pickers hand back, copied to files of the composer's own.
@MainActor
enum ComposerMediaFiles {

    struct Picked {
        let file: URL?
        let name: String
        let mimeType: String
    }

    static func mimeType(forFileExtension ext: String) -> String {
        UTType(filenameExtension: ext.lowercased())?.preferredMIMEType ?? "application/octet-stream"
    }

    /// `MediaUtils.getContentType` (MediaUtils:556-566): the MIME type's kind.
    static func contentType(_ mime: String) -> String {
        if mime.hasPrefix("image/") { return "image" }
        if mime.hasPrefix("video/") { return "video" }
        if mime.hasPrefix("audio/") { return "audio" }
        return "file"
    }

    /// Android's receive-content types: `image/*`, `video/*`, `audio/*`, `application/*`
    /// (KT:163). An item with a text representation is text (android-bugs D-59).
    nonisolated static func stageableType(of provider: NSItemProvider) -> String? {
        let types = provider.registeredTypeIdentifiers
        if types.contains(where: { UTType($0)?.conforms(to: .text) == true }) { return nil }
        return types.first { id in
            guard let type = UTType(id), !type.conforms(to: .url), let mime = type.preferredMIMEType?.lowercased()
            else { return false }
            return mime.hasPrefix("image/") || mime.hasPrefix("video/") || mime.hasPrefix("audio/")
                || mime.hasPrefix("application/")
        }
    }

    static func stagingDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("cometchat-composer", isDirectory: true)
    }

    static func copyOut(_ source: URL, name: String? = nil) -> URL? {
        let folder = stagingDirectory().appendingPathComponent(UUID().uuidString, isDirectory: true)
        let target = folder.appendingPathComponent(name.flatMap { $0.isEmpty ? nil : $0 } ?? source.lastPathComponent)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: source, to: target)
            return target
        } catch {
            return nil
        }
    }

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
        Int64((try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
    }

    /// `stagedInputFromFile` (KT:2956-2965).
    static func stagedInput(_ file: URL, mimeType: String, category: String?) -> StagedAttachmentInput {
        StagedAttachmentInput(file: file, name: file.lastPathComponent, size: fileSize(file), mimeType: mimeType,
                              category: category, source: .picker, localUri: file.path)
    }

    /// `stagedInputFromUri` (KT:2935-2953), with the duration read once.
    static func stagedInputWithDuration(_ file: URL, mimeType: String? = nil, category: String?) async -> StagedAttachmentInput {
        let mime = mimeType ?? Self.mimeType(forFileExtension: file.pathExtension)
        return StagedAttachmentInput(file: file, name: file.lastPathComponent, size: fileSize(file), mimeType: mime,
                                     category: category, source: .picker, localUri: file.path,
                                     durationMillis: await durationMillis(of: file, mimeType: mime))
    }

    /// `extractMediaDurationMillis`.
    static func durationMillis(of file: URL, mimeType: String) async -> Int64? {
        let mime = mimeType.lowercased()
        guard mime.hasPrefix("video/") || mime.hasPrefix("audio/") else { return nil }
        guard let duration = try? await AVURLAsset(url: file).load(.duration) else { return nil }
        let seconds = CMTimeGetSeconds(duration)
        guard seconds.isFinite, seconds > 0 else { return nil }
        let ms = Int64((seconds * 1000).rounded())
        return ms > 0 ? ms : nil
    }

    /// An item provider's file, copied out — the file it hands over lives only for the callback.
    static func load(_ provider: NSItemProvider, typeIdentifier: String) async -> Picked {
        let suggested = provider.suggestedName
        let type = UTType(typeIdentifier)
        let mime = type?.preferredMIMEType ?? "application/octet-stream"
        let ext = type?.preferredFilenameExtension
        return await withCheckedContinuation { continuation in
            _ = provider.loadFileRepresentation(forTypeIdentifier: typeIdentifier) { url, _ in
                guard let url else {
                    continuation.resume(returning: Picked(file: nil, name: suggested ?? "", mimeType: mime))
                    return
                }
                var name = suggested ?? url.deletingPathExtension().lastPathComponent
                if let ext, (name as NSString).pathExtension.isEmpty { name += ".\(ext)" }
                let folder = FileManager.default.temporaryDirectory
                    .appendingPathComponent("cometchat-composer", isDirectory: true)
                    .appendingPathComponent(UUID().uuidString, isDirectory: true)
                let target = folder.appendingPathComponent(name)
                let copied = (try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)) != nil
                    && (try? FileManager.default.copyItem(at: url, to: target)) != nil
                continuation.resume(returning: Picked(file: copied ? target : nil, name: name, mimeType: mime))
            }
        }
    }
}

// MARK: - The menu sheet

/// The attachment menu — v5's action sheet (`CometChatCompactMessageComposer.swift:1121-1158`,
/// origin/master-v5; `CometChatActionSheet`, `CometChatActionItem`): a grabber, radius 16, and
/// one row per option — a 24-pt icon in `iconTintHighlight`, 8 before the title in
/// `heading4Regular`, 12 / 16 padding — with 12 above and below the list; the detent is
/// rows × 50 (spec 11). An option runs once the sheet has gone (android-bugs D-74).
final class ComposerAttachmentSheet: UIViewController, UITableViewDataSource, UITableViewDelegate {
    let options: [ComposerAttachmentOption]
    let tableView = UITableView(frame: .zero, style: .plain)
    var onSelect: ((ComposerAttachmentOption) -> Void)?
    var onDismiss: (() -> Void)?
    private let theme: CometChatUIKitTheme
    private var chosen: ComposerAttachmentOption?

    /// Whether the menu's panel is Liquid Glass. The composer **hands this in** — its own
    /// `chromeIsMaterial`, which is `GlassRendering.isMaterial(renderPath:reduceTransparency:)`
    /// answered once in `applyStyle` — so there is one gate in this toolkit and the menu can
    /// never disagree with the composer that opened it. The menu is a panel of options the Kit
    /// draws itself, so it takes the treatment `MessagePopupViewController` gives the long-press
    /// card (appearance spec §4.22 row 22.2, §4.26); the `.pageSheet` only hosts it.
    let isMaterial: Bool

    /// The material behind the rows, for tests. `nil` off the glass path, where the view paints
    /// v5's opaque `background1` instead.
    private(set) var glassView: UIVisualEffectView?

    /// v5's detent per row (CCMC:1143-1158).
    static let rowHeight: CGFloat = 50
    /// v5's sheet radius (AS:90).
    static let cornerRadius: CGFloat = 16
    /// v5's list insets (AS:71-83).
    static let listInset: CGFloat = 12

    init(options: [ComposerAttachmentOption], theme: CometChatUIKitTheme, isMaterial: Bool) {
        self.options = options
        self.theme = theme
        self.isMaterial = isMaterial
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
        if let sheet = sheetPresentationController {
            let height = CGFloat(options.count) * Self.rowHeight
            sheet.detents = [.custom { _ in height }]
            sheet.prefersGrabberVisible = true
            sheet.preferredCornerRadius = Self.cornerRadius
        }
    }

    required init?(coder: NSCoder) { fatalError("built in code") }

    override func viewDidLoad() {
        super.viewDidLoad()
        // The glass path drops the panel's own fill and lets the material carry it — the rule
        // every Kit-drawn surface in this programme follows. Everywhere else (iOS 18–25, the
        // `.fallback` path, Reduce Transparency) this is v5's opaque `background1`, unchanged.
        view.backgroundColor = isMaterial ? .clear : theme.background1
        installGlass()
        view.accessibilityIdentifier = "cometchat.composer.attachmentMenu"
        tableView.translatesAutoresizingMaskIntoConstraints = false
        tableView.dataSource = self
        tableView.delegate = self
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 48
        tableView.backgroundColor = .clear
        tableView.separatorStyle = .none
        tableView.contentInset = UIEdgeInsets(top: Self.listInset, left: 0, bottom: Self.listInset, right: 0)
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "row")
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    /// Puts a `UIGlassEffect` view behind the rows — `MessagePopupViewController.installGlass`
    /// (`MessageList/MessagePopupViewController.swift:81-96`) applied to this panel. Radius 0:
    /// the sheet's own `preferredCornerRadius` already clips the presented view to v5's 16, so a
    /// second corner here would fight it, exactly as `CometChatGlassChrome` draws a bar whose
    /// clipping belongs to its host.
    private func installGlass() {
        guard isMaterial, #available(iOS 26.0, *) else { return }
        let glass = UIVisualEffectView(effect: UIGlassEffect())
        glass.translatesAutoresizingMaskIntoConstraints = false
        view.insertSubview(glass, at: 0)
        NSLayoutConstraint.activate([
            glass.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            glass.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            glass.topAnchor.constraint(equalTo: view.topAnchor),
            glass.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        glassView = glass
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        onDismiss?()
        if let chosen { onSelect?(chosen) }
        chosen = nil
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { options.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "row", for: indexPath)
        let option = options[indexPath.row]
        var content = cell.defaultContentConfiguration()
        content.text = option.title
        content.textProperties.font = theme.heading4Regular
        content.textProperties.color = theme.textPrimary
        content.image = option.icon.flatMap(Self.image)
        content.imageProperties.tintColor = theme.iconTintHighlight
        content.imageProperties.reservedLayoutSize = CGSize(width: 24, height: 24)
        content.imageProperties.maximumSize = CGSize(width: 24, height: 24)
        content.imageToTextPadding = 8
        content.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16)
        cell.contentConfiguration = content
        cell.backgroundColor = .clear
        cell.accessibilityIdentifier = "cometchat.composer.attachmentMenu.\(option.id)"
        return cell
    }

    /// An option's icon: the Kit's catalog asset, an SF Symbol, or the app's own image.
    static func image(_ name: String) -> UIImage? {
        if let asset = CometChatAsset(rawValue: name) { return asset.uiImage.withRenderingMode(.alwaysTemplate) }
        return UIImage(systemName: name) ?? UIImage(named: name)
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        chosen = options[indexPath.row]
        dismiss(animated: true)
    }

    /// Picks a row without a touch — tests and accessibility.
    func select(_ id: String) {
        chosen = options.first { $0.id == id }
        dismiss(animated: false)
    }
}

// MARK: - Snackbar

/// `CometChatSnackBar.show(root, message)` — a transient banner over the composer, in v5's
/// look (`CometChatErrorState`, ERR:15-111; spec 14.11): white `caption1Medium` on `error`,
/// radius 8, 12 padding, a white 20-pt close, 8 above the composer.
@MainActor
enum ComposerSnackbar {
    private static weak var current: UILabel?

    static func show(_ message: String, above view: UIView, theme: CometChatUIKitTheme) {
        current?.removeFromSuperview()
        let label = PaddedLabel()
        label.text = message
        label.numberOfLines = 2
        label.font = theme.caption1Medium
        label.textColor = theme.white
        label.backgroundColor = theme.error
        label.layer.cornerRadius = 8
        label.clipsToBounds = true
        label.accessibilityIdentifier = "cometchat.composer.snackbar"
        label.translatesAutoresizingMaskIntoConstraints = false
        label.closeButton.tintColor = theme.white
        label.closeButton.addAction(UIAction { [weak label] _ in label?.removeFromSuperview() }, for: .touchUpInside)
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),
            label.bottomAnchor.constraint(equalTo: view.topAnchor, constant: -8),
        ])
        current = label
        UIAccessibility.post(notification: .announcement, argument: message)
        Task { @MainActor [weak label] in
            try? await Task.sleep(for: .seconds(3))
            UIView.animate(withDuration: 0.25, animations: { label?.alpha = 0 }) { _ in label?.removeFromSuperview() }
        }
    }

    /// The banner: the text with v5's 12 padding, and the close button in the trailing 12.
    final class PaddedLabel: UILabel {
        static let padding: CGFloat = 12
        static let closeSize: CGFloat = 20
        let closeButton = UIButton(type: .system)
        private var textInsets: UIEdgeInsets {
            let p = Self.padding, trailing = p + Self.closeSize + 8
            return effectiveUserInterfaceLayoutDirection == .rightToLeft
                ? UIEdgeInsets(top: p, left: trailing, bottom: p, right: p)
                : UIEdgeInsets(top: p, left: p, bottom: p, right: trailing)
        }

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = true
            closeButton.setImage(UIImage(systemName: "xmark"), for: .normal)
            closeButton.accessibilityLabel = CometChatStrings.composerClose
            closeButton.accessibilityIdentifier = "cometchat.composer.snackbar.close"
            closeButton.translatesAutoresizingMaskIntoConstraints = false
            addSubview(closeButton)
            NSLayoutConstraint.activate([
                closeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Self.padding),
                closeButton.centerYAnchor.constraint(equalTo: centerYAnchor),
                closeButton.widthAnchor.constraint(equalToConstant: Self.closeSize),
                closeButton.heightAnchor.constraint(equalToConstant: Self.closeSize),
            ])
        }

        required init?(coder: NSCoder) { fatalError("built in code") }

        override func drawText(in rect: CGRect) {
            super.drawText(in: rect.inset(by: textInsets))
        }
        override func textRect(forBounds bounds: CGRect, limitedToNumberOfLines numberOfLines: Int) -> CGRect {
            let insets = textInsets
            let r = super.textRect(forBounds: bounds.inset(by: insets), limitedToNumberOfLines: numberOfLines)
            return r.inset(by: UIEdgeInsets(top: -insets.top, left: -insets.left, bottom: -insets.bottom, right: -insets.right))
        }
    }
}
