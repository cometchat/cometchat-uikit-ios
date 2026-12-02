import UIKit
import CometChatSDK
import CometChatCore

// What the UIKit call screens share (plans/ios-uikit-v6-calls/CometChatUIKit.md §3): the host
// for the Calls SDK's view, the avatar, a session claim, and the components' own presentation
// when `CometChatCallPresenter` is not started. The UIKit twin of the SwiftUI toolkit's
// `CallPresentation.swift` and `CallContainerView.swift`; the claims registry and the meeting
// reader are Core's, so the two toolkits read one.

// MARK: - The call view's host

/// Holds the view the Calls SDK draws the call into — Core's `OngoingCallStore.containerView` —
/// edge to edge.
///
/// It is **reparented** here, never created: the store joined into it before any screen existed
/// (an answer from the lock screen connects audio first), and the screen that comes later embeds
/// it. Letting it go does not end the call — the coordinator ends calls.
final class CallContainerHost: UIView {
    private(set) weak var callView: UIView?

    func attach(_ view: UIView) {
        if let callView, callView !== view, callView.superview === self { callView.removeFromSuperview() }
        callView = view
        guard view.superview !== self else { return }
        // `addSubview` takes it from wherever it was — the screen it was answered under, or the
        // outgoing screen that just became this one.
        view.frame = bounds
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        insertSubview(view, at: 0)
    }

    /// Lets the call view go, unless another screen already took it.
    func detach() {
        if let callView, callView.superview === self { callView.removeFromSuperview() }
        callView = nil
    }
}

// MARK: - Avatar

/// A round avatar at any size: the initials on a tint, replaced by the image once it loads —
/// the call log's 48-pt row avatar, the outgoing screen's 120-pt one.
final class CallAvatarView: UIView {
    let initialsLabel = UILabel()
    let imageView = UIImageView()
    private var task: Task<Void, Never>?
    private var loadedURL: URL?

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        for v in [initialsLabel, imageView] as [UIView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
            NSLayoutConstraint.activate([
                v.leadingAnchor.constraint(equalTo: leadingAnchor), v.trailingAnchor.constraint(equalTo: trailingAnchor),
                v.topAnchor.constraint(equalTo: topAnchor), v.bottomAnchor.constraint(equalTo: bottomAnchor),
            ])
        }
        initialsLabel.textAlignment = .center
        // A fixed circle with a Dynamic Type font would truncate the initials (traps.md).
        initialsLabel.adjustsFontSizeToFitWidth = true
        initialsLabel.minimumScaleFactor = 0.3
        imageView.contentMode = .scaleAspectFill
        imageView.isHidden = true
        isAccessibilityElement = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// v5's `AvatarStyle.cornerRadius`: negative is a circle, the default.
    var cornerRadius: CGFloat = -1 { didSet { setNeedsLayout() } }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = cornerRadius >= 0 ? cornerRadius : min(bounds.width, bounds.height) / 2
    }

    func configure(name: String, url: URL?, background: UIColor, textColor: UIColor, font: UIFont) {
        backgroundColor = background
        initialsLabel.font = font
        initialsLabel.textColor = textColor
        initialsLabel.text = CometChatGroupListItem.initials(for: name)
        load(url)
    }

    private func load(_ url: URL?) {
        guard url != loadedURL else { return }
        loadedURL = url
        task?.cancel()
        imageView.image = nil
        imageView.isHidden = true
        guard let url else { return }
        task = Task { [weak self] in
            let image = await CometChatImageLoader.shared.image(for: url)
            guard !Task.isCancelled, let self, let image else { return }
            self.imageView.image = image
            self.imageView.isHidden = false
        }
    }

    /// Clears the in-flight load — the wrong face must never land on a reused row (traps.md).
    func reset() {
        task?.cancel()
        task = nil
        loadedURL = nil
        imageView.image = nil
        imageView.isHidden = true
    }
}

// MARK: - Claims

/// A call screen's hold on its session while it is on screen, in Core's `CallScreenClaims` —
/// so neither toolkit's presenter shows a second screen for the call this one shows.
@MainActor
final class CallScreenClaimHolder {
    private var held: (sessionID: String, coordinator: CallCoordinator)?

    /// Holds `sessionID` instead of whatever was held; `nil` lets go.
    func hold(_ sessionID: String?, on coordinator: CallCoordinator) {
        if let held, held.sessionID == sessionID, held.coordinator === coordinator { return }
        let claims = CallScreenClaims.shared
        if let held { claims.release(held.sessionID, on: held.coordinator) }
        if let sessionID { claims.claim(sessionID, on: coordinator) }
        held = sessionID.map { ($0, coordinator) }
    }

    var sessionID: String? { held?.sessionID }

    /// A screen released without disappearing still lets its session go.
    isolated deinit {
        if let held { CallScreenClaims.shared.release(held.sessionID, on: held.coordinator) }
    }
}

// MARK: - A component's own presentation

/// Where a component shows the call it started — the call buttons' default, the call log's
/// call-back and the meeting bubble's Join — when `CometChatCallPresenter` is not started:
/// full screen, from the responder chain's controller, as the media viewers present
/// (`MediaViewerPresenter.present(_:from:)`). With the presenter started the component presents
/// nothing and the presenter shows the call, so a call never gets two screens.
@MainActor
enum CallScreenPresentation {

    /// Whether the presentations animate. Tests turn it off: a test host has no window scene, so
    /// an animated transition never finishes.
    static var animated = true

    /// Presents the screen `make` builds from `responder`'s controller, unless a presenter is
    /// installed. Returns whether it did. The screen is built only when it will be shown: one
    /// built and dropped would withdraw the call it was handed as it went.
    @discardableResult
    static func present(from responder: UIResponder, coordinator: CallCoordinator,
                        _ make: () -> UIViewController) -> Bool {
        guard !coordinator.presenterInstalled,
              let host = MediaViewerPresenter.presenter(for: responder) else { return false }
        let screen = make()
        screen.modalPresentationStyle = .fullScreen
        // A Kit call screen still up for the call this one replaces goes first: presented over
        // it, the new screen would come down with it when it dismisses itself.
        if isCallScreen(host), let below = host.presentingViewController {
            host.dismiss(animated: false) { below.present(screen, animated: animated) }
            return true
        }
        host.present(screen, animated: animated)
        return true
    }

    static func isCallScreen(_ controller: UIViewController) -> Bool {
        controller is CometChatOutgoingCall || controller is CometChatOngoingCall
    }
}

// MARK: - Errors

extension CometChatError {
    /// The `NSError` the UIKit call components report — the code as its domain, as the
    /// toolkit's delegates do.
    var callNSError: NSError {
        NSError(domain: code, code: 0, userInfo: [NSLocalizedDescriptionKey: message])
    }
}
