import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif
import CometChatCore

/// **The connected Call Log details screen** — pushed from `CometChatCallLogs`' `onItemClick`.
/// Android's Kit has none (plan D11); the layout is v5's sample screen.
///
/// Owns a `CallLogDetailsStore` (the counterpart's lookup and the History tab's paging) and
/// renders the pure `CometChatUI.CometChatCallLogDetails`:
///
/// * **The header** is the connected `CometChatMessageHeader` for the log's user or group, with
///   its call buttons; `onVoiceCallClick` / `onVideoCallClick` go to them, as on the chat's
///   header. Until the lookup lands it is drawn from the log's own name and avatar.
/// * **Play** opens the recording in `AVPlayerViewController`, full screen.
/// * **Download** saves the recording to `Documents/`, then offers it in the share sheet.
///
/// `onPlayRecording` / `onDownloadRecording` replace those two when set. `onError` hears a
/// failed lookup and a failed History page.
///
/// ```swift
/// NavigationStack {
///     CometChatCallLogs(embedsNavigationStack: false, onItemClick: { opened = $0 })
///         .navigationDestination(isPresented: $showsDetails) {
///             if let opened { CometChatCallLogDetails(callLog: opened) }
///         }
/// }
/// ```
///
/// Shares its name with the pure component in `CometChatUI`; a file importing both qualifies.
public struct CometChatCallLogDetails: View {

    @State private var store: CallLogDetailsStore

    /// A seam for tests: called once `.task` has applied the view's parameters to the store, so a test
    /// awaits it instead of a clock. Internal, never part of the API.
    var onParametersApplied: (() -> Void)?
    func parametersApplied(_ perform: @escaping () -> Void) -> Self {
        var copy = self
        copy.onParametersApplied = perform
        return copy
    }
    /// Play and download — the recording's player and the share sheet.
    @State var recordings = CallRecordingActions()

    // Data
    private let callLog: ChatCallLog
    private let imageSource: any ImageSource
    // The pure surface
    private let style: CometChatCallLogDetailsStyle
    private let title: String?
    private let hideToolbar: Bool
    private let hideBackButton: Bool
    private let dateTimeFormatter: (any CometChatDateTimeFormatter)?
    private let headerView: ((ChatCallLog) -> AnyView)?
    // Callbacks
    private let onBack: (() -> Void)?
    private let onError: ((CometChatError) -> Void)?
    private let onVoiceCallClick: ((CometChatSDK.User?, CometChatSDK.Group?) -> Void)?
    private let onVideoCallClick: ((CometChatSDK.User?, CometChatSDK.Group?) -> Void)?
    private let onPlayRecording: ((ChatCallRecording) -> Void)?
    private let onDownloadRecording: ((ChatCallRecording) -> Void)?

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    /// - Parameters:
    ///   - store: inject one to seed state or share it.
    ///   - hideBackButton: shown by default — the screen is pushed (surface.md §5.1).
    ///   - headerView: replaces the connected message header.
    ///   - onBack: the back button; unset, the screen dismisses itself.
    ///   - onVoiceCallClick / onVideoCallClick: the header's call buttons, which start the call
    ///     themselves when these are unset. They speak the header's types.
    ///   - onPlayRecording / onDownloadRecording: replace the player and the save-and-share.
    ///   - imageSource: defaults to a shared cached loader.
    public init(
        callLog: ChatCallLog,
        store: CallLogDetailsStore? = nil,
        style: CometChatCallLogDetailsStyle = .init(),
        title: String? = nil,
        hideToolbar: Bool = false,
        hideBackButton: Bool = false,
        dateTimeFormatter: (any CometChatDateTimeFormatter)? = nil,
        imageSource: any ImageSource = CometChatSharedImageSource(),
        headerView: ((ChatCallLog) -> AnyView)? = nil,
        onBack: (() -> Void)? = nil,
        onError: ((CometChatError) -> Void)? = nil,
        onVoiceCallClick: ((CometChatSDK.User?, CometChatSDK.Group?) -> Void)? = nil,
        onVideoCallClick: ((CometChatSDK.User?, CometChatSDK.Group?) -> Void)? = nil,
        onPlayRecording: ((ChatCallRecording) -> Void)? = nil,
        onDownloadRecording: ((ChatCallRecording) -> Void)? = nil
    ) {
        // Callbacks reach the store in `.task`: `State(wrappedValue:)` keeps the FIRST store.
        _store = State(wrappedValue: store ?? CallLogDetailsStore(callLog: callLog))
        self.callLog = callLog; self.imageSource = imageSource
        self.style = style; self.title = title
        self.hideToolbar = hideToolbar; self.hideBackButton = hideBackButton
        self.dateTimeFormatter = dateTimeFormatter; self.headerView = headerView
        self.onBack = onBack; self.onError = onError
        self.onVoiceCallClick = onVoiceCallClick; self.onVideoCallClick = onVideoCallClick
        self.onPlayRecording = onPlayRecording; self.onDownloadRecording = onDownloadRecording
    }

    public var body: some View {
        let recordings = recordings
        pureDetails()
            .cometChatImageSource(imageSource)
            .cometChatSystemVideoPlayer(url: Binding(get: { recordings.playing }, set: { recordings.playing = $0 }))
            .cometChatShare(item: Binding(get: { recordings.shareItem }, set: { recordings.shareItem = $0 }),
                            source: \.source) { item in
                ShareSheet(items: [item.url])
            }
            .task {
                // Only what the view was given: an injected store keeps its own `onError`.
                if let onError {
                    store.onError = onError
                    store.history.onError = onError
                }
                store.start()
                onParametersApplied?()
            }
    }

    /// The pure screen over the store's values.
    func pureDetails() -> CometChatUI.CometChatCallLogDetails {
        let store = store, recordings = recordings
        let user = store.user, group = store.group
        let look = ResolvedCallLogDetailsStyle(style, theme: theme, colorScheme: colorScheme)
        var details = CometChatUI.CometChatCallLogDetails(
            callLog: store.callLog,
            history: store.history.state,
            style: style,
            title: title,
            hideToolbar: hideToolbar,
            hideBackButton: hideBackButton,
            dateTimeFormatter: dateTimeFormatter,
            headerView: headerView ?? { log in header(for: log, user: user, group: group, look: look) },
            onBack: onBack,
            onVoiceCallClick: nil,
            onVideoCallClick: nil,
            onPlayRecording: onPlayRecording ?? { recordings.play($0) },
            onDownloadRecording: onDownloadRecording ?? { recordings.download($0, marking: store) },
            onHistoryLoadMore: { Task { await store.history.fetchNext() } },
            onHistoryRetry: { store.history.retry() })
        details.downloadingRecordings = store.downloadingRecordings
        return details
    }

    /// The connected message header for the counterpart, with its call buttons and none of the
    /// chat's extras — v5's details row (`CallLogDetailsVC.swift`:27-91): the header's status line,
    /// a 60-pt avatar, the name in Heading4 medium and boxed call buttons, which a blocked user
    /// does not get (Android's details screen, `CallDetailsActivity.kt`:83-87). Until the lookup
    /// lands the header's subject is built from the log, which is all a call needs (a uid or a
    /// guid); it is rebuilt once the real one arrives.
    func header(for log: ChatCallLog, user: CometChatSDK.User?, group: CometChatSDK.Group?,
                look: ResolvedCallLogDetailsStyle) -> AnyView {
        let lookedUp = log.counterpart.isGroup ? group != nil : user != nil
        return AnyView(messageHeader(for: log, user: user, group: group, look: look).id(lookedUp))
    }

    func messageHeader(for log: ChatCallLog, user: CometChatSDK.User?, group: CometChatSDK.Group?,
                       look: ResolvedCallLogDetailsStyle) -> CometChatMessageHeader {
        let party = log.counterpart
        let hideCalls = Self.hidesCallButtons(for: user)
        // Until the lookup lands the subject is built from the log, which knows no member count or
        // presence: its subtitle would read "0 Member" or a stale status, so none is drawn. v5 and
        // Android look the subject up before opening the screen and never show one. The header is
        // rebuilt when the lookup lands (`header(for:…)`), which drops the empty slot.
        let placeholder = party.isGroup ? group == nil : user == nil
        let noSubtitle: MessageHeaderSlot? = placeholder ? { _, _ in AnyView(EmptyView()) } : nil
        var header = party.isGroup
            ? CometChatMessageHeader(group: group ?? Self.group(party), style: look.headerStyle,
                                     hideBackIcon: true, hideVideoCallButton: hideCalls,
                                     hideVoiceCallButton: hideCalls, subtitleView: noSubtitle, imageSource: imageSource,
                                     onError: onError,
                                     onVideoCallClick: onVideoCallClick, onVoiceCallClick: onVoiceCallClick)
            : CometChatMessageHeader(user: user ?? Self.user(party), style: look.headerStyle,
                                     hideBackIcon: true, hideVideoCallButton: hideCalls,
                                     hideVoiceCallButton: hideCalls, subtitleView: noSubtitle, imageSource: imageSource,
                                     onError: onError,
                                     onVideoCallClick: onVideoCallClick, onVoiceCallClick: onVoiceCallClick)
        header.callButtonsStyle = look.callButtonsStyle
        return header
    }

    /// Android's details screen drops both call buttons when either side has blocked the other
    /// (`CallDetailsActivity.kt`:83-87); v5 drops them when the user is blocked by me.
    static func hidesCallButtons(for user: CometChatSDK.User?) -> Bool {
        guard let user else { return false }
        return user.blockedByMe || user.hasBlockedMe
    }

    static func user(_ party: ChatCallParty) -> CometChatSDK.User {
        let user = CometChatSDK.User(uid: party.id, name: party.name)
        user.avatar = party.avatarURL?.absoluteString
        return user
    }

    static func group(_ party: ChatCallParty) -> CometChatSDK.Group {
        let group = CometChatSDK.Group(guid: party.id, name: party.name, groupType: .public, password: nil)
        group.icon = party.avatarURL?.absoluteString
        return group
    }
}

/// What the Recording tab's two buttons do by default.
@MainActor
@Observable
final class CallRecordingActions {
    /// The recording `AVPlayerViewController` is playing.
    var playing: URL?
    /// The saved recording the share sheet offers.
    var shareItem: SharedFile?

    @ObservationIgnored let downloader: MediaDownloader
    /// The last download in flight, so a test can wait for it.
    @ObservationIgnored private(set) var lastTask: Task<Void, Never>?

    init(downloader: MediaDownloader = MediaDownloader(behavior: .swiftUI)) {
        self.downloader = downloader
    }

    func play(_ recording: ChatCallRecording) {
        guard let url = recording.url else { return }
        playing = url
    }

    /// Saves to `Documents/` (a taken name gets a suffix), then the share sheet. Nothing when
    /// the download is refused or fails — the downloader logs it.
    /// `store`, when given, hears the download start and end — the spinner in the button's place.
    func download(_ recording: ChatCallRecording, marking store: CallLogDetailsStore? = nil) {
        guard let url = recording.url,
              let task = downloader.download(url: url.absoluteString, fileName: Self.fileName(for: recording))
        else { return }
        store?.recordingDownloadStarted(recording.id)
        lastTask = Task { [weak self] in
            let file = await task.value
            store?.recordingDownloadEnded(recording.id)
            guard let file else { return }
            self?.shareItem = SharedFile(url: file, source: CometChatShareSource.recording(recording.id))
        }
    }

    /// The URL's file name, else the recording's id.
    static func fileName(for recording: ChatCallRecording) -> String {
        let name = recording.url?.lastPathComponent ?? ""
        return name.isEmpty || name == "/" ? "\(recording.id).mp4" : name
    }
}
