import Foundation
import AVFoundation
#if canImport(CometChatUI)
import CometChatUI
#endif
import CometChatCore

/// The inline audio recorder's store and engine, wired as Compose's recorder wires them
/// (CIAR:117-273) — what the pure recorder asks for through ``InlineAudioRecorderActions``
/// (android-bugs D-32).
///
/// Compose's composer gives its recorder a `viewModel()` scoped to its owner, so one
/// recorder view model — and, through `InlineAudioRecorderManagerRegistry`, one engine —
/// serves every recording the composer makes (MC:1317-1320; CIAR:144-148). The connected
/// composer keeps one session for its lifetime the same way.
///
/// It is the engine's delegate (held weakly by the engine; the composer holds the
/// session) and mirrors every report into the store, as CIAR's `InlineAudioRecorderCallback`
/// does (CIAR:151-196).
@MainActor
final class ComposerRecorderSession: InlineAudioRecordingDelegate {

    let store: InlineAudioRecorderStore
    /// Asks for the microphone — Compose's `rememberMultiplePermissionsState` over
    /// `RECORD_AUDIO` (CIAR:204-253). `true` when granted, at once if it already is.
    let requestPermission: @MainActor () async -> Bool
    /// The recorder's `onError`, handed over by `bindEngine` (CIAR:192-195).
    private var onError: (@MainActor (String) -> Void)?

    init(store: InlineAudioRecorderStore = InlineAudioRecorderStore(),
         requestPermission: @escaping @MainActor () async -> Bool = ComposerRecorderSession.microphonePermission) {
        self.store = store
        self.requestPermission = requestPermission
    }

    private var engine: any InlineAudioRecording { store.recorder }

    /// The pure recorder's actions over this store and its engine — each CIAR handler's
    /// engine call, then its view-model call, in CIAR's order.
    var actions: InlineAudioRecorderActions {
        InlineAudioRecorderActions(
            bindEngine: { [self] onError in
                // `LaunchedEffect(recorderManager) { setCallback(…) }` (CIAR:151).
                self.onError = onError
                engine.delegate = self
            },
            requestPermission: { [self] in await requestPermission() },
            // CIAR:227-228, 245-248 — the store starts only if the engine did.
            startRecording: { [self] in if engine.startRecording() { store.startRecording() } },
            // CIAR:510-513.
            pauseRecording: { [self] in _ = engine.pauseRecording(); store.pauseRecording() },
            // CIAR:514-517 — and, unlike Android, after playing the recording back
            // (ENG-57435). The store follows only if the engine resumed: a tap while the parts
            // are still being joined for playback changes nothing.
            resumeRecording: { [self] in if engine.resumeRecording() { store.resumeRecording() } },
            // CIAR:433-434, 535 — `recorderManager.stopRecording().also { viewModel.stopRecording() }`.
            stopRecording: { [self] in
                let file = await engine.stopRecording()
                store.stopRecording()
                return file
            },
            // CIAR:537.
            recordedFile: { [self] in engine.recordedFile },
            // CIAR:436-441.
            startPlayback: { [self] in engine.startPlayback(); store.startPlayback() },
            // CIAR:443-444.
            pausePlayback: { [self] in engine.pausePlayback(); store.pausePlayback() },
            // CIAR:477-481.
            seekTo: { [self] position in engine.seekTo(position); store.seekTo(position) },
            // CIAR:404-406 — the microphone goes at once, before the slide.
            discardRecording: { [self] in engine.deleteRecording() },
            // CIAR:411.
            deleteRecording: { [self] in store.deleteRecording() },
            // CIAR:545-548.
            markAsSubmitted: { [self] in engine.markAsSubmitted() },
            // CIAR:381-384 — the view model first, then the engine.
            recover: { [self] in store.recover(); engine.deleteRecording() },
            // CIAR:265-273 — the registry releases the engine with the last recorder, then the
            // view model is released.
            release: { [self] in engine.release(); store.release() })
    }

    // MARK: - InlineAudioRecordingDelegate (CIAR:152-196)

    func onDurationUpdate(_ durationMs: Int64) { store.updateDuration(durationMs) }

    func onAmplitudeUpdate(_ amplitude: Float) { store.addAmplitude(amplitude) }

    /// The engine's own transitions are mirrored — except `idle`, which the send and delete
    /// flows reach themselves after their slide-out (CIAR:160-175). `recording` goes through
    /// the store's own resume where it applies, so resuming after playback also resets the
    /// position and the file path (ENG-57435).
    func onStatusChange(_ status: InlineAudioRecorderStatus) {
        guard status != .idle, store.status != status else { return }
        if status == .recording, store.resumeRecording() { return }
        var state = store.state
        state.status = status
        store.setState(state)
    }

    func onRecordingComplete(file: URL, durationMs: Int64, amplitudes: [Float]) {
        store.setFilePath(file.path)
        store.updateDuration(durationMs)
    }

    func onPlaybackPositionUpdate(_ positionMs: Int64) { store.updatePosition(positionMs) }

    func onPlaybackComplete() { store.onPlaybackComplete() }

    /// `viewModel.handleError(message)` then `onError(message)` — and the store's error
    /// reaches `onError` a second time through the recorder's `LaunchedEffect(errorMessage)`
    /// (CIAR:191-201; android-bugs #71).
    func onError(_ message: String) {
        store.handleError(message)
        onError?(message)
    }

    // MARK: - Permission

    /// The shipping permission check: granted at once if already granted, otherwise the
    /// system prompt (a refusal made earlier answers `false` without one).
    static func microphonePermission() async -> Bool {
        if AVAudioApplication.shared.recordPermission == .granted { return true }
        return await AVAudioApplication.requestRecordPermission()
    }
}
