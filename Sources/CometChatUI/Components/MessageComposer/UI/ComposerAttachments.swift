import SwiftUI
import UIKit
import AVFoundation
import UniformTypeIdentifiers

// composer/attachments — states 12–16, 36 and 38: the attachment menu and its options, the
// pickers, the tray and its tiles, drop and paste into the tray, and the create-poll sheet.
// Behaviour is Compose's (MC, ff3d94b42); the look is v5's compact composer.
//
// - The attachment button toggles the menu, unless `onAttachmentClick` returns `true`
//   (MC:1491-1495). The menu lists `attachmentOptions` — the store's
//   `getDefaultAttachmentOptions`: the built-ins the flags allow, then the custom ones (D5).
//   A custom `secondaryButtonView` replaces the button AND the menu (android-bugs #11).
// - Each built-in runs its `on…Click` first; `true` skips the default (MC:1414-1475).
//   Camera, image and video open a system picker; audio and document the document picker,
//   after the remaining-slots hint; poll opens `CometChatCreatePoll` in a sheet; document
//   and whiteboard call the extension, with a toast and `onError` on failure. A custom
//   option goes to `onAttachmentOptionClick` (MC:1476-1481).
// - With multiple attachments on, a pick is staged into the tray (`onStageAttachments`,
//   the store's `stageAttachments`), a full tray refuses to open a picker with a toast,
//   and dropped or pasted media is staged too (MC:758-816, 872-884, 1104-1112). Off, a
//   pick is sent at once with the picker's type (`onSendMedia`, MC:823-844, 2939-2953).
// - The tray sits below the input row — below the recorder while recording — and shows
//   only with multiple attachments on (MC:1289-1311, 1336, 1731). Its ✕ removes a tile, a
//   failed tile retries, a rejected one shows the SDK's reason in an alert 8 pt above the
//   composer, and an uploaded image or video opens a preview (MC:1298-1308, 1932-1968,
//   2963-3009).
//
// The pure layer cannot reach the store or the SDK, and it cannot present the Kit's image
// viewer — `.cometChatImageViewer(request:)` lives in `CometChatSwiftUI` — so every one of
// those is a callback the connected layer wires (android-bugs D-57).

/// What tapping an uploaded tile opens (MC:2963-3009) — reported through the composer's
/// `onAttachmentPreview`, which the connected layer presents.
public enum ComposerAttachmentPreview: Hashable, Sendable {
    /// An image: the Kit's image viewer, on the staged local copy —
    /// `.cometChatImageViewer(request:)`. Download and share are no-ops for a local file.
    case imageViewer(MediaViewerRequest)
    /// A video: the system player — Android's `ACTION_VIEW` on the local copy, or the
    /// uploaded URL when the copy is gone.
    case systemVideoPlayer(url: URL, mimeType: String)
}

/// What the composer presents in its sheet, besides the menu.
enum ComposerAttachmentSheet: Identifiable, Equatable {
    /// PHPicker, images or videos.
    case photos(kind: ComposerPickerKind, limit: Int, multiple: Bool)
    /// The document picker, audio or any item. `cap` is how many picks are kept — Android
    /// copies at most one more than the free slots, so the trim still toasts (MSU:431-449).
    case documents(kind: ComposerPickerKind, multiple: Bool, cap: Int?)
    /// `CometChatCreatePoll` (MC:2027-2068).
    case createPoll

    var id: String {
        switch self {
        case .photos(let kind, let limit, let multiple): return "photos.\(kind.rawValue).\(limit).\(multiple)"
        case .documents(let kind, let multiple, let cap): return "documents.\(kind.rawValue).\(multiple).\(cap ?? -1)"
        case .createPoll: return "createPoll"
        }
    }
}

/// What choosing a menu option does, after its `on…Click` had its say.
enum AttachmentOptionEffect: Equatable {
    case toast(String)
    case present(ComposerAttachmentSheet)
    case camera
    case createCollaborativeDocument
    case createCollaborativeWhiteboard
    case custom(ComposerAttachmentOption)
}

extension CometChatMessageComposer {

    // MARK: - The options (D5)

    /// The eight built-in options, in the view model's order, with the titles and icons
    /// Compose hands to `getDefaultAttachmentOptions` (MC:1375-1392) — v5's SF Symbols
    /// (`MessagesDataSource.swift:866-882`) for the media five, v5's extension assets for the
    /// rest (`cc-poll`, `cc-collaborative-document`, `cc-collaborative-whiteboard`; appearance
    /// spec 11.10). The connected layer passes these titles and icons to the store's
    /// `getDefaultAttachmentOptions`, by id.
    public static var builtInAttachmentOptions: [ComposerAttachmentOption] {
        [
            .init(id: ComposerAttachmentOption.idCamera, title: CometChatStrings.composerCamera, icon: "camera.fill"),
            .init(id: ComposerAttachmentOption.idImage, title: CometChatStrings.composerAttachImage, icon: "photo.fill"),
            .init(id: ComposerAttachmentOption.idVideo, title: CometChatStrings.composerAttachVideo, icon: "video.fill"),
            .init(id: ComposerAttachmentOption.idAudio, title: CometChatStrings.composerAttachAudio, icon: "music.note"),
            .init(id: ComposerAttachmentOption.idDocument, title: CometChatStrings.composerAttachDocument,
                  icon: "doc.on.doc.fill"),
            .init(id: ComposerAttachmentOption.idPoll, title: CometChatStrings.poll, icon: CometChatAsset.poll.rawValue),
            .init(id: ComposerAttachmentOption.idCollaborativeDocument,
                  title: CometChatStrings.composerCollaborativeDocument,
                  icon: CometChatAsset.collaborativeDocument.rawValue),
            .init(id: ComposerAttachmentOption.idCollaborativeWhiteboard,
                  title: CometChatStrings.composerCollaborativeWhiteboard,
                  icon: CometChatAsset.collaborativeWhiteboard.rawValue),
        ]
    }

    /// The menu's rows: `attachmentOptions` less the built-ins this composer's flags hide
    /// (the eight `hide…Option`, and `cometChatMessageComposerHidden` above it). The store
    /// has already applied the initialiser's flags and the thread filter; the environment
    /// it cannot see.
    static func menuOptions(_ options: [ComposerAttachmentOption], visibility v: ComposerVisibility)
        -> [ComposerAttachmentOption] {
        options.filter { option in
            switch option.id {
            case ComposerAttachmentOption.idCamera: return !v.hideCameraOption
            case ComposerAttachmentOption.idImage: return !v.hideImageOption
            case ComposerAttachmentOption.idVideo: return !v.hideVideoOption
            case ComposerAttachmentOption.idAudio: return !v.hideAudioOption
            case ComposerAttachmentOption.idDocument: return !v.hideFileOption
            case ComposerAttachmentOption.idPoll: return !v.hidePollOption
            case ComposerAttachmentOption.idCollaborativeDocument: return !v.hideCollaborativeDocumentOption
            case ComposerAttachmentOption.idCollaborativeWhiteboard: return !v.hideCollaborativeWhiteboardOption
            default: return true
            }
        }
    }

    /// The rows — Compose maps each option to `MenuItem.withIcons(id, title, icon)` and
    /// nothing else (MC:1396-1402; android-bugs #98).
    static func menuItems(_ options: [ComposerAttachmentOption]) -> [ComposerAttachmentMenuItem] {
        options.map { ComposerAttachmentMenuItem(id: $0.id, title: $0.title, icon: $0.icon) }
    }

    // MARK: - The cap (MC:526-530, 857-884)

    /// `(maxAttachmentCount - tiles).coerceAtLeast(0)` (MC:529-530).
    static func remainingSlots(max: Int, tiles: Int) -> Int { Swift.max(max - tiles, 0) }

    /// The photo picker's limit with multiple attachments on: the free slots, but never
    /// under 2 — Android's multi-pick contract needs more than one, so with one slot free
    /// two can be picked and the store trims one with the count toast (MSU:391-398;
    /// android-bugs #97).
    static func photoSelectionLimit(remaining: Int) -> Int { Swift.max(remaining, 2) }

    /// What choosing a built-in or custom option does (MC:1411-1483). Each built-in's
    /// callback runs first and `true` skips the default; the remaining-slots hint and the
    /// full-tray refusal are Compose's (MC:860-884).
    static func attachmentOptionEffects(
        _ option: ComposerAttachmentOption, enableMultipleAttachments: Bool, remaining: Int, max: Int,
        onCameraClick: (() -> Bool)?, onImageClick: (() -> Bool)?, onVideoClick: (() -> Bool)?,
        onAudioClick: (() -> Bool)?, onDocumentClick: (() -> Bool)?, onPollClick: (() -> Bool)?,
        onCollaborativeDocumentClick: (() -> Bool)?, onCollaborativeWhiteboardClick: (() -> Bool)?
    ) -> [AttachmentOptionEffect] {
        let multiple = enableMultipleAttachments
        /// `launchIfSlotsRemain` (MC:874-884).
        func ifSlotsRemain(_ launch: AttachmentOptionEffect) -> [AttachmentOptionEffect] {
            if multiple && remaining <= 0 { return [.toast(CometChatStrings.attachmentCountExceeded(max))] }
            return [launch]
        }
        /// `toastRemainingSlotsHint` (MC:860-870).
        var hint: [AttachmentOptionEffect] {
            multiple && (1..<Swift.max(max, 1)).contains(remaining)
                ? [.toast(CometChatStrings.attachmentRemainingSlots(remaining))] : []
        }
        let cap = remaining + 1
        switch option.id {
        case ComposerAttachmentOption.idCamera:
            if onCameraClick?() == true { return [] }
            return ifSlotsRemain(.camera)
        case ComposerAttachmentOption.idImage, ComposerAttachmentOption.idVideo:
            let isImage = option.id == ComposerAttachmentOption.idImage
            if (isImage ? onImageClick : onVideoClick)?() == true { return [] }
            let kind: ComposerPickerKind = isImage ? .image : .video
            if multiple {
                return ifSlotsRemain(.present(.photos(kind: kind, limit: photoSelectionLimit(remaining: remaining),
                                                      multiple: true)))
            }
            return [.present(.photos(kind: kind, limit: 1, multiple: false))]
        case ComposerAttachmentOption.idAudio, ComposerAttachmentOption.idDocument:
            let isAudio = option.id == ComposerAttachmentOption.idAudio
            if (isAudio ? onAudioClick : onDocumentClick)?() == true { return [] }
            let kind: ComposerPickerKind = isAudio ? .audio : .document
            if multiple {
                return hint + ifSlotsRemain(.present(.documents(kind: kind, multiple: true, cap: cap)))
            }
            return [.present(.documents(kind: kind, multiple: false, cap: nil))]
        case ComposerAttachmentOption.idPoll:
            if onPollClick?() == true { return [] }
            return [.present(.createPoll)]
        case ComposerAttachmentOption.idCollaborativeDocument:
            if onCollaborativeDocumentClick?() == true { return [] }
            return [.createCollaborativeDocument]
        case ComposerAttachmentOption.idCollaborativeWhiteboard:
            if onCollaborativeWhiteboardClick?() == true { return [] }
            return [.createCollaborativeWhiteboard]
        default:
            return [.custom(option)]
        }
    }

    // MARK: - The tiles (MC:1289-1311, 2963-3009)

    /// `openStagedAttachmentPreview` (MC:2963-3009): an image opens in the viewer from its
    /// local copy (a bare path becomes `file://`), else the uploaded URL; a video in the
    /// system player from its local copy while the file exists, else the uploaded URL; audio
    /// and documents open nothing.
    static func attachmentPreview(for tile: AttachmentUploadTile,
                                  fileExists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) })
        -> ComposerAttachmentPreview? {
        switch tile.category {
        case "image":
            let model = tile.localUri.map { $0.hasPrefix("/") ? "file://\($0)" : $0 } ?? tile.attachment?.fileUrl
            guard let model else { return nil }
            return .imageViewer(MediaViewerRequest(url: model, fileName: tile.name, mimeType: tile.mimeType))
        case "video":
            let uploaded = tile.attachment.flatMap { URL(string: $0.fileUrl) }
            let url: URL?
            if let local = tile.localUri {
                if local.hasPrefix("/") {
                    url = fileExists(local) ? URL(fileURLWithPath: local) : uploaded
                } else {
                    url = URL(string: local)
                }
            } else {
                url = uploaded
            }
            guard let url else { return nil }
            return .systemVideoPlayer(url: url, mimeType: tile.mimeType.isEmpty ? "video/*" : tile.mimeType)
        default:
            return nil
        }
    }

    /// A rejected tile's reason: the SDK's message verbatim, else "Upload failed"
    /// (MC:1302-1308).
    static func rejectionMessage(for tile: AttachmentUploadTile) -> String {
        if let message = tile.error?.message, !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return message
        }
        return CometChatStrings.attachmentUploadFailed
    }

    /// Compose's `exception.message ?: cometchat_something_went_wrong` (MC:1450, 2058).
    static func failureText(_ error: CometChatError) -> String {
        error.message.isEmpty ? CometChatStrings.somethingWentWrong : error.message
    }

    // MARK: - Paste and drop (MC:758-816, 1104-1112)

    /// Whether any of these pasteboard or drag items is media the tray takes: an item with
    /// no text representation and a type whose MIME starts `image/`, `video/`, `audio/` or
    /// `application/` (android-bugs D-59).
    static func containsStageableMedia(_ itemTypes: [[String]]) -> Bool {
        itemTypes.contains { ComposerMediaFiles.stageableType(in: $0) != nil }
    }

    /// Compose's `hasClipboardMedia` — `false` with multiple attachments off (MC:788-801).
    func hasClipboardMedia() -> Bool {
        guard enableMultipleAttachments else { return false }
        return Self.containsStageableMedia(UIPasteboard.general.types(forItemSet: nil) ?? [])
    }

    /// Compose's `stageClipboardMedia` (MC:802-816): stages the clipboard's media instead of
    /// pasting; `false` lets the text paste through.
    func stageClipboardMedia() -> Bool {
        guard enableMultipleAttachments else { return false }
        let providers = UIPasteboard.general.itemProviders.filter {
            ComposerMediaFiles.stageableType(of: $0) != nil
        }
        guard !providers.isEmpty else { return false }
        stageProviders(providers)
        return true
    }

    /// Stages pasted or dropped items, their category from the MIME type (MC:774, 810).
    func stageProviders(_ providers: [NSItemProvider]) {
        Task { @MainActor in
            var results: [ComposerPickedFile] = []
            for provider in providers {
                guard let type = ComposerMediaFiles.stageableType(of: provider) else { continue }
                results.append(await ComposerMediaFiles.load(provider, typeIdentifier: type))
            }
            await stage(results, category: nil)
        }
    }

    // MARK: - Actions

    /// A row of the menu was chosen. The sheet closes first and the option runs once it is
    /// gone — v5's order, so a picker can present (android-bugs D-56).
    func attachmentMenuSelected(_ id: String) {
        pendingAttachmentOptionId = id
        showAttachmentPopup = false
    }

    /// The menu sheet is gone: run the option chosen in it, if any.
    func attachmentMenuDismissed() {
        guard let id = pendingAttachmentOptionId else { return }
        pendingAttachmentOptionId = nil
        guard let option = Self.menuOptions(attachmentOptions, visibility: visibility).first(where: { $0.id == id })
        else { return }
        perform(Self.attachmentOptionEffects(
            option, enableMultipleAttachments: enableMultipleAttachments,
            remaining: Self.remainingSlots(max: maxAttachmentCount, tiles: attachmentTiles.count),
            max: maxAttachmentCount,
            onCameraClick: onCameraClick, onImageClick: onImageClick, onVideoClick: onVideoClick,
            onAudioClick: onAudioClick, onDocumentClick: onDocumentClick, onPollClick: onPollClick,
            onCollaborativeDocumentClick: onCollaborativeDocumentClick,
            onCollaborativeWhiteboardClick: onCollaborativeWhiteboardClick))
    }

    func perform(_ effects: [AttachmentOptionEffect]) {
        for effect in effects {
            switch effect {
            case .toast(let text):
                attachmentToast = CometChatToastMessage(text)
            case .present(let sheet):
                attachmentSheet = sheet
            case .camera:
                openCamera()
            case .createCollaborativeDocument:
                onCreateCollaborativeDocument?({ error in extensionFailed(error) })
            case .createCollaborativeWhiteboard:
                onCreateCollaborativeWhiteboard?({ error in extensionFailed(error) })
            case .custom(let option):
                onAttachmentOptionClick?(option)
            }
        }
    }

    /// A document or whiteboard call came back: on failure a toast and `onError`
    /// (MC:1447-1454, 1465-1472).
    func extensionFailed(_ error: CometChatError?) {
        guard let error else { return }
        attachmentToast = CometChatToastMessage(Self.failureText(error))
        onError?(error)
    }

    /// Compose's `launchCamera` (MSU:557-579): a permission refusal is `MEDIA_SELECTION_ERROR`.
    func openCamera() {
        let available = UIImagePickerController.isSourceTypeAvailable(.camera)
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        if let reason = ComposerCameraPicker.unavailableReason(sourceAvailable: available, authorization: status) {
            onError?(CometChatError(code: Self.mediaSelectionErrorCode, message: reason))
            return
        }
        if status == .notDetermined {
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in
                    if granted { cameraShown = true }
                    else { onError?(CometChatError(code: Self.mediaSelectionErrorCode, message: "Camera permission denied")) }
                }
            }
            return
        }
        cameraShown = true
    }

    /// MC:853.
    static let mediaSelectionErrorCode = "MEDIA_SELECTION_ERROR"
    /// MC:737, 2947.
    static let fileErrorCode = "FILE_ERROR"

    /// A photo was taken (MSU:452-473): staged as an image with multiple attachments on,
    /// otherwise sent as one (MC:837-840).
    func cameraFinished(_ image: UIImage?) {
        cameraShown = false
        guard let image else { return }
        let capture = ComposerCameraPicker.captureFile(image)
        Task { @MainActor in await picked(.camera, [capture], multiple: enableMultipleAttachments) }
    }

    /// The photo library closed.
    func photosFinished(_ providers: [NSItemProvider], kind: ComposerPickerKind, multiple: Bool) {
        attachmentSheet = nil
        guard !providers.isEmpty else { return }
        Task { @MainActor in
            var results: [ComposerPickedFile] = []
            for provider in providers {
                // A pick that cannot be read is Compose's per-item failure (MSU:286-291).
                guard let type = ComposerPhotoPicker.typeIdentifier(for: provider, kind: kind) else {
                    mediaSelectionFailed(); continue
                }
                let result = await ComposerMediaFiles.load(provider, typeIdentifier: type)
                if result.file == nil { mediaSelectionFailed(); continue }
                results.append(result)
            }
            await picked(kind, results, multiple: multiple)
        }
    }

    /// The document picker closed; Android copies at most `cap` of a multiple pick.
    func documentsFinished(_ urls: [URL], kind: ComposerPickerKind, multiple: Bool, cap: Int?) {
        attachmentSheet = nil
        guard !urls.isEmpty else { return }
        let kept = cap.map { Array(urls.prefix($0)) } ?? urls
        let results = kept.map { url in
            ComposerMediaFiles.picked(ComposerMediaFiles.copyOut(url) ?? url, name: url.lastPathComponent)
        }
        Task { @MainActor in await picked(kind, results, multiple: multiple) }
    }

    func mediaSelectionFailed() {
        onError?(CometChatError(code: Self.mediaSelectionErrorCode, message: "Media selection failed"))
    }

    /// Where a pick goes: staged with multiple attachments on, else sent at once with the
    /// picker's type (MC:823-851).
    func picked(_ kind: ComposerPickerKind, _ results: [ComposerPickedFile], multiple: Bool) async {
        if multiple {
            await stage(results, category: kind.stageCategory)
        } else {
            for result in results { sendSingle(result, type: kind.sendType) }
        }
    }

    /// `stageResultsAs` (MC:733-756).
    func stage(_ results: [ComposerPickedFile], category: String?) async {
        let inputs = await ComposerMediaFiles.stagingInputs(results, category: category) { _ in
            onError?(CometChatError(code: Self.fileErrorCode, message: "Selected file does not exist"))
        }
        if !inputs.isEmpty { onStageAttachments?(inputs) }
    }

    /// `handleMediaSelectionWithType` (MC:2939-2953).
    func sendSingle(_ result: ComposerPickedFile, type: String) {
        guard let file = result.file, FileManager.default.fileExists(atPath: file.path) else {
            onError?(CometChatError(code: Self.fileErrorCode, message: "Selected file does not exist"))
            return
        }
        onSendMedia?(file, type)
    }

    // MARK: Poll (MC:2023-2070)

    /// Send in the form: submitting until the call answers; success closes the sheet, a
    /// failure shows its message in the form — and does not reach `onError`
    /// (android-bugs #13).
    func submitPoll(question: String, options: [String?]) {
        guard let onCreatePoll else { return }
        pollSubmitting = true
        pollErrorMessage = nil
        onCreatePoll(question, options) { error in
            pollSubmitting = false
            if let error {
                pollErrorMessage = Self.failureText(error)
            } else {
                attachmentSheet = nil
                pollErrorMessage = nil
            }
        }
    }

    /// Cancel, or a swipe down — ignored while submitting (MC:2031-2036, 2062-2067).
    func closePoll() {
        guard !pollSubmitting else { return }
        attachmentSheet = nil
        pollErrorMessage = nil
    }

    // MARK: - Regions

    /// States 12–14, 36 — the tray, with multiple attachments on (MC:1289-1311).
    @ViewBuilder
    func attachmentTray(_ s: ResolvedComposerStyle) -> some View {
        if enableMultipleAttachments {
            CometChatAttachmentTray(
                tiles: attachmentTiles, style: attachmentTrayStyle, tileStyle: attachmentTileStyle,
                onCancelTile: { onRemoveAttachment?($0) },
                onRemoveTile: { onRemoveAttachment?($0) },
                onRetryTile: { onRetryAttachment?($0) },
                onTileClick: { tile in
                    if let preview = Self.attachmentPreview(for: tile) { onAttachmentPreview?(preview) }
                },
                onRejectedTile: { tile in
                    withAnimation(.easeInOut(duration: 0.25)) { attachmentErrorMessage = Self.rejectionMessage(for: tile) }
                })
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// State 36's reason — `CometChatErrorAlert` with its bottom 8 pt above the composer, 8 pt
    /// in from each side (MC:1940-1968).
    @ViewBuilder
    func attachmentErrorAlert() -> some View {
        if let message = attachmentErrorMessage {
            CometChatErrorAlert(message: message, style: attachmentErrorAlertStyle,
                                displayDuration: attachmentErrorDisplayDuration) {
                withAnimation(.easeInOut(duration: 0.2)) { attachmentErrorMessage = nil }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 8)
            .transition(.opacity.combined(with: .move(edge: .bottom)))
        }
    }

    /// Whether the menu sheet shows: only for the default attachment button — a custom
    /// `secondaryButtonView` replaces the menu as well (MC:1354-1358, 1404; android-bugs
    /// #11) — or the multi-line row's button (E1), which ignores that slot (D-40).
    var attachmentMenuShown: Binding<Bool> {
        Binding(
            get: {
                presentsAttachmentSheets && Self.menuPresents(expanded: showAttachmentPopup, layoutMode: layoutMode,
                                                              hasSecondarySlot: resolvedSecondaryButtonView != nil)
            },
            set: { if !$0 { showAttachmentPopup = false } })
    }

    static func menuPresents(expanded: Bool, layoutMode: ComposerLayoutMode, hasSecondarySlot: Bool) -> Bool {
        expanded && (layoutMode == .multiLine || !hasSecondarySlot)
    }

    /// Everything the attachment region presents, around the composer.
    @ViewBuilder
    func attachmentPresentations<Content: View>(_ content: Content) -> some View {
        let rows = Self.menuOptions(attachmentOptions, visibility: visibility).count
        let popup = ResolvedAttachmentPopupStyle(attachmentPopupStyle, theme: theme, colorScheme: colorScheme,
                                                 renderPath: renderPath, reduceTransparency: reduceTransparency)
        content
            // A zero-height anchor on the composer's top edge; the alert hangs above it.
            .overlay(alignment: .top) {
                Color.clear.frame(height: 0)
                    .overlay(alignment: .bottom) { attachmentErrorAlert() }
            }
            .cometChatToast(attachmentToastBinding)
            .onDrop(of: [.item], delegate: ComposerMediaDropDelegate(
                enabled: enableMultipleAttachments, onDrop: { stageProviders($0) }))
            .sheet(isPresented: attachmentMenuShown, onDismiss: attachmentMenuDismissed) {
                attachmentMenuContent(inSheet: true)
                    .composerAttachmentMenuPresentation(rows: rows, style: popup,
                                                        rowHeight: ComposerAttachmentMenu.rowHeight)
                    .environment(\.cometChatTheme, theme)
                    .environment(\.cometChatHiddenMessageComposerElements, hiddenElements)
            }
            .background {
                Color.clear
                    .sheet(item: attachmentSheetBinding, onDismiss: { pollErrorMessage = nil }) { sheet in
                        attachmentSheetContent(sheet)
                            .environment(\.cometChatTheme, theme)
                    }
                    .fullScreenCover(isPresented: cameraShownBinding) {
                        ComposerCameraPicker { cameraFinished($0) }.ignoresSafeArea()
                    }
                    .accessibilityHidden(true)
            }
    }

    @ViewBuilder
    func attachmentSheetContent(_ sheet: ComposerAttachmentSheet) -> some View {
        switch sheet {
        case .photos(let kind, let limit, let multiple):
            ComposerPhotoPicker(kind: kind, selectionLimit: limit) {
                photosFinished($0, kind: kind, multiple: multiple)
            }
            .ignoresSafeArea()
        case .documents(let kind, let multiple, let cap):
            ComposerDocumentPicker(kind: kind, allowsMultipleSelection: multiple) {
                documentsFinished($0, kind: kind, multiple: multiple, cap: cap)
            }
            .ignoresSafeArea()
        case .createPoll:
            createPollSheetContent()
        }
    }

    /// State 38 — the create-poll form as the sheet shows it (MC:2041-2068).
    func createPollSheetContent() -> some View {
        Self.createPollSheet(isSubmitting: pollSubmitting, errorMessage: pollErrorMessage,
                             onSubmit: { submitPoll(question: $0, options: $1) },
                             onBack: { closePoll() })
    }

    /// The form the poll option opens: Compose's host passes its submitting flag and error,
    /// and nothing else (MC:2041-2068). Package so the storybook can draw it in place.
    package static func createPollSheet(isSubmitting: Bool = false, errorMessage: String? = nil,
                                        onSubmit: @escaping (String, [String?]) -> Void = { _, _ in },
                                        onBack: @escaping () -> Void = {}) -> some View {
        CometChatCreatePoll(isSubmitting: isSubmitting, errorMessage: errorMessage,
                            onSubmitClick: onSubmit, onBackPress: onBack)
    }

    /// States 15, 16 — the menu's rows as the sheet shows them. Package so the storybook can
    /// draw them in place: a presented sheet is not part of a snapshot. Reads the theme and
    /// the hidden elements from where it is drawn.
    package func attachmentMenuContent(inSheet: Bool = false) -> some View {
        ComposerAttachmentMenuContent(options: attachmentOptions, flags: hideFlags, isAgentChat: isAgentChat,
                                      popupStyle: attachmentPopupStyle, inSheet: inSheet,
                                      onSelect: attachmentMenuSelected)
    }

    // MARK: Bindings over the seedable state

    var attachmentSheetBinding: Binding<ComposerAttachmentSheet?> {
        Binding(get: { attachmentSheet }, set: { attachmentSheet = $0 })
    }

    var cameraShownBinding: Binding<Bool> {
        Binding(get: { cameraShown }, set: { cameraShown = $0 })
    }

    var attachmentToastBinding: Binding<CometChatToastMessage?> {
        Binding(get: { attachmentToast }, set: { attachmentToast = $0 })
    }

    // MARK: - Storybook

    /// The composer showing a rejected tile's reason (state 36) — Compose keeps it in local
    /// state (MC:1079). Package-only: an integrator gets it by tapping the tile.
    ///
    /// - Parameter displayDuration: How long the reason stays up. A story that is audited
    ///   holds it past the audit, which outlasts Compose's 4 s on a slow runner.
    package func showingAttachmentError(_ message: String,
                                        displayDuration: TimeInterval = CometChatErrorAlert.defaultDisplayDuration) -> Self {
        var copy = self
        copy.attachmentErrorState = State(initialValue: message)
        copy.attachmentErrorDisplayDuration = displayDuration
        return copy
    }

    /// The composer with its attachment button turned to × as while the menu is open —
    /// the storybook draws the menu itself (``attachmentMenuContent()``), since a presented
    /// sheet is not part of a snapshot.
    package func showingAttachmentMenuButton() -> Self {
        var copy = self
        copy.attachmentPopupState = State(initialValue: true)
        copy.presentsAttachmentSheets = false
        return copy
    }

}

/// Everything the attachment region presents, as a modifier of its own (ENG-57715) — see
/// `ComposerBox.swift` (``CometChatMessageComposer/attachmentPresentations(_:)``).
struct ComposerAttachmentPresentations: ViewModifier {
    let reference: ComposerReference

    func body(content: Content) -> some View {
        reference.composer.attachmentPresentations(content)
    }
}

/// The menu's rows, resolved where they are drawn.
struct ComposerAttachmentMenuContent: View {
    let options: [ComposerAttachmentOption]
    let flags: ComposerElement
    let isAgentChat: Bool
    let popupStyle: PopupMenuStyle
    let inSheet: Bool
    let onSelect: (String) -> Void

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.cometChatHiddenMessageComposerElements) private var hiddenElements

    var body: some View {
        let visibility = ComposerVisibility(flags: flags, environment: hiddenElements, isAgentChat: isAgentChat)
        let shown = CometChatMessageComposer.menuOptions(options, visibility: visibility)
        let popup = ResolvedAttachmentPopupStyle(popupStyle, theme: theme, colorScheme: colorScheme,
                                                 renderPath: renderPath, reduceTransparency: reduceTransparency)
        let menu = ComposerAttachmentMenu(items: CometChatMessageComposer.menuItems(shown), style: popup,
                                          onSelect: onSelect)
        if inSheet {
            menu
        } else {
            // Drawn in place rather than presented — the storybook, which cannot snapshot a
            // sheet. The surface is the sheet's, so the two paths look the same here as there.
            menu
                .frame(height: ComposerAttachmentMenu.detentHeight(rows: shown.count))
                .background { ComposerAttachmentMenuSurface(style: popup) }
        }
    }
}

// MARK: - Drop (MC:763-781, 1104-1112)

/// Media dragged onto the composer is staged like a pick, its category from the MIME type.
/// Only with multiple attachments on, and only when an item is media.
struct ComposerMediaDropDelegate: DropDelegate {
    let enabled: Bool
    let onDrop: ([NSItemProvider]) -> Void

    func validateDrop(info: DropInfo) -> Bool {
        enabled && info.itemProviders(for: [.item]).contains { ComposerMediaFiles.stageableType(of: $0) != nil }
    }

    func performDrop(info: DropInfo) -> Bool {
        guard enabled else { return false }
        let providers = info.itemProviders(for: [.item]).filter { ComposerMediaFiles.stageableType(of: $0) != nil }
        guard !providers.isEmpty else { return false }
        onDrop(providers)
        return true
    }
}
