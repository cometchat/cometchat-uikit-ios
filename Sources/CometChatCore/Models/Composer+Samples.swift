import Foundation
import CometChatSDK

// Sample VALUES for the composer — same reasoning as Conversation+Samples: they live below
// the pure layer so a CometChatUI file can use them in `#Preview`.
//
// Semantic values only: no pre-formatted strings, no colours. Every fixture is built with
// the functions the store and the toolkits use — tiles with the tile's own initialiser and
// `copy`, the formatted draft by driving a real `SegmentComposerController`, the edit and
// reply previews by running SDK message values through `ComposerMapper` — so a fixture
// cannot hold a state the kit would not produce. Nothing here touches a session.

extension AttachmentUploadTile {

    /// One tile per status the tray renders: uploading, done, failed, rejected — an image,
    /// a video, a document and an audio file.
    public static let samples: [AttachmentUploadTile] = [
        sampleUploading,
        sampleDone,
        sampleFailed,
        sampleRejected,
    ]

    /// An image 40% uploaded.
    public static let sampleUploading = AttachmentUploadTile(
        fileId: "batch-1_0", name: "beach.jpg", size: 2_400_000, mimeType: "image/jpeg",
        localUri: "poc://files/beach.jpg")
        .copy(percent: 40, loaded: 960_000)

    /// A video whose upload finished.
    public static let sampleDone = AttachmentUploadTile(
        fileId: "batch-1_1", name: "clip.mp4", size: 8_000_000, mimeType: "video/mp4",
        localUri: "poc://files/clip.mp4", durationMillis: 12_000)
        .copy(percent: 100, loaded: 8_000_000, status: .done,
              attachment: .some(UploadedAttachment(fileName: "clip.mp4", fileExtension: "mp4", fileSize: 8_000_000,
                                                   fileMimeType: "video/mp4", fileUrl: "poc://uploads/clip.mp4")))

    /// A document picked as a file, whose transfer failed — retryable.
    public static let sampleFailed = AttachmentUploadTile(
        fileId: "batch-1_2", name: "Quarterly report.pdf", size: 640_000, mimeType: "application/pdf",
        category: "file", localUri: "poc://files/report.pdf")
        .copy(status: .failed, error: .some(CometChatError(code: "ERR_UPLOAD_FAILED", message: "The upload failed.")))

    /// An audio file the SDK refused — not retryable.
    public static let sampleRejected = AttachmentUploadTile(
        fileId: "batch-1_3", name: "interview.wav", size: 900_000_000, mimeType: "audio/wav",
        localUri: "poc://files/interview.wav", durationMillis: 3_600_000)
        .copy(status: .rejected, error: .some(CometChatError(code: "ERR_FILE_TOO_LARGE", message: "The file is too large.")))
}

extension ComposerAttachmentOption {

    /// A custom option, as an integrator appends one after the built-ins.
    public static let sampleCustom = ComposerAttachmentOption(id: "location", title: "Location")

    /// A custom option with an icon — an SF Symbol name, as the toolkits resolve it.
    public static let sampleCustomWithIcon = ComposerAttachmentOption(id: "location", title: "Location",
                                                                      icon: "mappin.and.ellipse")
}

extension AttachmentUploadTile {

    /// An image whose upload finished.
    public static let sampleImageDone = AttachmentUploadTile(
        fileId: "batch-2_0", name: "sunset.jpg", size: 1_800_000, mimeType: "image/jpeg",
        localUri: "poc://files/sunset.jpg")
        .copy(percent: 100, loaded: 1_800_000, status: .done,
              attachment: .some(UploadedAttachment(fileName: "sunset.jpg", fileExtension: "jpg", fileSize: 1_800_000,
                                                   fileMimeType: "image/jpeg", fileUrl: "poc://uploads/sunset.jpg")))

    /// An audio file from the audio picker, uploaded — an audio card.
    public static let sampleAudioDone = AttachmentUploadTile(
        fileId: "batch-2_1", name: "voice memo.m4a", size: 520_000, mimeType: "audio/mp4",
        category: "audio", localUri: "poc://files/memo.m4a", durationMillis: 32_000)
        .copy(percent: 100, loaded: 520_000, status: .done,
              attachment: .some(UploadedAttachment(fileName: "voice memo.m4a", fileExtension: "m4a", fileSize: 520_000,
                                                   fileMimeType: "audio/mp4", fileUrl: "poc://uploads/memo.m4a")))

    /// A document from the document picker, uploaded — a document card.
    public static let sampleFileDone = AttachmentUploadTile(
        fileId: "batch-2_2", name: "Itinerary.pdf", size: 2_516_582, mimeType: "application/pdf",
        category: "file", localUri: "poc://files/itinerary.pdf")
        .copy(percent: 100, loaded: 2_516_582, status: .done,
              attachment: .some(UploadedAttachment(fileName: "Itinerary.pdf", fileExtension: "pdf", fileSize: 2_516_582,
                                                   fileMimeType: "application/pdf", fileUrl: "poc://uploads/itinerary.pdf")))

    /// A video 70% uploaded.
    public static let sampleVideoUploading = AttachmentUploadTile(
        fileId: "batch-2_3", name: "surf.mov", size: 12_000_000, mimeType: "video/quicktime",
        localUri: "poc://files/surf.mov", durationMillis: 48_000)
        .copy(percent: 70, loaded: 8_400_000)

    /// A document 25% uploaded.
    public static let sampleFileUploading = AttachmentUploadTile(
        fileId: "batch-2_4", name: "Contract draft.docx", size: 380_000,
        mimeType: "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        category: "file", localUri: "poc://files/contract.docx")
        .copy(percent: 25, loaded: 95_000)

    /// An image whose transfer failed — retryable.
    public static let sampleImageFailed = AttachmentUploadTile(
        fileId: "batch-2_5", name: "receipt.png", size: 740_000, mimeType: "image/png",
        localUri: "poc://files/receipt.png")
        .copy(status: .failed, error: .some(CometChatError(code: "ERR_UPLOAD_FAILED", message: "The upload failed.")))

    /// A document the SDK refused, with its reason.
    public static let sampleFileRejected = AttachmentUploadTile(
        fileId: "batch-2_6", name: "Archive.zip", size: 140_000_000, mimeType: "application/zip",
        category: "file", localUri: "poc://files/archive.zip")
        .copy(status: .rejected,
              error: .some(CometChatError(code: "ERR_FILE_TOO_LARGE", message: "The file exceeds the 100 MB limit.")))

    /// Every tile uploaded, one of each shape — sendable.
    public static let sampleAllDone: [AttachmentUploadTile] = [sampleImageDone, sampleDone, sampleAudioDone, sampleFileDone]

    /// More tiles than fit — the tray scrolls.
    public static let sampleMany: [AttachmentUploadTile] = [
        sampleImageDone, sampleDone, sampleAudioDone, sampleFileDone, sampleVideoUploading, sampleFileUploading,
    ]
}

extension ComposerMessagePreview {

    /// A reply preview of someone's text message, with a bold run.
    public static let sampleReply: ComposerMessagePreview = {
        var text = AttributedString("Shipped the ")
        var bold = AttributedString("new header")
        bold[RichTextFormatsAttribute.self] = [.bold]
        text.append(bold)
        return ComposerMessagePreview(title: "Priya", text: text)
    }()

    /// A reply preview of an image message.
    public static let sampleMediaReply = ComposerMessagePreview(
        title: "Alice Nguyen", text: AttributedString("beach.jpg"), mediaKind: .image)

    /// An edit preview of the user's own text message. The title is the mapper's
    /// (`cometchat_edit`, `DefaultEditPreview.kt:127`).
    public static let sampleEdit = ComposerMessagePreview(
        title: "Edit", text: AttributedString("See you at 10 then"))
}

extension SegmentComposerController {

    /// A controller holding `Hello **world**`, typed and formatted through the controller
    /// itself: "Hello " typed, Bold toggled on, "world" typed.
    public static func sampleFormatted() -> SegmentComposerController {
        let controller = SegmentComposerController()
        guard let normal = controller.segments.first as? ComposerSegment.Normal else { return controller }
        controller.setFocusedSegment(normal.id)
        let editor = normal.controller
        editor.onTextChanged("Hello ", 6, 6)
        editor.toggleFormat(.bold)
        editor.onTextChanged("Hello world", 11, 11)
        return controller
    }
}

extension ComposerDraft {

    // Computed, not stored: a draft can hold an SDK message, so it is not `Sendable`.

    /// A text draft, as the input serialises it.
    public static var sampleText: ComposerDraft { ComposerDraft(content: .text("See you at **10** then")) }

    /// An uploaded tile with a caption.
    public static var sampleAttachments: ComposerDraft {
        ComposerDraft(content: .attachments([AttachmentUploadTile.sampleDone], caption: "From the trip"))
    }
}

// MARK: - Edit and reply previews, built by the mapper (states 6, 7, 8)

/// Every preview the composer's story renders, each an SDK message value run through
/// `ComposerMapper` exactly as the connected layer runs the store's `editMessage` /
/// `replyMessage` — so the text, the formats and the media kind are the mapper's, never
/// typed in by hand. Computed: the SDK's messages are not `Sendable`. The logged-in user
/// is `"me"`.
@MainActor
extension ComposerMessagePreview {

    // MARK: State 6 — editing

    /// Editing your own text message, with a bold run.
    public static var sampleEditText: ComposerMessagePreview {
        ComposerMapper.editPreview(for: SampleMessages.text("See you at **10** then", from: "me"), formatters: [])
    }

    /// Editing a long text message — the text runs past the preview's width.
    public static var sampleEditLongText: ComposerMessagePreview {
        ComposerMapper.editPreview(for: SampleMessages.text(
            "Here is the plan for tomorrow: meet at the station at nine, take the ~~early~~ ten o'clock "
            + "train, and walk to the venue together so nobody gets lost on the way.", from: "me"),
            formatters: [])
    }

    /// Editing an image's caption — the mapper's attachment summary, the caption.
    public static var sampleEditMedia: ComposerMessagePreview {
        ComposerMapper.editPreview(for: SampleMessages.media(.image, caption: "Sunset from the _pier_",
                                                             fileNames: ["sunset.jpg"], from: "me"),
                                   formatters: [])
    }

    // MARK: State 7 — replying

    /// Replying to someone's text message with bold and italic runs.
    public static var sampleReplyText: ComposerMessagePreview {
        reply(SampleMessages.text("Shipped the **new header** — _finally_", from: "priya", name: "Priya Sharma"))
    }

    /// Replying to your own message — the title is "You".
    public static var sampleReplyOwn: ComposerMessagePreview {
        reply(SampleMessages.text("I'll bring the slides", from: "me"))
    }

    /// Replying to a deleted text message.
    public static var sampleReplyDeleted: ComposerMessagePreview {
        let message = SampleMessages.text("Something I regret", from: "priya", name: "Priya Sharma")
        message.deletedAt = 1_727_000_000
        return reply(message)
    }

    /// Replying to a markdown list and a code block, reduced to one line.
    public static var sampleReplyMarkdown: ComposerMessagePreview {
        reply(SampleMessages.text("- first item\n- second item\n```\nlet x = 1\n```", from: "priya",
                                  name: "Priya Sharma"))
    }

    /// Replying to a poll — the custom type's label.
    public static var sampleReplyPoll: ComposerMessagePreview {
        reply(SampleMessages.custom("extension_poll"))
    }

    /// Replying to a sticker — the custom type's label.
    public static var sampleReplySticker: ComposerMessagePreview {
        reply(SampleMessages.custom("extension_sticker"))
    }

    /// Replying to a location — the custom type's label.
    public static var sampleReplyLocation: ComposerMessagePreview {
        reply(SampleMessages.custom("location"))
    }

    /// Replying to a custom type the Kit does not know — its conversation text.
    public static var sampleReplyCustom: ComposerMessagePreview {
        reply(SampleMessages.custom("order", conversationText: "Order #1042 confirmed"))
    }

    // MARK: State 8 — replying to media

    /// Replying to a captioned image.
    public static var sampleReplyImage: ComposerMessagePreview {
        reply(SampleMessages.media(.image, caption: "Beach day 🌊", fileNames: ["beach.jpg"]))
    }

    /// Replying to three images with a caption — "3 Photos · caption".
    public static var sampleReplyImages: ComposerMessagePreview {
        reply(SampleMessages.media(.image, caption: "From the trip",
                                   fileNames: ["one.jpg", "two.jpg", "three.jpg"]))
    }

    /// Replying to an uncaptioned video — its file name.
    public static var sampleReplyVideo: ComposerMessagePreview {
        reply(SampleMessages.media(.video, fileNames: ["clip.mp4"]))
    }

    /// Replying to an uncaptioned audio file.
    public static var sampleReplyAudio: ComposerMessagePreview {
        reply(SampleMessages.media(.audio, fileNames: ["voice-note.m4a"]))
    }

    /// Replying to a document.
    public static var sampleReplyFile: ComposerMessagePreview {
        reply(SampleMessages.media(.file, fileNames: ["Quarterly report.pdf"]))
    }

    /// Replying to an image whose attachment has no name and no caption — the type label.
    public static var sampleReplyImageUnnamed: ComposerMessagePreview {
        reply(SampleMessages.media(.image, fileNames: [""]))
    }

    private static func reply(_ message: BaseMessage) -> ComposerMessagePreview {
        ComposerMapper.replyPreview(for: message, formatters: [], loggedInUID: SampleMessages.me)
    }
}

/// Fully formed SDK message values for the preview fixtures (traps.md: a bare SDK object
/// can trap). No session is involved.
@MainActor
enum SampleMessages {
    static let me = "me"

    static func text(_ text: String, from uid: String, name: String? = nil) -> TextMessage {
        let message = TextMessage(receiverUid: uid == me ? "priya" : me, text: text, receiverType: .user)
        stamp(message, from: uid, name: name)
        return message
    }

    static func media(_ type: CometChat.MessageType, caption: String? = nil, fileNames: [String],
                      from uid: String = "priya", name: String? = "Priya Sharma") -> MediaMessage {
        let message = MediaMessage(receiverUid: uid == me ? "priya" : me, fileurl: nil, messageType: type,
                                   receiverType: .user)
        stamp(message, from: uid, name: name)
        message.caption = caption
        let attachments = fileNames.map { fileName in
            let ext = (fileName as NSString).pathExtension
            return Attachment(fileName: fileName, fileExtension: ext, fileMimeType: mime(type, ext),
                              fileUrl: fileName.isEmpty ? "" : "https://example.com/\(fileName)")
        }
        if attachments.count == 1 { message.attachment = attachments[0] } else { message.attachments = attachments }
        return message
    }

    static func custom(_ type: String, conversationText: String? = nil) -> CustomMessage {
        let message = CustomMessage(receiverUid: me, receiverType: .user, customData: [:], type: type)
        stamp(message, from: "priya", name: "Priya Sharma")
        message.conversationText = conversationText
        return message
    }

    private static func stamp(_ message: BaseMessage, from uid: String, name: String?) {
        message.id = 42
        message.sender = User(uid: uid, name: name ?? uid.capitalized)
        message.conversationId = "me_user_priya"
    }

    private static func mime(_ type: CometChat.MessageType, _ ext: String) -> String {
        switch type {
        case .image: "image/\(ext.isEmpty ? "jpeg" : ext)"
        case .video: "video/mp4"
        case .audio: "audio/mp4"
        default: "application/pdf"
        }
    }
}

// MARK: - Rich-text drafts (composer/formatting, states 10, 11, 39)

extension SegmentComposerController {

    /// Types `chunk` at the end of `editor`, as a keyboard would, caret after it.
    private static func type(_ chunk: String, into editor: RichTextEditorController) {
        let text = editor.state.text + chunk
        let end = text.utf16.count
        editor.onTextChanged(text, end, end)
    }

    /// Types `chunk` with `format` on, then turns it off at the caret — the toolbar's
    /// at-caret toggle, as a user would use it.
    private static func type(_ chunk: String, _ format: RichTextFormat, into editor: RichTextEditorController) {
        editor.toggleFormat(format)
        type(chunk, into: editor)
        editor.toggleFormat(format)
    }

    /// A draft in every format the input draws, typed and toggled through the editor
    /// itself, caret inside the bold word: an inline line — bold, italic, underline,
    /// strikethrough, inline code and a link — then a bullet list, an ordered list and
    /// a quote. Line formats are typed as their prefixes, each on its own line, as the
    /// editor keeps them (android-bugs #49 is why they are not toggled onto spans).
    public static func sampleRichText(caret: Int = 2) -> SegmentComposerController {
        let controller = SegmentComposerController()
        guard let normal = controller.segments.first as? ComposerSegment.Normal else { return controller }
        controller.setFocusedSegment(normal.id)
        let editor = normal.controller
        type("Bold", .bold, into: editor)
        type(" ", into: editor)
        type("italic", .italic, into: editor)
        type(" ", into: editor)
        type("under", .underline, into: editor)
        type(" ", into: editor)
        type("struck", .strikethrough, into: editor)
        type(" ", into: editor)
        type("code", .inlineCode, into: editor)
        type(" ", into: editor)
        editor.applyLink("docs", "https://www.cometchat.com/docs")
        type("\n- Milk", into: editor)
        type("\n- Eggs", into: editor)
        type("\n1. First", into: editor)
        type("\n2. Second", into: editor)
        type("\n> Quoted", into: editor)
        editor.onTextChanged(editor.state.text, caret, caret)
        return controller
    }

    /// The caret offset of `line` (0-based) plus `column` in ``sampleRichText(caret:)``.
    public static func sampleRichTextOffset(line: Int, column: Int) -> Int {
        let lines = sampleRichText().segments.compactMap { ($0 as? ComposerSegment.Normal)?.controller.state.text }
            .first?.components(separatedBy: "\n") ?? []
        return lines.prefix(line).reduce(0) { $0 + $1.utf16.count + 1 } + column
    }

    /// `Read the docs today`, with `docs` linked to `url` and the caret just after the
    /// link — where a tap lands to open the link popup (state 39).
    public static func sampleLinked(url: String = "https://www.cometchat.com/docs") -> SegmentComposerController {
        let controller = SegmentComposerController()
        guard let normal = controller.segments.first as? ComposerSegment.Normal else { return controller }
        controller.setFocusedSegment(normal.id)
        let editor = normal.controller
        type("Read the docs today", into: editor)
        editor.onTextChanged(editor.state.text, 9, 13)             // select "docs"
        editor.applyLink("docs", url)
        editor.onTextChanged(editor.state.text, 11, 11)            // caret inside the link
        return controller
    }

    /// `Run this:`, then a code block the ```` ``` ```` shortcut made, then more text —
    /// the fence typed and converted as the composer converts it (MC:2500-2504).
    public static func sampleCodeBlock() -> SegmentComposerController {
        let controller = SegmentComposerController()
        guard let normal = controller.segments.first as? ComposerSegment.Normal else { return controller }
        controller.setFocusedSegment(normal.id)
        type("Run this:\n```", into: normal.controller)
        _ = controller.detectAndInsertCodeBlockShortcut()
        if let code = controller.segments.compactMap({ $0 as? ComposerSegment.Code }).first {
            _ = controller.handleCodeTextChanged(code, "let greeting = \"Hi\"\nprint(greeting)")
        }
        if let after = controller.segments.last as? ComposerSegment.Normal {
            controller.setFocusedSegment(after.id)
            type("Then send it", into: after.controller)
        }
        _ = controller.consumePendingFocus()
        return controller
    }
}

extension InlineAudioRecorderState {
    /// A voice-like amplitude trace — the engine appends one every 100 ms while recording
    /// (`AVInlineAudioRecorder`), so `count` samples are `count / 10` seconds.
    public static func sampleAmplitudes(count: Int) -> [Float] {
        (0..<count).map { i in
            let x = Double(i)
            let level = 0.18 + 0.5 * abs(sin(x * 0.37)) * (0.55 + 0.45 * abs(cos(x * 0.11)))
            return Float(min(max(level, 0), 1))
        }
    }

    /// State 18 — recording, 12.4 s in.
    public static let sampleRecording = InlineAudioRecorderState(
        status: .recording, duration: 12_400, amplitudes: sampleAmplitudes(count: 124))

    /// State 31 — paused at 8.2 s.
    public static let samplePaused = InlineAudioRecorderState(
        status: .paused, duration: 8_200, amplitudes: sampleAmplitudes(count: 82))

    /// State 19 — stopped: 15 s on file, ready to delete, play or send.
    public static let sampleCompleted = InlineAudioRecorderState(
        status: .completed, duration: 15_000, filePath: "/tmp/inline_audio_sample.m4a",
        amplitudes: sampleAmplitudes(count: 150))

    /// State 34 — playing back, 6 s of 15.
    public static let samplePlaying = InlineAudioRecorderState(
        status: .playing, duration: 15_000, currentPosition: 6_000, filePath: "/tmp/inline_audio_sample.m4a",
        amplitudes: sampleAmplitudes(count: 150))
}

extension ChatUser {

    /// An AI agent, for agent chat (states 24, 30): an SDK user whose role is `@Agentic` —
    /// matched ignoring case, as Android's `AgentChatDetector` does (`AgentChatDetector.kt:25-28`) —
    /// run through `UserMapper`, as the connected layer maps the store's user.
    public static var sampleComposerAgent: ChatUser {
        let user = User(uid: "support-agent", name: "Support Agent")
        user.role = "@Agentic"
        return UserMapper.map(user)
    }
}
