import UIKit
import CometChatSDK
import CometChatCore

/// Delegate — the UIKit way to observe the call buttons. `@objc` for Objective-C hosts.
@objc(CometChatCallButtonsDelegate)
@MainActor
public protocol CometChatCallButtonsDelegate: AnyObject {
    @objc optional func onVoiceCallClick(user: CometChatSDK.User?, group: CometChatSDK.Group?)
    @objc optional func onVideoCallClick(user: CometChatSDK.User?, group: CometChatSDK.Group?)
    @objc optional func onCallInitiated(call: Call)
    @objc optional func onStartDirectCall(message: BaseMessage)
    @objc optional func onError(error: NSError)
}

/// **The call buttons, natively in UIKit** — a `UIStackView`, as v5's is.
///
/// Behaviour is Android's View toolkit's (`chatuikit-kotlin/.../callbuttons/
/// CometChatCallButtons.kt` on dev-v6) over the shared `CallButtonsStore`; names are
/// v5's where v5 has them. A tap runs the click handler if one is set, and nothing
/// else; otherwise the store starts the call and reports `onCallInitiated` (1:1) or
/// `onStartDirectCall` (group).
///
/// Where neither those nor the matching delegate method is set, the call opens as
/// Android opens its call screens: a 1:1 call rings on `CometChatOutgoingCall`
/// (`CallCoordinator.showOutgoing(_:)`), a group call joins its meeting on
/// `CometChatOngoingCall` (`joinMeeting`, the session id from the meeting message). The
/// screen is `CometChatCallPresenter`'s when it is started, else presented full screen
/// from these buttons' controller.
///
/// Deviation 1 (plan D6) — the buttons show only when something can show the call:
/// `CallingAvailability.isCallScreenAvailable` (the Kit built with the Calls SDK and
/// calling on), or else a click handler, `onCallInitiated` / `onStartDirectCall`, or the
/// matching delegate method. No calling check of their own, as on Android.
@objc(CometChatCallButtons)
@MainActor
open class CometChatCallButtons: UIStackView {

    // MARK: - Style

    /// The default every new instance copies — the View toolkit's XML style reference.
    @objc public static var style = CallButtonStyle()

    @objc public var style: CallButtonStyle = CometChatCallButtons.style.makeCopy() {
        didSet { setupStyle() }
    }

    @objc public var theme = CometChatUIKitTheme.shared { didSet { setupStyle() } }

    @objc public weak var delegate: CometChatCallButtonsDelegate? { didSet { render() } }

    // MARK: - Data

    @objc public var user: CometChatSDK.User? { store.user }
    @objc public var group: CometChatSDK.Group? { store.group }
    public private(set) var store: CallButtonsStore

    // MARK: - v5's properties

    @objc public var hideVoiceCallButton = false { didSet { render() } }
    @objc public var hideVideoCallButton = false { didSet { render() } }
    /// Shown under the icon when non-empty (`setVoiceButtonText`).
    @objc public var voiceCallIconText: String? {
        didSet { voice.label.text = voiceCallIconText; voice.label.isHidden = (voiceCallIconText ?? "").isEmpty }
    }
    @objc public var videoCallIconText: String? {
        didSet { video.label.text = videoCallIconText; video.label.isHidden = (videoCallIconText ?? "").isEmpty }
    }
    public var onVoiceCallClick: ((CometChatSDK.User?, CometChatSDK.Group?) -> Void)? { didSet { render() } }
    public var onVideoCallClick: ((CometChatSDK.User?, CometChatSDK.Group?) -> Void)? { didSet { render() } }

    // MARK: - The View toolkit's

    /// `setButtonTextVisibility` — both labels, whatever their text.
    @objc public var hideButtonText = true {
        didSet { [voice, video].forEach { $0.label.isHidden = hideButtonText } }
    }
    /// `setButtonIconVisibility`.
    @objc public var hideButtonIcon = false {
        didSet { [voice, video].forEach { $0.icon.isHidden = hideButtonIcon } }
    }
    /// `hideButtonBackground` — the disc behind each icon, hidden by default.
    @objc public var hideButtonBackground = true {
        didSet { hideVoiceCallButtonBackground = hideButtonBackground; hideVideoCallButtonBackground = hideButtonBackground }
    }
    @objc public var hideVoiceCallButtonBackground = true { didSet { voice.disc.isHidden = hideVoiceCallButtonBackground } }
    @objc public var hideVideoCallButtonBackground = true { didSet { video.disc.isHidden = hideVideoCallButtonBackground } }
    /// `setVoiceCallButtonBackgroundTint`.
    @objc public var voiceCallButtonBackgroundTint: UIColor? {
        didSet { if let c = voiceCallButtonBackgroundTint { voice.disc.backgroundColor = c } }
    }
    @objc public var videoCallButtonBackgroundTint: UIColor? {
        didSet { if let c = videoCallButtonBackgroundTint { video.disc.backgroundColor = c } }
    }

    private var onCallInitiated: ((Call) -> Void)?
    private var onStartDirectCall: ((BaseMessage) -> Void)?
    private var onError: ((CometChatException) -> Void)?

    /// The coordinator the default calls go through — `CallCoordinator.shared` unless a test
    /// injects one.
    var callCoordinator: CallCoordinator?
    var coordinator: CallCoordinator { callCoordinator ?? .shared }

    // MARK: - Subviews

    let voice = CallButtonView(kind: .voice)
    let video = CallButtonView(kind: .video)

    // MARK: - Init

    /// v5's initialiser.
    @objc public init(width: CGFloat, height: CGFloat) {
        self.store = CallButtonsStore()
        super.init(frame: CGRect(x: 0, y: 0, width: width, height: height))
        commonInit()
    }

    public override init(frame: CGRect) {
        self.store = CallButtonsStore()
        super.init(frame: frame)
        commonInit()
    }

    public required init(coder: NSCoder) {
        self.store = CallButtonsStore()
        super.init(coder: coder)
        commonInit()
    }

    private func commonInit() {
        axis = .horizontal
        alignment = .center
        addArrangedSubview(voice)
        addArrangedSubview(video)
        voice.onTap = { [weak self] in self?.tapped(.voice) }
        video.onTap = { [weak self] in self?.tapped(.video) }
        attach(store)
        setupStyle()
        render()
    }

    /// Renders this store instead of the view's own.
    @discardableResult
    public func set(store: CallButtonsStore) -> Self {
        let user = self.user, group = self.group
        self.store = store
        attach(store)
        if let user { store.set(user: user) }
        if let group { store.set(group: group) }
        return self
    }

    private func attach(_ store: CallButtonsStore) {
        store.onEvent = { [weak self] in self?.handle($0) }
        store.onError = { [weak self] in self?.report($0) }
        store.start()
    }

    // MARK: - Subject (v5's names)

    @discardableResult
    @objc public func set(user: CometChatSDK.User) -> Self {
        store.set(user: user)
        buildButton(forUser: user)
        return self
    }

    @discardableResult
    @objc public func set(group: CometChatSDK.Group) -> Self {
        store.set(group: group)
        buildButton(forGroup: group)
        return self
    }

    /// **Override point** — v5's: prepares the buttons for a user.
    @objc open func buildButton(forUser: CometChatSDK.User) { render() }

    /// **Override point** — v5's: prepares the buttons for a group.
    @objc open func buildButton(forGroup: CometChatSDK.Group) { render() }

    /// **Override point** — v5's: starts a group call. By default the store sends
    /// the meeting message and reports `onStartDirectCall`.
    @objc open func startGroupCall(sessionID: String, group: CometChatSDK.Group, isVideoCall: Bool) {
        store.initiateCall(isVideoCall ? .video : .voice)
    }

    // MARK: - Callbacks

    @discardableResult
    @objc public func set(onVoiceCallClick: @escaping (CometChatSDK.User?, CometChatSDK.Group?) -> Void) -> Self {
        self.onVoiceCallClick = onVoiceCallClick; return self
    }
    @discardableResult
    @objc public func set(onVideoCallClick: @escaping (CometChatSDK.User?, CometChatSDK.Group?) -> Void) -> Self {
        self.onVideoCallClick = onVideoCallClick; return self
    }
    @discardableResult
    @objc public func set(onCallInitiated: @escaping (Call) -> Void) -> Self {
        self.onCallInitiated = onCallInitiated; render(); return self
    }
    @discardableResult
    @objc public func set(onStartDirectCall: @escaping (BaseMessage) -> Void) -> Self {
        self.onStartDirectCall = onStartDirectCall; render(); return self
    }
    @discardableResult
    @objc public func set(onError: @escaping (CometChatException) -> Void) -> Self {
        self.onError = onError; return self
    }
    @discardableResult
    @objc public func set(style: CallButtonStyle) -> Self { self.style = style; return self }

    // MARK: - Style (override point)

    /// **Override point** — applies the style, as the View toolkit's `applyStyle`.
    @objc open func setupStyle() {
        let s = style, t = theme
        spacing = s.marginBetweenButtons > 0 ? s.marginBetweenButtons : 8   // v5 Spacing.s2
        voice.apply(s.voiceCallButtonStyle, theme: t, defaultIcon: "phone")
        video.apply(s.videoCallButtonStyle, theme: t, defaultIcon: "video")
    }

    // MARK: - Hit area

    /// v5's 44-pt target (`CometChatCallButton.swift:72-82`): a touch in the margin around a
    /// smaller button arrives, though it falls outside the stack. A button already 44 pt or more
    /// adds none. Unlike v5's `CometChatHitArea.contains`, no sibling's frame is consulted: which
    /// view sits on top is the host's composition (register CB-4).
    public override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        super.point(inside: point, with: event) || hitAreas().contains { $0.area.contains(point) }
    }

    /// A touch in a margin, or where two margins meet, goes to the nearest visible button —
    /// v5's `CometChatHitArea.target`.
    public override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        guard let hit, hit === self || hit.isDescendant(of: voice) || hit.isDescendant(of: video) else {
            return hit
        }
        let nearest = hitAreas().filter { $0.area.contains(point) }
            .min { Self.distance(point, $0.button.frame) < Self.distance(point, $1.button.frame) }
        return nearest?.button ?? hit
    }

    /// Each visible button's frame, grown evenly to 44 pt where it is smaller.
    private func hitAreas() -> [(button: CallButtonView, area: CGRect)] {
        [voice, video].filter { !$0.isHidden }.map { button in
            let frame = button.frame
            let dx = max(0, (44 - frame.width) / 2), dy = max(0, (44 - frame.height) / 2)
            return (button, frame.insetBy(dx: -dx, dy: -dy))
        }
    }

    private static func distance(_ point: CGPoint, _ rect: CGRect) -> CGFloat {
        let dx = max(rect.minX - point.x, 0, point.x - rect.maxX)
        let dy = max(rect.minY - point.y, 0, point.y - rect.maxY)
        return dx * dx + dy * dy
    }

    // MARK: - Render

    /// Deviation 1: something can show the call.
    var canShowCall: Bool {
        CallingAvailability.isCallScreenAvailable
            || onVoiceCallClick != nil || onVideoCallClick != nil
            || onCallInitiated != nil || onStartDirectCall != nil
            || delegate?.onVoiceCallClick != nil || delegate?.onVideoCallClick != nil
            || delegate?.onCallInitiated != nil || delegate?.onStartDirectCall != nil
    }

    func render() {
        voice.isHidden = hideVoiceCallButton
        video.isHidden = hideVideoCallButton
        isHidden = !canShowCall
    }

    // MARK: - Actions

    /// A custom handler replaces the call, as the View toolkit's click listeners do.
    private func tapped(_ kind: CallKind) {
        let custom = kind == .voice ? onVoiceCallClick : onVideoCallClick
        if let custom { custom(user, group); return }
        if kind == .voice, delegate?.onVoiceCallClick != nil {
            delegate?.onVoiceCallClick?(user: user, group: group); return
        }
        if kind == .video, delegate?.onVideoCallClick != nil {
            delegate?.onVideoCallClick?(user: user, group: group); return
        }
        if let group { startGroupCall(sessionID: group.guid, group: group, isVideoCall: kind == .video) }
        else { store.initiateCall(kind) }
    }

    /// The View toolkit's event collector (`:127-166`): the host's callback or delegate method
    /// when set, else the call opens (Android's `launchOutgoingCallScreen` /
    /// `launchConferenceCallScreen`).
    func handle(_ event: CallButtonsEvent) {
        switch event {
        case .callInitiated(let call):
            if onCallInitiated != nil || delegate?.onCallInitiated != nil {
                onCallInitiated?(call)
                delegate?.onCallInitiated?(call: call)
                return
            }
            let coordinator = self.coordinator
            let ringing = coordinator.showOutgoing(call)
            CallScreenPresentation.present(from: self, coordinator: coordinator) {
                CometChatOutgoingCall(ringing: ringing, coordinator: coordinator)
            }
        case .startDirectCall(let message):
            if onStartDirectCall != nil || delegate?.onStartDirectCall != nil {
                onStartDirectCall?(message)
                delegate?.onStartDirectCall?(message: message)
                return
            }
            // The id the Kit wrote (`sessionID`), not the bubble's `sessionId` (L155).
            guard let meeting = MeetingSession(message) else { return }
            let coordinator = self.coordinator
            let group = self.group ?? (message.receiver as? CometChatSDK.Group)
            let joined = coordinator.joinMeeting(sessionID: meeting.sessionID, kind: meeting.kind,
                                                 title: group?.name ?? "",
                                                 avatarURL: group?.icon.flatMap(URL.init(string:)))
            CallScreenPresentation.present(from: self, coordinator: coordinator) {
                CometChatOngoingCall(store: joined, coordinator: coordinator)
            }
        case .callRejected:
            break   // the View toolkit does nothing with it (`:152-153`)
        }
    }

    private func report(_ error: CometChatError) {
        onError?(CometChatException(errorCode: error.code, errorDescription: error.message))
        delegate?.onError?(error: NSError(domain: error.code, code: 0,
                                          userInfo: [NSLocalizedDescriptionKey: error.message]))
    }
}

/// One button: a card (background, corner radius, stroke) holding the icon over its
/// optional disc, and the label under it — the View toolkit's layout.
@MainActor
final class CallButtonView: UIView {
    let kind: CallKind
    let stack = UIStackView()
    let iconHolder = UIView()
    let disc = UIView()
    let icon = UIImageView()
    let label = UILabel()
    var onTap: (() -> Void)?
    private var iconWidth: NSLayoutConstraint!
    private var iconHeight: NSLayoutConstraint!
    private var edges: [NSLayoutConstraint] = []

    init(kind: CallKind) {
        self.kind = kind
        super.init(frame: .zero)
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = kind == .voice ? CometChatStrings.voiceCall : CometChatStrings.videoCall
        accessibilityIdentifier = kind == .voice ? "cometchat.callButtons.voice" : "cometchat.callButtons.video"

        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 6                      // v5 `CometChatButton.swift:112`
        stack.translatesAutoresizingMaskIntoConstraints = false
        [disc, icon].forEach { $0.translatesAutoresizingMaskIntoConstraints = false; iconHolder.addSubview($0) }
        disc.isHidden = true
        icon.contentMode = .center
        label.isHidden = true
        label.adjustsFontForContentSizeCategory = true
        stack.addArrangedSubview(iconHolder)
        stack.addArrangedSubview(label)
        addSubview(stack)

        iconWidth = icon.widthAnchor.constraint(equalToConstant: 22)
        iconHeight = icon.heightAnchor.constraint(equalToConstant: 22)
        edges = [
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ]
        NSLayoutConstraint.activate(edges + [
            iconWidth, iconHeight,
            icon.centerXAnchor.constraint(equalTo: iconHolder.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: iconHolder.centerYAnchor),
            icon.leadingAnchor.constraint(greaterThanOrEqualTo: iconHolder.leadingAnchor),
            icon.topAnchor.constraint(greaterThanOrEqualTo: iconHolder.topAnchor),
            disc.centerXAnchor.constraint(equalTo: iconHolder.centerXAnchor),
            disc.centerYAnchor.constraint(equalTo: iconHolder.centerYAnchor),
            disc.widthAnchor.constraint(equalTo: icon.widthAnchor, constant: 16),
            disc.heightAnchor.constraint(equalTo: disc.widthAnchor),
            iconHolder.widthAnchor.constraint(greaterThanOrEqualTo: icon.widthAnchor),
            iconHolder.heightAnchor.constraint(greaterThanOrEqualTo: icon.heightAnchor),
        ])
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func apply(_ s: CallButtonItemStyle, theme t: CometChatUIKitTheme, defaultIcon: String) {
        if let image = s.icon {
            icon.image = image.withRenderingMode(.alwaysTemplate)
        } else {
            icon.image = UIImage(systemName: defaultIcon,
                                 withConfiguration: UIImage.SymbolConfiguration(pointSize: 17))
        }
        icon.tintColor = s.iconTint ?? t.iconTintPrimary
        let side = s.iconSize > 0 ? s.iconSize : 22                        // v5's 22pt glyph box
        iconWidth.constant = s.iconSize > 0 ? side : (icon.image?.size.width ?? side)
        iconHeight.constant = side
        icon.contentMode = s.iconSize > 0 ? .scaleAspectFit : .center
        label.textColor = s.textColor ?? t.iconTintPrimary                 // v5 tints its label like the glyph
        label.font = s.textFont ?? t.bodyRegular
        backgroundColor = s.backgroundColor ?? .clear
        layer.cornerRadius = s.cornerRadius
        layer.borderWidth = s.strokeWidth
        layer.borderColor = s.strokeColor?.cgColor
        disc.layer.cornerRadius = (iconHeight.constant + 16) / 2
        if disc.backgroundColor == nil { disc.backgroundColor = t.extendedPrimary100 }
        let p = s.buttonPadding
        edges[0].constant = p; edges[1].constant = -p; edges[2].constant = p; edges[3].constant = -p
    }

    /// A 44pt hit area around a smaller button, with nothing drawn moving (plan D10).
    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        let dx = min(0, (bounds.width - 44) / 2), dy = min(0, (bounds.height - 44) / 2)
        return bounds.insetBy(dx: dx, dy: dy).contains(point)
    }

    override func accessibilityActivate() -> Bool { onTap?(); return true }

    @objc private func tapped() { onTap?() }
}
