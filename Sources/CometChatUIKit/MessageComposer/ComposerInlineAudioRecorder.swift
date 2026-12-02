import UIKit
import AVFoundation
import CometChatCore

/// The inline audio recorder — v5's `CometChatInlineVoiceRecorder` look
/// (`Shared/Views/InlineVoiceRecorder/`, origin/master-v5): `[delete] [record/play]
/// [waveform] [time] [pause/mic] [send]`, over Core's ``InlineAudioRecorderStore`` and its
/// engine, with the View toolkit's `CometChatInlineAudioRecorder` behaviour
/// (`chatuikit-kotlin/…/inlineaudiorecorder/CometChatInlineAudioRecorder.kt`, "KIAR"):
///
/// - it starts recording as soon as it is asked, asking for the microphone first; a refusal
///   is reported through `onError` (KIAR:204-238);
/// - it shows as soon as it is asked, before the microphone answers: an idle recorder stands
///   behind a first prompt instead of an empty composer (ENG-57940; KT:3269-3348);
/// - Delete slides it left and cancels; Send stops if needed, slides it right, and submits
///   the file **only** if it exists and is not empty — otherwise nothing is reported
///   (KIAR:274-278, 331-371; android-bugs #16);
/// - leaving the window releases the engine and the store (KIAR:699-720).
///
/// `.multiLine` draws that row as one panel. The `.singleLine` composer lays it out as three of
/// its floating shapes instead (ENG-57726; ``ComposerRecorderShapes``): this view keeps the four
/// middle controls on no panel of its own, and the shapes take ``deleteButton`` and
/// ``sendButton``.
final class ComposerInlineAudioRecorder: UIView, InlineAudioRecordingDelegate {

    let store: InlineAudioRecorderStore
    /// The composer's layout, fixed for the recorder's life: `.multiLine` is the panel,
    /// `.singleLine` the middle of ``ComposerRecorderShapes``.
    let layout: ComposerLayoutMode
    /// The bin. In `.singleLine` it is the bin circle's content, its glyph drawn at 20 pt.
    let deleteButton = ComposerFittedGlyphButton(glyphSide: nil)
    let recordPlayButton = UIButton(type: .custom)
    let recordingIndicator = UIView()
    let pausePlaybackButton = UIButton(type: .custom)
    let waveform = ComposerAudioWaveformView()
    let durationLabel = UILabel()
    let pauseRecordingButton = UIButton(type: .custom)
    let micButton = UIButton(type: .custom)
    /// Send. In `.singleLine` it is the send circle's content, which the composer draws as its
    /// own send circle (`applyRecorderShapes`).
    let sendButton = ComposerFittedGlyphButton(glyphSide: nil)
    /// The recorder's send disc glass — the composer's send-button treatment applied here too
    /// (spec §4.25). Always `isInteractive`: this disc is tappable whenever it is on screen.
    /// `.multiLine` only: the `.singleLine` send circle is solid, never glass.
    let sendButtonGlass = UIVisualEffectView(effect: nil)
    /// The `.singleLine` composer's three shapes, once they hold this recorder; `nil` for the panel.
    weak var shapes: ComposerRecorderShapes?
    /// What shows, hides and slides out with the recorder: the panel, or the three shapes, so the
    /// bin and the send go with it.
    var presenceView: UIView { shapes ?? self }

    var onSubmit: ((URL) -> Void)?
    var onCancel: (() -> Void)?
    var onError: ((String) -> Void)?
    var requestPermission: () async -> Bool = { await ComposerInlineAudioRecorder.microphonePermission() }
    private(set) var isSlideAnimationInProgress = false
    /// Asked to record (``startRecording()``) and not yet slid away or refused. It shows the
    /// recorder whatever the store's status, so it is up behind a first microphone prompt,
    /// while the store is still `.idle` (ENG-57940).
    private(set) var isOpen = false
    private var engine: any InlineAudioRecording { store.recorder }
    private var observing = false
    /// The border's colour, resolved again whenever the appearance changes (spec 13.1).
    private let borderColor: UIColor
    /// v5's panel fill, kept so `chromeIsMaterial` can put it back.
    private let opaqueFill: UIColor
    /// v5's send disc fill (`primary`), kept for the same reason.
    private let sendDiscFill: UIColor
    /// The composer container's own answer (`applyStyle`'s `material`): on the glass path the
    /// panel drops its fill so that one material shows through it (spec §4.25). The 1-pt border
    /// stays, and so do the `error` recording dot and the `primary` send disc — both are
    /// controls rather than surfaces, and a cleared disc is a glyph with no target.
    var chromeIsMaterial = false {
        didSet { applyChromeFill() }
    }

    /// The panel drops its fill on the glass path; the send disc takes an interactive glass
    /// circle instead of dropping its own, because it is a control (spec §4.25). The `error`
    /// recording dot is untouched on both paths — a status indicator, not a control.
    ///
    /// The disc's glass is **tinted** with `sendDiscFill`, v5's `primary` — the fill the opaque
    /// disc draws — exactly as the composer's send disc is (§4.25a, §6.3 row 33): untinted, its
    /// white glyph was not reliably legible over a pale conversation. This disc is always
    /// tappable while it is shown, so it is always tinted and always interactive.
    private func applyChromeFill() {
        // `.singleLine` has no panel: the composer's shapes draw every surface.
        guard layout == .multiLine else { return }
        if chromeIsMaterial, #available(iOS 26.0, *) {
            backgroundColor = .clear
            let effect = UIGlassEffect(style: .regular)
            effect.isInteractive = true
            effect.tintColor = sendDiscFill
            sendButtonGlass.effect = effect
            sendButtonGlass.isHidden = false
            sendButton.backgroundColor = .clear
        } else {
            backgroundColor = opaqueFill
            sendButtonGlass.effect = nil
            sendButtonGlass.isHidden = true
            sendButton.backgroundColor = sendDiscFill
        }
    }
    /// v5's height (CCMC:1216-1261; spec 13.2) — the panel's.
    static let height: CGFloat = 56
    /// The `.singleLine` recorder capsule's resting height — the input capsule's (spec 13.2).
    static let singleLineHeight: CGFloat = ComposerShapeMetrics.inputMinHeight
    /// The `.singleLine` recorder capsule's leading and trailing inset — the input capsule's.
    static let singleLineInset: CGFloat = ComposerShapeMetrics.inputLeadingInset
    /// The record dot's pulse: alpha 1 ↔ 0.3 over 0.5 s, autoreversing (IVR:328-330; spec 13.4).
    static let pulseDuration: CFTimeInterval = 0.5

    init(engine: any InlineAudioRecording, theme t: CometChatUIKitTheme, layout: ComposerLayoutMode = .multiLine) {
        store = InlineAudioRecorderStore(recorder: engine)
        self.layout = layout
        borderColor = t.strokeLight
        opaqueFill = t.background1
        sendDiscFill = t.primary
        super.init(frame: .zero)
        let singleLine = layout == .singleLine
        accessibilityIdentifier = "cometchat.composer.recorder"
        isHidden = true
        if !singleLine {
            // v5's `InlineVoiceRecorderStyle` (IVRS:14-81; spec §4.13).
            backgroundColor = t.background1
            layer.cornerRadius = 8
            layer.borderWidth = 1
            applyBorderColor()
            registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (self: Self, _: UITraitCollection) in
                self.applyBorderColor()
            }
        }

        /// A 32-pt button; `nil` leaves its size to the shape that holds it (`.singleLine`'s bin).
        func icon(_ b: UIButton, _ image: UIImage?, _ tint: UIColor, _ label: String, _ id: String,
                  size: CGFloat? = 32) {
            b.setImage(image?.withRenderingMode(.alwaysTemplate), for: .normal)
            b.imageView?.contentMode = .center
            b.tintColor = tint
            b.accessibilityLabel = label
            b.accessibilityIdentifier = "cometchat.composer.recorder.\(id)"
            b.translatesAutoresizingMaskIntoConstraints = false
            guard let size else { return }
            b.widthAnchor.constraint(equalToConstant: size).isActive = true
            b.heightAnchor.constraint(equalToConstant: size).isActive = true
        }
        icon(deleteButton, CometChatAsset.recorderDelete.uiImage, t.iconTintSecondary,
             CometChatStrings.a11yDeleteRecording, "delete", size: singleLine ? nil : 32)
        // The bin circle's glyph, as the composer's other circles draw theirs (spec 13.3).
        if singleLine { deleteButton.glyphSide = ComposerShapeMetrics.glyphSize }
        icon(recordPlayButton, UIImage(systemName: "play.fill"), t.primary, CometChatStrings.a11yPlayRecording, "play")
        icon(pausePlaybackButton, CometChatAsset.recorderPause.uiImage, t.primary,
             CometChatStrings.a11yPausePlayback, "pausePlayback")
        icon(pauseRecordingButton, CometChatAsset.recorderPause.uiImage, t.iconTintSecondary,
             CometChatStrings.a11yPauseRecording, "pauseRecording")
        icon(micButton, CometChatAsset.recorderResume.uiImage, t.iconTintSecondary,
             CometChatStrings.a11yResumeRecording, "mic")
        sendButton.setImage(CometChatAsset.send.uiImage.withRenderingMode(.alwaysTemplate), for: .normal)
        sendButton.imageView?.contentMode = .center
        sendButton.accessibilityLabel = CometChatStrings.a11ySendRecording
        sendButton.accessibilityIdentifier = "cometchat.composer.recorder.send"
        sendButton.translatesAutoresizingMaskIntoConstraints = false
        if singleLine {
            // The send circle's content: the circle draws the fill; the composer gives the glyph
            // its send's image and tint (`applyRecorderShapes`).
            sendButton.glyphSide = ComposerShapeMetrics.glyphSize
            sendButton.tintColor = t.white
        } else {
            sendButton.tintColor = t.primaryButtonIconTint
            sendButton.backgroundColor = t.primary
            sendButton.layer.cornerRadius = 18
            sendButton.widthAnchor.constraint(equalToConstant: 36).isActive = true
            sendButton.heightAnchor.constraint(equalToConstant: 36).isActive = true
        }
        recordingIndicator.backgroundColor = t.error
        recordingIndicator.layer.cornerRadius = 5
        recordingIndicator.translatesAutoresizingMaskIntoConstraints = false
        recordingIndicator.isAccessibilityElement = true
        recordingIndicator.accessibilityLabel = CometChatStrings.a11yRecordingInProgress
        recordingIndicator.widthAnchor.constraint(equalToConstant: 10).isActive = true
        recordingIndicator.heightAnchor.constraint(equalToConstant: 10).isActive = true
        durationLabel.font = t.bodyRegular
        durationLabel.textColor = t.textSecondary
        durationLabel.text = "00:00"
        waveform.barColor = t.strokeDefault
        waveform.activeBarColor = t.primary
        waveform.translatesAutoresizingMaskIntoConstraints = false
        waveform.heightAnchor.constraint(equalToConstant: ComposerAudioWaveformView.height).isActive = true
        waveform.setContentHuggingPriority(.defaultLow, for: .horizontal)
        waveform.onSeek = { [weak self] progress in self?.seek(progress) }

        let recordSlot = UIView()
        recordSlot.translatesAutoresizingMaskIntoConstraints = false
        for v in [recordingIndicator, recordPlayButton, pausePlaybackButton] { recordSlot.addSubview(v) }
        let pauseSlot = UIView()
        pauseSlot.translatesAutoresizingMaskIntoConstraints = false
        for v in [pauseRecordingButton, micButton] { pauseSlot.addSubview(v) }
        NSLayoutConstraint.activate([
            recordSlot.widthAnchor.constraint(equalToConstant: 32), recordSlot.heightAnchor.constraint(equalToConstant: 32),
            pauseSlot.widthAnchor.constraint(equalToConstant: 32), pauseSlot.heightAnchor.constraint(equalToConstant: 32),
            recordingIndicator.centerXAnchor.constraint(equalTo: recordSlot.centerXAnchor),
            recordingIndicator.centerYAnchor.constraint(equalTo: recordSlot.centerYAnchor),
            recordPlayButton.centerXAnchor.constraint(equalTo: recordSlot.centerXAnchor),
            recordPlayButton.centerYAnchor.constraint(equalTo: recordSlot.centerYAnchor),
            pausePlaybackButton.centerXAnchor.constraint(equalTo: recordSlot.centerXAnchor),
            pausePlaybackButton.centerYAnchor.constraint(equalTo: recordSlot.centerYAnchor),
            pauseRecordingButton.centerXAnchor.constraint(equalTo: pauseSlot.centerXAnchor),
            pauseRecordingButton.centerYAnchor.constraint(equalTo: pauseSlot.centerYAnchor),
            micButton.centerXAnchor.constraint(equalTo: pauseSlot.centerXAnchor),
            micButton.centerYAnchor.constraint(equalTo: pauseSlot.centerYAnchor),
        ])
        let stack = UIStackView(arrangedSubviews: singleLine
            ? [recordSlot, waveform, durationLabel, pauseSlot]
            : [deleteButton, recordSlot, waveform, durationLabel, pauseSlot, sendButton])
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        if singleLine {
            // The capsule's content: the controls centred, the capsule's insets at the sides
            // (``ComposerRecorderShapes``), at least its 40 pt and taller only when the controls
            // are — the time at a large text size.
            let resting = heightAnchor.constraint(equalToConstant: Self.singleLineHeight)
            resting.priority = .defaultLow
            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: leadingAnchor),
                stack.trailingAnchor.constraint(equalTo: trailingAnchor),
                stack.centerYAnchor.constraint(equalTo: centerYAnchor),
                stack.topAnchor.constraint(greaterThanOrEqualTo: topAnchor),
                stack.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor),
                heightAnchor.constraint(greaterThanOrEqualToConstant: Self.singleLineHeight),
                resting,
            ])
        } else {
            // The glass sits behind the disc as a sibling and never takes a touch — `UIButton`
            // re-inserts its own `imageView` as it lays out, so glass inside it would cover the glyph.
            sendButtonGlass.translatesAutoresizingMaskIntoConstraints = false
            sendButtonGlass.isUserInteractionEnabled = false
            sendButtonGlass.isHidden = true
            sendButtonGlass.layer.cornerRadius = 18
            sendButtonGlass.clipsToBounds = true
            addSubview(sendButtonGlass)
            sendSubviewToBack(sendButtonGlass)
            NSLayoutConstraint.activate([
                sendButtonGlass.centerXAnchor.constraint(equalTo: sendButton.centerXAnchor),
                sendButtonGlass.centerYAnchor.constraint(equalTo: sendButton.centerYAnchor),
                sendButtonGlass.widthAnchor.constraint(equalTo: sendButton.widthAnchor),
                sendButtonGlass.heightAnchor.constraint(equalTo: sendButton.heightAnchor),
                stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
                stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
                stack.topAnchor.constraint(equalTo: topAnchor),
                stack.bottomAnchor.constraint(equalTo: bottomAnchor),
                heightAnchor.constraint(equalToConstant: Self.height),
            ])
        }

        deleteButton.addTarget(self, action: #selector(deleteTapped), for: .touchUpInside)
        recordPlayButton.addTarget(self, action: #selector(playTapped), for: .touchUpInside)
        pausePlaybackButton.addTarget(self, action: #selector(pausePlaybackTapped), for: .touchUpInside)
        pauseRecordingButton.addTarget(self, action: #selector(pauseRecordingTapped), for: .touchUpInside)
        micButton.addTarget(self, action: #selector(micTapped), for: .touchUpInside)
        sendButton.addTarget(self, action: #selector(sendTapped), for: .touchUpInside)
        engine.delegate = self
        observing = true
        observe()
    }

    required init?(coder: NSCoder) { fatalError("built in code") }

    private func applyBorderColor() {
        layer.borderColor = borderColor.resolvedColor(with: traitCollection).cgColor
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        // Created before it is in a window, so its trait collection was the default's until now.
        applyBorderColor()
    }

    // MARK: - Start (KIAR:204-259)

    @discardableResult
    func startRecording() -> Bool {
        guard store.status == .idle else { return false }
        isOpen = true
        render()
        Task { @MainActor [weak self] in
            guard let self else { return }
            if await self.requestPermission() {
                self.startRecordingInternal()
            } else {
                self.isOpen = false
                self.onError?("RECORD_AUDIO permission denied")
            }
        }
        return true
    }

    private func startRecordingInternal() {
        if engine.startRecording() { store.startRecording() }
    }

    // MARK: - Controls (KIAR:268-327)

    @objc func deleteTapped() {
        hideWithSlide(left: true)
        engine.deleteRecording()
        store.deleteRecording()
        onCancel?()
    }

    @objc func playTapped() {
        if store.status == .paused {
            Task { @MainActor [weak self] in
                guard let self else { return }
                _ = await self.engine.stopRecording()
                self.store.stopRecording()
                self.engine.startPlayback()
                self.store.startPlayback()
            }
        } else if store.status == .completed {
            engine.startPlayback()
            store.startPlayback()
        }
    }

    @objc func pausePlaybackTapped() {
        if store.status == .playing {
            engine.pausePlayback()
            store.pausePlayback()
        }
    }

    @objc func pauseRecordingTapped() {
        if store.status == .recording {
            _ = engine.pauseRecording()
            store.pauseRecording()
        }
    }

    /// Resumes recording — while paused, and also after playing the recording back
    /// (`completed` or `playing`, ENG-57435): playback stops and a new part is recorded onto
    /// the end of the same voice message. The store follows only if the engine resumed, so a
    /// tap while the parts are still being joined for playback changes nothing.
    @objc func micTapped() {
        guard store.state.canResumeRecording else { return }
        if engine.resumeRecording() { store.resumeRecording() }
    }

    func seek(_ progress: Float) {
        guard store.status == .completed || store.status == .playing else { return }
        let position = Int64(Double(progress) * Double(store.duration))
        engine.seekTo(position)
        store.seekTo(position)
    }

    /// `handleSendClick` (KIAR:331-371).
    @objc func sendTapped() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            let file: URL?
            if self.store.status == .recording || self.store.status == .paused {
                file = await self.engine.stopRecording()
                self.store.stopRecording()
            } else {
                file = self.engine.recordedFile
            }
            self.hideWithSlide(left: false)
            if let file, FileManager.default.fileExists(atPath: file.path),
               ((try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) > 0 {
                self.engine.markAsSubmitted()
                self.onSubmit?(file)
            }
        }
    }

    // MARK: - Engine callbacks (KIAR:373-411)

    func onDurationUpdate(_ durationMs: Int64) { store.updateDuration(durationMs) }
    func onAmplitudeUpdate(_ amplitude: Float) { store.addAmplitude(amplitude) }
    func onStatusChange(_ status: InlineAudioRecorderStatus) {}
    func onRecordingComplete(file: URL, durationMs: Int64, amplitudes: [Float]) {
        store.setFilePath(file.path)
        store.updateDuration(durationMs)
    }
    func onPlaybackPositionUpdate(_ positionMs: Int64) { store.updatePosition(positionMs) }
    func onPlaybackComplete() { store.onPlaybackComplete() }
    func onError(_ message: String) {
        store.handleError(message)
        onError?(message)
    }

    // MARK: - State (KIAR:413-560)

    private func observe() {
        guard observing else { return }
        render()
        withObservationTracking { _ = store.state } onChange: { [weak self] in
            Task { @MainActor in self?.observe() }
        }
    }

    func render() {
        let s = store.state
        let visible = isOpen || s.status != .idle
        let presence = presenceView
        if visible && presence.isHidden { showWithAnimation() }
        else if !visible && !presence.isHidden && !isSlideAnimationInProgress { presence.isHidden = true }
        waveform.amplitudes = s.amplitudes
        waveform.isRecording = s.status == .recording
        waveform.progress = s.playbackProgress
        let time = s.status == .playing ? store.formattedPosition : store.formattedDuration
        durationLabel.text = time
        switch s.status {
        case .recording:
            recordingIndicator.isHidden = false
            recordPlayButton.isHidden = true
            pausePlaybackButton.isHidden = true
            pauseRecordingButton.isHidden = false
            micButton.isHidden = true
        case .paused:
            recordingIndicator.isHidden = true
            recordPlayButton.isHidden = false
            pausePlaybackButton.isHidden = true
            pauseRecordingButton.isHidden = true
            micButton.isHidden = false
        case .completed:
            recordingIndicator.isHidden = true
            recordPlayButton.isHidden = false
            pausePlaybackButton.isHidden = true
            pauseRecordingButton.isHidden = true
            micButton.isHidden = false
        case .playing:
            recordingIndicator.isHidden = true
            recordPlayButton.isHidden = true
            pausePlaybackButton.isHidden = false
            pauseRecordingButton.isHidden = true
            micButton.isHidden = false
        default:
            recordingIndicator.isHidden = true
            recordPlayButton.isHidden = true
            pausePlaybackButton.isHidden = true
            pauseRecordingButton.isHidden = true
            micButton.isHidden = true
        }
        updatePulse(s.status == .recording)
        accessibilityLabel = switch s.status {
        case .recording: CometChatStrings.a11yRecordingInProgressElapsed(time)
        case .paused: CometChatStrings.a11yRecordingPausedAt(time)
        case .completed: CometChatStrings.a11yRecordingCompleteDuration(time)
        case .playing: CometChatStrings.a11yPlayingRecordingTime(time)
        case .error: CometChatStrings.a11yRecordingErrorMessage(s.errorMessage ?? "")
        default: CometChatStrings.a11yAudioRecorder
        }
    }

    private func updatePulse(_ on: Bool) {
        if on && !UIAccessibility.isReduceMotionEnabled {
            guard recordingIndicator.layer.animation(forKey: "pulse") == nil else { return }
            let pulse = CABasicAnimation(keyPath: "opacity")
            pulse.fromValue = 1
            pulse.toValue = 0.3
            pulse.duration = Self.pulseDuration
            pulse.autoreverses = true
            pulse.repeatCount = .infinity
            recordingIndicator.layer.add(pulse, forKey: "pulse")
        } else {
            recordingIndicator.layer.removeAnimation(forKey: "pulse")
        }
    }

    private func showWithAnimation() {
        let presence = presenceView
        presence.isHidden = false
        presence.alpha = 0
        presence.transform = CGAffineTransform(translationX: 0, y: presence.bounds.height * 0.3)
        UIView.animate(withDuration: 0.25) {
            presence.alpha = 1
            presence.transform = .identity
        }
    }

    /// `hideWithSlideLeft/RightAnimation` (KIAR:470-520) — mirrored in right-to-left.
    private func hideWithSlide(left: Bool) {
        isOpen = false
        let presence = presenceView
        guard !presence.isHidden else { return }
        isSlideAnimationInProgress = true
        let rtl = effectiveUserInterfaceLayoutDirection == .rightToLeft
        let distance = (presence.bounds.width > 0 ? presence.bounds.width : 500) * ((left != rtl) ? -1 : 1)
        UIView.animate(withDuration: 0.25, animations: {
            presence.alpha = 0
            presence.transform = CGAffineTransform(translationX: distance, y: 0)
        }, completion: { _ in
            presence.isHidden = true
            presence.alpha = 1
            presence.transform = .identity
            self.isSlideAnimationInProgress = false
        })
    }

    // MARK: - Lifecycle (KIAR:699-720)

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil && window != nil { cleanup() }
    }

    func cleanup() {
        observing = false
        recordingIndicator.layer.removeAnimation(forKey: "pulse")
        engine.release()
        store.release()
    }

    /// The microphone — granted at once if it already is, else the system prompt.
    static func microphonePermission() async -> Bool {
        if AVAudioApplication.shared.recordPermission == .granted { return true }
        return await AVAudioApplication.requestRecordPermission()
    }
}

/// The `.singleLine` composer's recorder (ENG-57726), in the input row's place:
///
///   [🗑] [ record/play  waveform ………  time  pause/mic ] [➤]
///
/// three of the row's floating shapes, 8 apart and bottom-aligned, with no panel behind them —
/// the bin circle round ``ComposerInlineAudioRecorder/deleteButton``, the recorder capsule round
/// the recorder's four middle controls, and the send circle round
/// ``ComposerInlineAudioRecorder/sendButton``. Each is a ``ComposerShapeView``, so it is Liquid
/// Glass on iOS 26 or the theme's fill in a hairline, as the composer's other shapes are; the
/// composer gives them their surfaces (`applyRecorderShapes`). The three show, hide and slide
/// out together: the row is the recorder's ``ComposerInlineAudioRecorder/presenceView``.
final class ComposerRecorderShapes: UIStackView {
    let recorder: ComposerInlineAudioRecorder
    /// The bin circle: interactive glass, a 44-pt tap target.
    let bin: ComposerShapeView
    /// The recorder capsule: the input capsule's 40-pt resting height and 14-pt insets.
    let capsule: ComposerShapeView
    /// The send circle: the composer's send circle with something to send, a 44-pt tap target.
    let send: ComposerShapeView

    init(recorder: ComposerInlineAudioRecorder) {
        self.recorder = recorder
        bin = ComposerShapeView(content: recorder.deleteButton, identifier: "cometchat.composer.recorder.shape.bin")
        capsule = ComposerShapeView(content: recorder, identifier: "cometchat.composer.recorder.shape.capsule")
        send = ComposerShapeView(content: recorder.sendButton, identifier: "cometchat.composer.recorder.shape.send")
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        accessibilityIdentifier = "cometchat.composer.recorder.shapes"
        axis = .horizontal
        alignment = .bottom
        spacing = ComposerShapeMetrics.shapeSpacing
        for shape in [bin, capsule, send] { addArrangedSubview(shape) }
        let circle = ComposerShapeMetrics.circleSize
        bin.isInteractiveGlass = true
        bin.hitOutset = ComposerShapeMetrics.hitOutset(for: circle)
        send.hitOutset = ComposerShapeMetrics.hitOutset(for: circle)
        let inset = ComposerInlineAudioRecorder.singleLineInset
        capsule.contentInsets = .init(top: 0, leading: inset, bottom: 0, trailing: inset)
        capsule.setContentHuggingPriority(.defaultLow, for: .horizontal)
        NSLayoutConstraint.activate([
            bin.widthAnchor.constraint(equalToConstant: circle),
            bin.heightAnchor.constraint(equalToConstant: circle),
            send.widthAnchor.constraint(equalToConstant: circle),
            send.heightAnchor.constraint(equalToConstant: circle),
            capsule.heightAnchor.constraint(greaterThanOrEqualToConstant: ComposerInlineAudioRecorder.singleLineHeight),
        ])
        // The row now carries the recorder's presence: hidden until it opens, as the panel is.
        isHidden = recorder.presenceView.isHidden
        recorder.isHidden = false
        recorder.shapes = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("built in code") }
}

/// The recorder's waveform — v5's `AudioWaveformView`: bars from the amplitudes, the played
/// part in the active colour; a tap or drag seeks.
final class ComposerAudioWaveformView: UIView {
    var amplitudes: [Float] = [] { didSet { setNeedsDisplay() } }
    var progress: Float = 0 { didSet { setNeedsDisplay() } }
    var isRecording = false { didSet { setNeedsDisplay() } }
    var barColor: UIColor = CometChatUIKitTheme.shared.strokeDefault
    var activeBarColor: UIColor = CometChatUIKitTheme.shared.primary
    var onSeek: ((Float) -> Void)?
    /// v5's bars (IVRS:42-50; WAV:16-46; spec 13.9): 3 wide, 2 apart, radius 1.5, at least 15 %
    /// of the waveform's 32.
    static let barWidth: CGFloat = 3
    static let barSpacing: CGFloat = 2
    static let barCornerRadius: CGFloat = 1.5
    static let height: CGFloat = 32
    let minBarHeight: CGFloat = ComposerAudioWaveformView.height * 0.15

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        contentMode = .redraw
        isAccessibilityElement = true
        accessibilityLabel = CometChatStrings.a11yAudioWaveform
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(seekGesture(_:))))
        addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(seekGesture(_:))))
    }

    required init?(coder: NSCoder) { fatalError("built in code") }

    @objc private func seekGesture(_ g: UIGestureRecognizer) {
        guard bounds.width > 0 else { return }
        var fraction = Float(min(max(g.location(in: self).x / bounds.width, 0), 1))
        if effectiveUserInterfaceLayoutDirection == .rightToLeft { fraction = 1 - fraction }
        onSeek?(fraction)
    }

    /// v5's drawing (WAV:147-196): each level amplified (`CometChatWaveformLevels.display` — silence
    /// is an even row of short bars, not dots), a bar `min + level × (max − min)` tall; while
    /// recording the newest levels that fit, from the leading edge; in playback every level sampled
    /// to fit, the bars up to the progress in the active colour.
    override func draw(_ rect: CGRect) {
        guard bounds.width > 0, bounds.height > 0 else { return }
        let step = Self.barWidth + Self.barSpacing
        let count = max(Int(bounds.width / step), 1)
        let levels = CometChatWaveformLevels.displayed(amplitudes.map(CometChatWaveformLevels.display),
                                                       count: count, recording: isRecording)
        for (i, level) in levels.enumerated() {
            let h = CGFloat(CometChatWaveformLevels.barHeight(level: level, minHeight: Double(minBarHeight),
                                                              maxHeight: Double(bounds.height)))
            let x = CGFloat(i) * step
            guard x < bounds.width else { break }
            let active = CometChatWaveformLevels.isActive(index: i, count: levels.count, progress: progress,
                                                          recording: isRecording)
            (active ? activeBarColor : barColor).setFill()
            UIBezierPath(roundedRect: CGRect(x: x, y: (bounds.height - h) / 2, width: Self.barWidth, height: h),
                         cornerRadius: Self.barCornerRadius).fill()
        }
    }
}
