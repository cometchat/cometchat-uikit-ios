import SwiftUI
import CometChatCore

// The inline audio recorder — Compose's `CometChatInlineAudioRecorder` and
// `CometChatInlineAudioWaveform` (`chatuikit-compose …/shared/inlineaudiorecorder/ui/`,
// ff3d94b42; "CIAR" and "CIAW" below), with v5's look (`Shared/Views/InlineVoiceRecorder/`,
// origin/master-v5).
//
// Compose's recorder takes the view model and drives the recording engine itself. The pure
// layer cannot hold either (plan §3, CometChatUI.md §3.1), so this one takes the STATE as a
// value — status, times, amplitudes, error — and reports what CIAR would do to the engine
// and the view model as `InlineAudioRecorderActions`, which the connected layer wires to
// Core's `InlineAudioRecorderStore` and its engine (D-32). Everything CIAR does in the VIEW
// stays here: which controls show, the time, the auto-start, the permission outcome, the
// send and delete sequences, the slide-out, and the error forwarding.
//
//   [delete] [record/play] [waveform ………] [time] [pause/mic] [send]        CIAR:393-557
//
// That row is one panel — the standalone recorder's, and the `.multiLine` composer's. The
// `.singleLine` composer lays the same controls out as three floating shapes of its own
// (ENG-57725), with no panel behind them:
//
//   [🗑] [ record/play  waveform ………  time  pause/mic ] [➤]
//
// Idle renders nothing — Compose's `AnimatedVisibility(status != IDLE)` (CIAR:333-343) —
// so while the microphone permission is asked the composer shows no row at all.

// MARK: - Actions

/// What the recorder asks of its engine and store — the calls Compose's
/// `CometChatInlineAudioRecorder` makes on `InlineAudioRecorderManager` and
/// `CometChatInlineAudioRecorderViewModel`. The connected layer builds this over Core's
/// `InlineAudioRecorderStore` and its `recorder`; every action is optional, so a story
/// passes none.
public struct InlineAudioRecorderActions {

    /// Connects the engine's reports to the store — duration, amplitude, status (except
    /// idle), the finished file, playback position and completion — and forwards the
    /// engine's errors: `store.handleError(message)`, then `onError(message)` (CIAR:150-196).
    /// Called once, when the recorder appears.
    public var bindEngine: (@MainActor (_ onError: @escaping @MainActor (String) -> Void) -> Void)?
    /// Asks for the microphone; `true` when granted, at once if it already is
    /// (CIAR:219-253). `nil` counts as granted.
    public var requestPermission: (@MainActor () async -> Bool)?
    /// Starts the engine and, if it started, the store (CIAR:245-248).
    public var startRecording: (@MainActor () -> Void)?
    /// Engine, then store (CIAR:510-513).
    public var pauseRecording: (@MainActor () -> Void)?
    /// Engine, then store (CIAR:514-517).
    public var resumeRecording: (@MainActor () -> Void)?
    /// Stops the engine and the store; the file once it has bytes, else `nil` (CIAR:433-434, 535).
    public var stopRecording: (@MainActor () async -> URL?)?
    /// The engine's recorded file (CIAR:537).
    public var recordedFile: (@MainActor () -> URL?)?
    /// Engine, then store (CIAR:436-441).
    public var startPlayback: (@MainActor () -> Void)?
    /// Engine, then store (CIAR:443-444).
    public var pausePlayback: (@MainActor () -> Void)?
    /// Engine, then store, in milliseconds (CIAR:477-481).
    public var seekTo: (@MainActor (Int64) -> Void)?
    /// Delete was tapped: the engine lets go of the microphone and deletes the file at once
    /// (CIAR:404-406).
    public var discardRecording: (@MainActor () -> Void)?
    /// The store's `deleteRecording`, once the slide-out ends (CIAR:411).
    public var deleteRecording: (@MainActor () -> Void)?
    /// The file is handed over, so releasing the engine will not delete it (CIAR:545-548).
    public var markAsSubmitted: (@MainActor () -> Void)?
    /// The error row's retry: the store's `recover`, then the engine's `deleteRecording`
    /// (CIAR:381-384).
    public var recover: (@MainActor () -> Void)?
    /// The recorder left the screen: release the engine and the store (CIAR:265-273).
    public var release: (@MainActor () -> Void)?

    /// Creates the actions; any left `nil` does nothing, and a `nil` `requestPermission`
    /// counts as granted.
    public init(
        bindEngine: (@MainActor (_ onError: @escaping @MainActor (String) -> Void) -> Void)? = nil,
        requestPermission: (@MainActor () async -> Bool)? = nil,
        startRecording: (@MainActor () -> Void)? = nil,
        pauseRecording: (@MainActor () -> Void)? = nil,
        resumeRecording: (@MainActor () -> Void)? = nil,
        stopRecording: (@MainActor () async -> URL?)? = nil,
        recordedFile: (@MainActor () -> URL?)? = nil,
        startPlayback: (@MainActor () -> Void)? = nil,
        pausePlayback: (@MainActor () -> Void)? = nil,
        seekTo: (@MainActor (Int64) -> Void)? = nil,
        discardRecording: (@MainActor () -> Void)? = nil,
        deleteRecording: (@MainActor () -> Void)? = nil,
        markAsSubmitted: (@MainActor () -> Void)? = nil,
        recover: (@MainActor () -> Void)? = nil,
        release: (@MainActor () -> Void)? = nil
    ) {
        self.bindEngine = bindEngine
        self.requestPermission = requestPermission
        self.startRecording = startRecording
        self.pauseRecording = pauseRecording
        self.resumeRecording = resumeRecording
        self.stopRecording = stopRecording
        self.recordedFile = recordedFile
        self.startPlayback = startPlayback
        self.pausePlayback = pausePlayback
        self.seekTo = seekTo
        self.discardRecording = discardRecording
        self.deleteRecording = deleteRecording
        self.markAsSubmitted = markAsSubmitted
        self.recover = recover
        self.release = release
    }
}

/// The waveform slot — Compose's `waveformView(amplitudes, progress, isRecording)`.
public typealias InlineAudioRecorderWaveformView = (_ amplitudes: [Float], _ progress: Float,
                                                    _ isRecording: Bool) -> AnyView
/// The controls slot — Compose's `controlsView(status)`; it replaces the whole row.
public typealias InlineAudioRecorderControlsView = (_ status: InlineAudioRecorderStatus) -> AnyView

// MARK: - What CIAR decides, as values

/// Which control sits in each of the row's two state-dependent slots (CIAR:609-807).
struct InlineAudioRecorderControls: Equatable {
    enum RecordPlay: Equatable { case pulsingIndicator, play, pausePlayback, placeholder }
    enum PauseMic: Equatable { case pauseRecording, resumeRecording, placeholder }

    let recordPlay: RecordPlay
    let pauseMic: PauseMic

    init(_ status: InlineAudioRecorderStatus) {
        switch status {
        case .recording: recordPlay = .pulsingIndicator
        case .paused, .completed: recordPlay = .play
        case .playing: recordPlay = .pausePlayback
        case .idle, .error: recordPlay = .placeholder
        }
        switch status {
        // `isPauseResumeSupported` is API 24+ on Android (CIAR:740); AVAudioRecorder always
        // can pause, so Android's disabled-mic fallback never applies. Unlike Android, the mic
        // also resumes after the recording is played back (ENG-57435), so it is enabled in
        // `completed` and `playing` too.
        case .recording: pauseMic = .pauseRecording
        case .paused, .completed, .playing: pauseMic = .resumeRecording
        case .idle, .error: pauseMic = .placeholder
        }
    }
}

enum InlineAudioRecorderText {
    /// The view model's `formatTime`: milliseconds as `MM:SS` (IARVM:381-386).
    static func formatTime(_ ms: Int64) -> String {
        let totalSeconds = ms / 1000
        return String(format: "%02lld:%02lld", totalSeconds / 60, totalSeconds % 60)
    }

    /// The position while playing, the duration otherwise (CIAR:283-286) — so after a seek
    /// in `.completed` the bars move and the time does not (android-bugs #74).
    static func displayTime(_ state: InlineAudioRecorderState) -> String {
        state.status == .playing ? formatTime(state.currentPosition) : formatTime(state.duration)
    }

    /// CIAR:276-280.
    static func progress(_ state: InlineAudioRecorderState) -> Float {
        state.duration > 0 ? min(max(Float(state.currentPosition) / Float(state.duration), 0), 1) : 0
    }

    /// The container's description (CIAR:344-351).
    static func accessibilityLabel(_ state: InlineAudioRecorderState) -> String {
        let time = displayTime(state)
        switch state.status {
        case .recording: return CometChatStrings.a11yRecordingInProgressElapsed(time)
        case .paused: return CometChatStrings.a11yRecordingPausedAt(time)
        case .completed: return CometChatStrings.a11yRecordingCompleteDuration(time)
        case .playing: return CometChatStrings.a11yPlayingRecordingTime(time)
        case .error: return CometChatStrings.a11yRecordingErrorMessage(state.errorMessage ?? "")
        case .idle: return CometChatStrings.a11yAudioRecorder
        }
    }
}

// MARK: - What CIAR does, as functions

/// CIAR's handlers, apart from the view so the order of every call is testable. `dismiss`
/// is the slide-out: the view animates, then runs the completion.
@MainActor
enum InlineAudioRecorderFlow {
    enum Direction: Equatable { case left, right }
    typealias Dismiss = @MainActor (_ direction: Direction, _ completion: @escaping @MainActor () -> Void) -> Void

    /// CIAR:237.
    static let permissionDeniedMessage = "RECORD_AUDIO permission denied"
    /// CIAR:541.
    static let saveFailedMessage = "Failed to save recording"

    /// The auto-start, on first show and after a recovery — both idle — never while
    /// dismissing (CIAR:255-261). A grant that arrives after the recorder moved on (the
    /// task was cancelled) starts nothing, as CIAR re-checks idle and not dismissing
    /// (CIAR:229); a denial reaches `onError` (CIAR:235-238).
    static func autoStart(status: InlineAudioRecorderStatus, isDismissing: Bool,
                          actions: InlineAudioRecorderActions, onError: ((String) -> Void)?) async {
        guard status == .idle, !isDismissing else { return }
        let granted = await actions.requestPermission?() ?? true
        if granted {
            if !Task.isCancelled { actions.startRecording?() }
        } else {
            onError?(permissionDeniedMessage)
        }
    }

    /// Delete: the engine lets go at once, the store after the slide left, then `onCancel`
    /// (CIAR:403-414).
    static func delete(actions: InlineAudioRecorderActions, dismiss: Dismiss, onCancel: (() -> Void)?) {
        actions.discardRecording?()
        dismiss(.left) {
            actions.deleteRecording?()
            onCancel?()
        }
    }

    /// The record/play button (CIAR:427-446): from paused, stop — which joins the parts
    /// recorded so far into one file — then play; from completed, play; while playing, pause.
    /// The recording stays resumable after any of these: the mic records a new part onto
    /// the end (ENG-57435).
    static func playTapped(status: InlineAudioRecorderStatus, actions: InlineAudioRecorderActions) async {
        switch status {
        case .paused:
            _ = await actions.stopRecording?()
            actions.startPlayback?()
        case .completed:
            actions.startPlayback?()
        case .playing:
            actions.pausePlayback?()
        default:
            break
        }
    }

    /// Send (CIAR:524-555): recording or paused stops first; otherwise the recorded file.
    /// No file, or an empty one, reaches `onError` and nothing slides. Otherwise the file is
    /// handed over, the row slides right, then `onSubmit`.
    static func send(status: InlineAudioRecorderStatus, actions: InlineAudioRecorderActions,
                     dismiss: Dismiss, onSubmit: ((URL) -> Void)?, onError: ((String) -> Void)?) async {
        let file: URL?
        if status == .recording || status == .paused {
            file = await actions.stopRecording?() ?? nil
        } else {
            file = actions.recordedFile?() ?? nil
        }
        guard let file, isUsable(file) else {
            onError?(saveFailedMessage)
            return
        }
        actions.markAsSubmitted?()
        dismiss(.right) { onSubmit?(file) }
    }

    /// `exists() && length() > 0` (CIAR:540).
    nonisolated static func isUsable(_ file: URL) -> Bool {
        return ((try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) > 0
    }

    /// `(seekProgress * duration).toLong()` (CIAR:478).
    nonisolated static func seekPosition(progress: Float, duration: Int64) -> Int64 {
        Int64(progress * Float(duration))
    }
}

/// What the delete and send buttons do, in both layouts: CIAR's two sequences bound to one
/// recorder's actions, callbacks and slide-out, for the status it was drawn in.
@MainActor
struct InlineAudioRecorderTaps {
    let status: InlineAudioRecorderStatus
    let actions: InlineAudioRecorderActions
    let dismiss: InlineAudioRecorderFlow.Dismiss
    let onSubmit: ((URL) -> Void)?
    let onCancel: (() -> Void)?
    let onError: ((String) -> Void)?

    /// ``InlineAudioRecorderFlow/delete(actions:dismiss:onCancel:)`` (CIAR:403-414).
    func delete() {
        InlineAudioRecorderFlow.delete(actions: actions, dismiss: dismiss, onCancel: onCancel)
    }

    /// ``InlineAudioRecorderFlow/send(status:actions:dismiss:onSubmit:onError:)`` (CIAR:524-555).
    func send() {
        Task {
            await InlineAudioRecorderFlow.send(status: status, actions: actions, dismiss: dismiss,
                                               onSubmit: onSubmit, onError: onError)
        }
    }
}

// MARK: - The recorder

/// The inline audio recorder — Compose's `CometChatInlineAudioRecorder`, drawn at v5's size.
///
/// It renders `state` and reports through `actions`; nothing here records. Empty while
/// `state.status` is `.idle`, and while idle it starts itself: it asks for the microphone
/// and calls `startRecording` (CIAR:255-261).
public struct CometChatInlineAudioRecorder: View {
    let state: InlineAudioRecorderState
    let style: CometChatInlineAudioRecorderStyle
    let actions: InlineAudioRecorderActions
    let onSubmit: ((URL) -> Void)?
    let onCancel: (() -> Void)?
    let onError: ((String) -> Void)?
    let waveformView: InlineAudioRecorderWaveformView?
    let controlsView: InlineAudioRecorderControlsView?

    /// Creates the recorder.
    ///
    /// - Parameters:
    ///   - state: the store's state — status, duration, position, amplitudes, error.
    ///   - onSubmit: after send, with the recorded file, once the row has slid away.
    ///   - onCancel: after delete, once the row has slid away.
    ///   - onError: a permission denial, an empty file on send, or the engine's error — the
    ///     last arrives twice, from the engine and from the state (CIAR:191-201;
    ///     android-bugs #71).
    ///   - waveformView: replaces the waveform, given `(amplitudes, progress, isRecording)`.
    ///   - controlsView: replaces the whole row, given the status — not the error row.
    public init(state: InlineAudioRecorderState,
                style: CometChatInlineAudioRecorderStyle = .init(),
                actions: InlineAudioRecorderActions = .init(),
                onSubmit: ((URL) -> Void)? = nil,
                onCancel: (() -> Void)? = nil,
                onError: ((String) -> Void)? = nil,
                waveformView: InlineAudioRecorderWaveformView? = nil,
                controlsView: InlineAudioRecorderControlsView? = nil) {
        self.state = state; self.style = style; self.actions = actions
        self.onSubmit = onSubmit; self.onCancel = onCancel; self.onError = onError
        self.waveformView = waveformView; self.controlsView = controlsView
    }

    /// How the recorder is laid out — internal, and set only by the message composer
    /// (`ComposerBox.swift`) from its `layoutMode`.
    ///
    /// `.multiLine`, the default and the standalone recorder's, is the one panel. `.singleLine`
    /// is the composer's own composition of it (ENG-57725): `[bin] [recorder capsule] [send]`,
    /// three of the composer's floating shapes, 8 apart and bottom-aligned, each its own surface
    /// (``InlineAudioRecorderShapes``) — glass on iOS 26, the shapes' fill in a hairline
    /// elsewhere. The send is the composer's send circle.
    var layout: ComposerLayoutMode = .multiLine

    /// Lays the recorder out as the composer's `layout` draws it.
    func composerLayout(_ layout: ComposerLayoutMode) -> Self {
        var copy = self
        copy.layout = layout
        return copy
    }

    /// Whether the composer that hosts this recorder is Liquid Glass — `.multiLine` only; the
    /// `.singleLine` shapes take their surfaces from the composer's style.
    ///
    /// Internal, and set only by the message composer (`ComposerBox.swift`) from its resolved
    /// style's `chromeBackgroundIsMaterial` — the container's own answer, never a second call to
    /// the gate. It drives two things, and nothing else (spec §4.25):
    ///   · the **panel** drops its fill, because it is a surface drawn inside the container's
    ///     one material; its 1-pt border stays;
    ///   · the **send disc** becomes an interactive glass circle, because it is a control and a
    ///     disc with no fill is a glyph with no tap target.
    /// The `error` recording dot stays solid on both paths: it is a status indicator signalling
    /// "recording", and a translucent red dot over moving message content reads as less, not
    /// more. A recorder used anywhere else is untouched.
    var composerChromeIsMaterial = false

    /// Hosts the recorder inside a composer whose chrome is (or is not) Liquid Glass.
    func composerGlass(_ isMaterial: Bool) -> Self {
        var copy = self
        copy.composerChromeIsMaterial = isMaterial
        return copy
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    /// The composer's resolved style — read by the `.singleLine` shapes only.
    @Environment(\.resolvedComposerStyle) private var composerStyle
    @Environment(\.displayScale) private var displayScale

    /// From send or delete until the row is gone — it keeps the idle the store returns to
    /// from restarting the recording (CIAR:207-210). Never reset, as in CIAR.
    @State private var isDismissing = false
    @State private var isBound = false
    @State private var offsetX: CGFloat = 0
    @State private var rowOpacity: Double = 1

    private struct AutoStartKey: Hashable {
        let status: InlineAudioRecorderStatus
        let isDismissing: Bool
    }

    /// The recorder row, or the error row — nothing while idle.
    public var body: some View {
        let s = ResolvedInlineAudioRecorderStyle(style, theme: theme, colorScheme: colorScheme)
        VStack(spacing: 0) {
            if state.status != .idle {
                content(s)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        .animation(.easeInOut(duration: 0.25), value: state.status == .idle)
        // CIAR's `LaunchedEffect(status, isDismissing)`, after its engine callback (CIAR:151).
        .task(id: AutoStartKey(status: state.status, isDismissing: isDismissing)) {
            if !isBound {
                isBound = true
                let forward = onError
                actions.bindEngine? { forward?($0) }
            }
            await InlineAudioRecorderFlow.autoStart(status: state.status, isDismissing: isDismissing,
                                                    actions: actions, onError: onError)
        }
        // `LaunchedEffect(errorMessage)` (CIAR:199-201).
        .onChange(of: state.errorMessage, initial: true) { _, message in
            if let message { onError?(message) }
        }
        .onDisappear { actions.release?() }
    }

    @ViewBuilder
    private func content(_ s: ResolvedInlineAudioRecorderStyle) -> some View {
        if state.status == .error {
            errorRow(s)
        } else if let controlsView {
            // Compose hands the slot the status alone, outside the container (CIAR:390-391).
            controlsView(state.status)
        } else if layout == .singleLine {
            singleLineRow(s)
        } else {
            standardRow(s)
        }
    }

    // MARK: Rows

    private func standardRow(_ s: ResolvedInlineAudioRecorderStyle) -> some View {
        let controls = InlineAudioRecorderControls(state.status)
        let taps = self.taps
        return HStack(spacing: InlineAudioRecorderMetrics.spacing) {
            RecorderButton(glyph: s.deleteIcon, tint: s.deleteButtonIconColor,
                           background: s.deleteButtonBackgroundColor,
                           label: CometChatStrings.a11yDeleteRecording, id: "delete", action: taps.delete)
            recordPlay(controls.recordPlay, s)
            waveform(s)
            timeLabel(s)
            pauseMic(controls.pauseMic, s)
            Button(action: taps.send) {
                // v5's `custom-send` at its natural 17 × 14 (appearance spec 13.11).
                s.sendIcon
                    .foregroundStyle(s.sendButtonIconColor)
                    .frame(width: InlineAudioRecorderMetrics.sendButtonSize,
                           height: InlineAudioRecorderMetrics.sendButtonSize)
                    .modifier(RecorderSendDisc(fill: s.sendButtonBackgroundColor,
                                               isMaterial: composerChromeIsMaterial))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(CometChatStrings.a11ySendRecording)
            .accessibilityIdentifier("cometchat.composer.recorder.send")
        }
        .modifier(RecorderContainer(style: s, isMaterial: composerChromeIsMaterial, offsetX: offsetX,
                                    opacity: rowOpacity,
                                    label: InlineAudioRecorderText.accessibilityLabel(state)))
    }

    /// The `.singleLine` composer's recorder (ENG-57725): the bin circle, the recorder capsule
    /// holding the same four controls as the panel, and the composer's send circle — 8 apart,
    /// bottom-aligned, so the circles stay by the capsule's last line when its time grows with
    /// Dynamic Type. The three slide out together; there is no panel behind them.
    private func singleLineRow(_ s: ResolvedInlineAudioRecorderStyle) -> some View {
        let controls = InlineAudioRecorderControls(state.status)
        let taps = self.taps
        let shapes = InlineAudioRecorderShapes(style, composer: composerStyle, displayScale: displayScale)
        return HStack(alignment: .bottom, spacing: ComposerMetrics.shapeSpacing) {
            RecorderBinCircle(glyph: s.deleteIcon, tint: s.deleteButtonIconColor, surface: shapes.bin,
                              action: taps.delete)
            HStack(spacing: InlineAudioRecorderMetrics.spacing) {
                recordPlay(controls.recordPlay, s)
                waveform(s)
                timeLabel(s)
                pauseMic(controls.pauseMic, s)
            }
            .modifier(RecorderCapsule(surface: shapes.capsule))
            RecorderSendCircle(icon: shapes.sendIcon, tint: shapes.sendIconTint, surface: shapes.send,
                               action: taps.send)
        }
        .modifier(RecorderPresence(offsetX: offsetX, opacity: rowOpacity,
                                   label: InlineAudioRecorderText.accessibilityLabel(state)))
    }

    /// The time: the position while playing, the duration otherwise.
    private func timeLabel(_ s: ResolvedInlineAudioRecorderStyle) -> some View {
        Text(verbatim: InlineAudioRecorderText.displayTime(state))
            .font(s.durationTextStyle)
            .foregroundStyle(s.durationTextColor)
            .monospacedDigit()
            .lineLimit(1)
            // Grows with Dynamic Type up to AX1, then holds, so the controls keep
            // their room at AX5 (D-34); VoiceOver reads the time from the label.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .frame(minWidth: InlineAudioRecorderMetrics.durationMinWidth)
            .fixedSize()
            .accessibilityLabel(CometChatStrings.a11yDuration(InlineAudioRecorderText.displayTime(state)))
            .accessibilityIdentifier("cometchat.composer.recorder.time")
    }

    /// The delete and send buttons' handlers, for the status drawn now.
    private var taps: InlineAudioRecorderTaps {
        InlineAudioRecorderTaps(status: state.status, actions: actions, dismiss: dismiss,
                                onSubmit: onSubmit, onCancel: onCancel, onError: onError)
    }

    /// Compose's `ErrorStateContent` (CIAR:884-941) — unreachable from the composer, which
    /// leaves recording mode on the error (android-bugs #73). In `.singleLine` it sits in the
    /// recorder capsule alone.
    @ViewBuilder
    private func errorRow(_ s: ResolvedInlineAudioRecorderStyle) -> some View {
        let label = InlineAudioRecorderText.accessibilityLabel(state)
        if layout == .singleLine {
            let shapes = InlineAudioRecorderShapes(style, composer: composerStyle, displayScale: displayScale)
            errorContent()
                .modifier(RecorderCapsule(surface: shapes.capsule))
                .modifier(RecorderPresence(offsetX: offsetX, opacity: rowOpacity, label: label))
        } else {
            errorContent()
                .modifier(RecorderContainer(style: s, isMaterial: composerChromeIsMaterial, offsetX: offsetX,
                                            opacity: rowOpacity, label: label))
        }
    }

    private func errorContent() -> some View {
        let c = theme.colors(for: colorScheme)
        let message = state.errorMessage ?? CometChatStrings.inlineAudioRecorderUnknownError
        return HStack(spacing: 8) {
            Image(systemName: "exclamationmark.circle")
                .resizable().scaledToFit()
                .foregroundStyle(c.error)
                .frame(width: 24, height: 24)
                .accessibilityHidden(true)
            Text(verbatim: message)
                .font(theme.typography.bodyRegular)
                .foregroundStyle(c.error)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(CometChatStrings.a11yError(message))
            Button { actions.recover?() } label: {
                Text(verbatim: CometChatStrings.inlineAudioRecorderRetry)
                    .font(theme.typography.buttonMedium)
                    .foregroundStyle(c.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 4).fill(c.primary))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(CometChatStrings.a11yRetry)
            .accessibilityIdentifier("cometchat.composer.recorder.retry")
        }
    }

    // MARK: Controls

    @ViewBuilder
    private func recordPlay(_ kind: InlineAudioRecorderControls.RecordPlay,
                            _ s: ResolvedInlineAudioRecorderStyle) -> some View {
        let status = state.status
        switch kind {
        case .pulsingIndicator:
            PulsingRecordIndicator(color: s.recordingIndicatorColor)
        case .play:
            RecorderButton(glyph: s.playIcon, symbol: true, tint: s.playButtonIconColor,
                           background: s.playButtonBackgroundColor,
                           label: CometChatStrings.a11yPlayRecording, id: "play") {
                Task { await InlineAudioRecorderFlow.playTapped(status: status, actions: actions) }
            }
        case .pausePlayback:
            RecorderButton(glyph: s.pausePlaybackIcon, tint: s.pauseButtonIconColor,
                           background: s.pauseButtonBackgroundColor,
                           label: CometChatStrings.a11yPausePlayback, id: "pausePlayback") {
                Task { await InlineAudioRecorderFlow.playTapped(status: status, actions: actions) }
            }
        case .placeholder:
            Color.clear.frame(width: InlineAudioRecorderMetrics.buttonSize, height: InlineAudioRecorderMetrics.buttonSize)
        }
    }

    @ViewBuilder
    private func pauseMic(_ kind: InlineAudioRecorderControls.PauseMic,
                          _ s: ResolvedInlineAudioRecorderStyle) -> some View {
        switch kind {
        case .pauseRecording:
            RecorderButton(glyph: s.pauseRecordingIcon, tint: s.pauseRecordingButtonIconColor,
                           background: s.pauseButtonBackgroundColor,
                           label: CometChatStrings.a11yPauseRecording, id: "pauseRecording") {
                actions.pauseRecording?()
            }
        case .resumeRecording:
            RecorderButton(glyph: s.resumeRecordingIcon, tint: s.micButtonIconColor,
                           background: s.micButtonBackgroundColor,
                           label: CometChatStrings.a11yResumeRecording, id: "resume") {
                actions.resumeRecording?()
            }
        case .placeholder:
            Color.clear.frame(width: InlineAudioRecorderMetrics.buttonSize, height: InlineAudioRecorderMetrics.buttonSize)
        }
    }

    @ViewBuilder
    private func waveform(_ s: ResolvedInlineAudioRecorderStyle) -> some View {
        let progress = InlineAudioRecorderText.progress(state)
        let isRecording = state.status == .recording
        Group {
            if let waveformView {
                waveformView(state.amplitudes, progress, isRecording)
            } else {
                let duration = state.duration
                let seekable = state.status == .completed || state.status == .playing
                let seek = actions.seekTo
                CometChatInlineAudioWaveform(
                    amplitudes: state.amplitudes, progress: progress, isRecording: isRecording,
                    isPlaying: state.status == .playing, resolvedStyle: s.waveformStyle,
                    onSeek: seekable ? { p in seek?(InlineAudioRecorderFlow.seekPosition(progress: p, duration: duration)) }
                                     : nil)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: InlineAudioRecorderMetrics.waveformHeight)
    }

    // MARK: Slide-out

    /// `dismissWithSlide` (CIAR:296-329): 250 ms sideways and out, then the completion,
    /// then back in place for the next time.
    private func dismiss(_ direction: InlineAudioRecorderFlow.Direction,
                         _ completion: @escaping @MainActor () -> Void) {
        isDismissing = true
        withAnimation(.easeInOut(duration: InlineAudioRecorderMetrics.dismissDuration)) {
            offsetX = direction == .left ? -InlineAudioRecorderMetrics.dismissDistance
                                         : InlineAudioRecorderMetrics.dismissDistance
            rowOpacity = 0
        } completion: {
            completion()
            var reset = Transaction()
            reset.disablesAnimations = true
            withTransaction(reset) {
                offsetX = 0
                rowOpacity = 1
            }
        }
    }
}

// MARK: - Pieces

/// The panel's send disc (`.multiLine` and the standalone recorder) — the composer's send
/// button treatment, applied to the recorder's
/// own send (spec §4.25): an interactive glass circle on the glass path, v5's filled disc
/// everywhere else. It is always tappable while it is shown, so there is no non-interactive
/// branch here — and, for the same reason, it is always tinted.
///
/// The tint is its own `sendButtonBackgroundColor`, the fill the opaque disc draws, exactly as
/// the composer's send disc tints with `sendButtonActiveBackgroundColor` (§4.25a, §6.3 row 33):
/// it is what gives the glyph its contrast back, and a themed recorder keeps its colour.
private struct RecorderSendDisc: ViewModifier {
    let fill: Color
    let isMaterial: Bool

    func body(content: Content) -> some View {
        if isMaterial, #available(iOS 26.0, *) {
            content.glassEffect(.regular.tint(fill).interactive(), in: .circle)
        } else {
            content.background(Circle().fill(fill))
        }
    }
}

/// The panel (`.multiLine` and the standalone recorder): v5's inset and height, the style's
/// background, border and corner, then the slide-out and the recorder's description
/// (CIAR:352-372).
private struct RecorderContainer: ViewModifier {
    let style: ResolvedInlineAudioRecorderStyle
    /// The host composer's chrome answer — the panel drops its fill when it is glass (§4.25).
    let isMaterial: Bool
    let offsetX: CGFloat
    let opacity: Double
    let label: String

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: style.borderRadius)
        content
            .padding(.horizontal, InlineAudioRecorderMetrics.horizontalInset)
            .frame(maxWidth: .infinity, minHeight: InlineAudioRecorderMetrics.rowHeight)
            .background(shape.fill(isMaterial ? .clear : style.backgroundColor))
            .overlay {
                if style.borderWidth > 0 {
                    shape.strokeBorder(style.borderColor, lineWidth: style.borderWidth)
                }
            }
            .modifier(RecorderPresence(offsetX: offsetX, opacity: opacity, label: label))
    }
}

/// The slide-out on send or delete, and the recorder as one accessibility container with its
/// description — around the panel, or around the `.singleLine` composer's three shapes.
private struct RecorderPresence: ViewModifier {
    /// Towards the right for send, the left for delete — mirrored under right-to-left,
    /// where Compose's `translationX` is not (D-31).
    let offsetX: CGFloat
    let opacity: Double
    let label: String
    @Environment(\.layoutDirection) private var layoutDirection

    func body(content: Content) -> some View {
        content
            .offset(x: layoutDirection == .rightToLeft ? -offsetX : offsetX)   // gated on layoutDirection
            .opacity(opacity)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(label)
            .accessibilityIdentifier("cometchat.composer.recorder")
    }
}

/// The `.singleLine` recorder capsule: the input capsule's 14-pt insets and 40-pt resting
/// height on the shape's surface — fully round unless a corner is set; taller when the time
/// grows with Dynamic Type.
private struct RecorderCapsule: ViewModifier {
    let surface: ComposerSurface<Color>

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, InlineAudioRecorderMetrics.singleLineInset)
            .frame(maxWidth: .infinity, minHeight: InlineAudioRecorderMetrics.singleLineHeight)
            .composerSurface(surface)
    }
}

/// The `.singleLine` bin: the recorder's delete glyph at 20 pt in a 40-pt circle of the
/// composer's shapes — interactive glass, or a solid fill — with the shapes' 44-pt tap target.
private struct RecorderBinCircle: View {
    let glyph: Image
    let tint: Color
    let surface: ComposerSurface<Color>
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ComposerShapeGlyph(image: glyph, tint: tint)
                .frame(width: InlineAudioRecorderMetrics.singleLineButtonSize,
                       height: InlineAudioRecorderMetrics.singleLineButtonSize)
                .composerSurface(surface, interactive: true)
                .composerHitTarget(InlineAudioRecorderMetrics.singleLineButtonSize)
        }
        .buttonStyle(UndimmedButtonStyle())
        .accessibilityLabel(CometChatStrings.a11yDeleteRecording)
        .accessibilityIdentifier("cometchat.composer.recorder.delete")
    }
}

/// The `.singleLine` send: drawn exactly as the composer's active ``ComposerSendCircle`` — its
/// glyph in a 20-pt box on its solid circle, never glass, the same 44-pt tap target — from the
/// surface and glyph ``InlineAudioRecorderShapes`` takes from it. It keeps the recorder's own
/// label and identifier, and is always enabled while shown, as the panel's send is.
private struct RecorderSendCircle: View {
    let icon: Image
    let tint: Color
    let surface: ComposerSurface<Color>
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ComposerShapeGlyph(image: icon, tint: tint)
                .frame(width: InlineAudioRecorderMetrics.singleLineSendSize,
                       height: InlineAudioRecorderMetrics.singleLineSendSize)
                .composerSurface(surface)
                .composerHitTarget(InlineAudioRecorderMetrics.singleLineSendSize)
        }
        .buttonStyle(UndimmedButtonStyle())
        .accessibilityLabel(CometChatStrings.a11ySendRecording)
        .accessibilityIdentifier("cometchat.composer.recorder.send")
    }
}

/// A glyph on a 32 pt circle — v5's recorder buttons, in the panel and inside the `.singleLine`
/// capsule. v5's 24 pt assets draw at their
/// natural size, as `UIButton.setImage` does; an SF Symbol (`symbol`) fills the mark's box.
private struct RecorderGlyph: View {
    let glyph: Image
    var symbol = false
    let tint: Color
    let background: Color

    var body: some View {
        sized
            .foregroundStyle(tint)
            .frame(width: InlineAudioRecorderMetrics.buttonSize, height: InlineAudioRecorderMetrics.buttonSize)
            .background(Circle().fill(background))
            .contentShape(Circle())
            .fixedSize()
    }

    @ViewBuilder
    private var sized: some View {
        if symbol {
            glyph
                .resizable()
                .scaledToFit()
                .frame(width: InlineAudioRecorderMetrics.glyphSize, height: InlineAudioRecorderMetrics.glyphSize)
        } else {
            glyph
        }
    }
}

private struct RecorderButton: View {
    let glyph: Image
    var symbol = false
    let tint: Color
    let background: Color
    let label: String
    let id: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            RecorderGlyph(glyph: glyph, symbol: symbol, tint: tint, background: background)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier("cometchat.composer.recorder.\(id)")
    }
}

/// The recording dot, pulsing between full and 30 % (CIAR:688-718) at v5's size and pace
/// (`CometChatInlineVoiceRecorder.swift:49-54, 328-332`); still under Reduce Motion.
private struct PulsingRecordIndicator: View {
    let color: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    var body: some View {
        // The element is the 32 pt slot, not the 10 pt dot, so it is not a sliver for
        // VoiceOver (Compose's is its 24 dp box, CIAR:702-708).
        Rectangle()
            .fill(Color.clear)
            .frame(width: InlineAudioRecorderMetrics.buttonSize, height: InlineAudioRecorderMetrics.buttonSize)
            .overlay { dot }
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(CometChatStrings.a11yRecordingInProgress)
            .accessibilityIdentifier("cometchat.composer.recorder.indicator")
    }

    /// Only the dot's opacity animates — a repeating animation on the whole view would also
    /// animate where it first lands.
    @ViewBuilder
    private var dot: some View {
        let circle = Circle()
            .fill(color)
            .frame(width: InlineAudioRecorderMetrics.indicatorSize, height: InlineAudioRecorderMetrics.indicatorSize)
        if reduceMotion {
            circle
        } else {
            circle.phaseAnimator([1.0, 0.3]) { content, opacity in
                content.opacity(opacity)
            } animation: { _ in .easeInOut(duration: 0.5) }
        }
    }
}

// MARK: - Waveform

/// How the waveform lays out its bars (CIAW:106-176, 191-231, 246-251).
enum InlineAudioWaveformLayout {

    enum Tint: Equatable { case recording, played, rest }

    /// A fixed count (Compose), or as many as fit (v5, `AudioWaveformView.swift:54-57`).
    static func barCount(_ style: ResolvedInlineAudioWaveformStyle, width: CGFloat) -> Int {
        if let fixed = style.barCount { return fixed }
        let step = style.barWidth + style.barSpacing
        guard step > 0, width > 0 else { return 0 }
        return max(1, Int(width / step))
    }

    /// Where the first bar starts: centred for a fixed count (CIAW:117-120), the leading
    /// edge when the bars fill the width.
    static func startX(_ style: ResolvedInlineAudioWaveformStyle, count: Int, width: CGFloat) -> CGFloat {
        guard style.barCount != nil else { return 0 }
        let total = CGFloat(count) * style.barWidth + CGFloat(max(count - 1, 0)) * style.barSpacing
        return (width - total) / 2
    }

    /// `prepareAmplitudesForDisplay` (CIAW:191-216): zeros on the left while there are
    /// fewer samples than bars — new bars enter on the right — else an even sample.
    static func displayAmplitudes(_ amplitudes: [Float], barCount: Int) -> [Float] {
        guard barCount > 0 else { return [] }
        if amplitudes.isEmpty { return Array(repeating: 0, count: barCount) }
        if amplitudes.count <= barCount {
            return Array(repeating: 0, count: barCount - amplitudes.count) + amplitudes
        }
        let step = Float(amplitudes.count) / Float(barCount)
        return (0..<barCount).map { i in
            amplitudes[min(max(Int(Float(i) * step), 0), amplitudes.count - 1)]
        }
    }

    /// `calculateBarHeight` (CIAW:229-232).
    static func barHeight(amplitude: Float, minHeight: CGFloat, maxHeight: CGFloat) -> CGFloat {
        let a = CGFloat(min(max(amplitude, 0), 1))
        return min(max(minHeight + a * (maxHeight - minHeight), minHeight), maxHeight)
    }

    /// CIAW:148-166: every bar while recording; played bars up to and including the
    /// progress bar while playing or once there is progress; otherwise all at rest.
    static func tint(index: Int, barCount: Int, progress: Float, isRecording: Bool, isPlaying: Bool) -> Tint {
        let p = min(max(progress, 0), 1)
        if isRecording { return .recording }
        if isPlaying || p > 0 { return index <= Int(p * Float(barCount)) ? .played : .rest }
        return .rest
    }

    /// A touch at `x` as progress: across the whole width (CIAW:85, 94) — not the bars,
    /// which a fixed count centres (android-bugs #72).
    static func seekProgress(x: CGFloat, width: CGFloat) -> Float {
        guard width > 0 else { return 0 }
        return Float(min(max(x / width, 0), 1))
    }
}

/// The recorder's waveform — Compose's `CometChatInlineAudioWaveform`: bars from the
/// amplitudes, all in the recording colour while recording, split at the progress while
/// playing; a tap or a drag seeks when `onSeek` is given and it is not recording.
public struct CometChatInlineAudioWaveform: View {
    let amplitudes: [Float]
    let progress: Float
    let isRecording: Bool
    let isPlaying: Bool
    let style: CometChatInlineAudioWaveformStyle
    let resolved: ResolvedInlineAudioWaveformStyle?
    let onSeek: ((Float) -> Void)?

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    /// Creates a waveform.
    ///
    /// - Parameters:
    ///   - amplitudes: The recorded levels, padded or sampled to the number of bars that fit.
    ///   - progress: Playback position, `0...1`; bars before it take the playing colour.
    ///   - isRecording: Every bar takes the recording colour, and seeking is off.
    ///   - isPlaying: Split the bars at `progress`, as any `progress` above zero does.
    ///   - onSeek: A tap or a drag, as a fraction `0...1` of the width; `nil` turns seeking off.
    public init(amplitudes: [Float] = [], progress: Float = 0, isRecording: Bool = false,
                isPlaying: Bool = false, style: CometChatInlineAudioWaveformStyle = .init(),
                onSeek: ((Float) -> Void)? = nil) {
        self.amplitudes = amplitudes; self.progress = progress
        self.isRecording = isRecording; self.isPlaying = isPlaying
        self.style = style; self.resolved = nil; self.onSeek = onSeek
    }

    init(amplitudes: [Float], progress: Float, isRecording: Bool, isPlaying: Bool,
         resolvedStyle: ResolvedInlineAudioWaveformStyle, onSeek: ((Float) -> Void)?) {
        self.amplitudes = amplitudes; self.progress = progress
        self.isRecording = isRecording; self.isPlaying = isPlaying
        self.style = .init(); self.resolved = resolvedStyle; self.onSeek = onSeek
    }

    /// The bars, drawn centred across the available width.
    public var body: some View {
        let s = resolved ?? ResolvedInlineAudioWaveformStyle(style, theme: theme, colorScheme: colorScheme)
        let seekingEnabled = onSeek != nil && !isRecording
        GeometryReader { geo in
            let width = geo.size.width
            Canvas { context, size in
                let count = InlineAudioWaveformLayout.barCount(s, width: size.width)
                // v5's level mapping (spec 13.9): each recorded level amplified before it is
                // drawn, so silence is an even row of short bars; the padding for bars with no
                // sample yet stays at the minimum.
                let bars = InlineAudioWaveformLayout.displayAmplitudes(
                    amplitudes.map(CometChatWaveformLevels.display), barCount: count)
                let startX = InlineAudioWaveformLayout.startX(s, count: count, width: size.width)
                let centerY = size.height / 2
                for i in 0..<count {
                    let h = InlineAudioWaveformLayout.barHeight(amplitude: bars[i], minHeight: s.barMinHeight,
                                                                maxHeight: s.barMaxHeight)
                    let rect = CGRect(x: startX + CGFloat(i) * (s.barWidth + s.barSpacing), y: centerY - h / 2,
                                      width: s.barWidth, height: h)
                    let color: Color
                    switch InlineAudioWaveformLayout.tint(index: i, barCount: count, progress: progress,
                                                          isRecording: isRecording, isPlaying: isPlaying) {
                    case .recording: color = s.recordingBarColor
                    case .played: color = s.playingBarColor
                    case .rest: color = s.barColor
                    }
                    context.fill(Path(roundedRect: rect, cornerRadius: s.barCornerRadius), with: .color(color))
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { value in
                    // A drag seeks as it moves (CIAW:89-97)…
                    guard seekingEnabled, value.translation != .zero else { return }
                    onSeek?(InlineAudioWaveformLayout.seekProgress(x: value.location.x, width: width))
                }
                .onEnded { value in
                    // …a tap once, on release (CIAW:81-88).
                    guard seekingEnabled, value.translation == .zero else { return }
                    onSeek?(InlineAudioWaveformLayout.seekProgress(x: value.location.x, width: width))
                },
                including: seekingEnabled ? .all : .subviews)
        }
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isRecording ? CometChatStrings.a11yWaveformRecordingAmplitude
                            : isPlaying ? CometChatStrings.a11yWaveformPlaybackProgress
                                        : CometChatStrings.a11yAudioWaveform)
        .accessibilityIdentifier("cometchat.composer.recorder.waveform")
    }
}

// MARK: - Previews

#Preview("Inline recorder — states") {
    VStack(spacing: 12) {
        CometChatInlineAudioRecorder(state: .sampleRecording)
        CometChatInlineAudioRecorder(state: .samplePaused)
        CometChatInlineAudioRecorder(state: .sampleCompleted)
        CometChatInlineAudioRecorder(state: .samplePlaying)
        CometChatInlineAudioRecorder(state: InlineAudioRecorderState(status: .error, errorMessage: "Microphone busy"))
    }
    .padding()
}
