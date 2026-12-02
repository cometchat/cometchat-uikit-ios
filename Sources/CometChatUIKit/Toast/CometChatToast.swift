import UIKit
import CometChatCore

// v5's toast (v5 `Components/Shared/Views/Toast/CometChatToast.swift`,
// `CometChatToastStyle.swift`) — the same API and look — timed as Android's
// `Toast.LENGTH_SHORT`. The SwiftUI toolkit's twin is `.cometChatToast(_:)` in CometChatUI;
// both take their duration from `CometChatToastMessage`.

/// The toast's look. v5's `CometChatToastStyle`, same properties, same defaults.
public struct CometChatToastStyle {

    public var textFont: UIFont = UIFontMetrics(forTextStyle: .subheadline).scaledFont(for: .systemFont(ofSize: 14))
    /// Fixed light-on-dark: the pill keeps the same contrast in both appearances, so
    /// these do not follow the light / dark theme colours.
    public var textColor: UIColor = .white
    public var backgroundColor: UIColor = CometChatToastStyle.toastBackground
    public var cornerRadius: CGFloat = 8
    public var horizontalPadding: CGFloat = 16
    public var verticalPadding: CGFloat = 8

    /// v5's Shadow-lg, collapsed to its most visible pass (one shadow per layer).
    public var shadowColor: UIColor = CometChatToastStyle.toastBackground
    public var shadowOpacity: Float = 0.04
    public var shadowOffset: CGSize = .init(width: 0, height: 4)
    public var shadowRadius: CGFloat = 6

    public init() {}

    /// v5's `CometChatTheme.toastBackground`, #0A0D12 in both appearances.
    static let toastBackground = UIColor(red: 10 / 255, green: 13 / 255, blue: 18 / 255, alpha: 1)
}

/// A transient, non-blocking confirmation — Android's `Toast`. Unlike an alert it carries
/// no title and no action, so it must never report something the user has to act on.
///
/// ```swift
/// CometChatToast.show(message: CometChatStrings.downloading, on: self)
/// ```
@MainActor
public final class CometChatToast: UIView {

    /// The style `show(message:on:)` uses when none is passed.
    public static var style = CometChatToastStyle()

    /// Only one toast is on screen at a time — a burst of calls would otherwise stack
    /// pills over the composer.
    package private(set) static weak var visibleToast: CometChatToast?

    /// How a toast is announced. Tests replace it.
    package static var announce: (String) -> Void = { message in
        UIAccessibility.post(notification: .announcement, argument: message)
    }

    package let label: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.numberOfLines = 0
        label.textAlignment = .center
        label.adjustsFontForContentSizeCategory = true
        return label
    }()

    private var dismissWork: Task<Void, Never>?

    package init(message: String, style: CometChatToastStyle) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        // Decoration over the list: taking touches would block the composer beneath.
        isUserInteractionEnabled = false
        backgroundColor = style.backgroundColor
        layer.cornerRadius = style.cornerRadius
        layer.cornerCurve = .continuous

        layer.shadowColor = style.shadowColor.cgColor
        layer.shadowOpacity = style.shadowOpacity
        layer.shadowOffset = style.shadowOffset
        layer.shadowRadius = style.shadowRadius

        label.text = message
        label.font = style.textFont
        label.textColor = style.textColor
        addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: topAnchor, constant: style.verticalPadding),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -style.verticalPadding),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: style.horizontalPadding),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -style.horizontalPadding),
        ])

        isAccessibilityElement = true
        accessibilityLabel = message
        accessibilityIdentifier = "cometchat.toast"
    }

    package required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Shows `message` over `controller`'s view, above the keyboard and the composer, then
    /// fades it out after `duration` seconds. Replaces any toast already showing; an empty
    /// message shows nothing.
    ///
    /// - Parameters:
    ///   - duration: Android's `Toast.LENGTH_SHORT`, 2 s, unless given.
    public static func show(message: String,
                            on controller: UIViewController?,
                            duration: TimeInterval = CometChatToastMessage.lengthShort,
                            style: CometChatToastStyle = CometChatToast.style) {
        guard !message.isEmpty, let host = controller?.view else { return }

        visibleToast?.dismiss()

        let toast = CometChatToast(message: message, style: style)
        toast.alpha = 0
        host.addSubview(toast)
        visibleToast = toast

        NSLayoutConstraint.activate([
            toast.centerXAnchor.constraint(equalTo: host.centerXAnchor),
            // Above the composer, which is pinned to the keyboard layout guide — and above the
            // safe area's bottom on a list, whose guide ignores it (ListBase): the higher wins.
            toast.bottomAnchor.constraint(lessThanOrEqualTo: host.safeAreaLayoutGuide.bottomAnchor, constant: -16),
            toast.bottomAnchor.constraint(lessThanOrEqualTo: host.keyboardLayoutGuide.topAnchor, constant: -16),
            toast.bottomAnchor.constraint(equalTo: host.keyboardLayoutGuide.topAnchor, constant: -16)
                .withPriority(.defaultHigh),
            toast.leadingAnchor.constraint(greaterThanOrEqualTo: host.leadingAnchor, constant: 16),
            toast.trailingAnchor.constraint(lessThanOrEqualTo: host.trailingAnchor, constant: -16),
            // The design's hug width; the insets above win on narrow screens.
            toast.widthAnchor.constraint(lessThanOrEqualToConstant: 256),
        ])

        UIView.animate(withDuration: 0.25) { toast.alpha = 1 }
        announce(message)

        toast.dismissWork = Task { [weak toast] in
            try? await Task.sleep(for: .seconds(duration))
            guard !Task.isCancelled else { return }
            toast?.dismiss()
        }
    }

    /// `CometChatToastMessage`, the value both toolkits share.
    public static func show(_ message: CometChatToastMessage, on controller: UIViewController?,
                            style: CometChatToastStyle = CometChatToast.style) {
        show(message: message.text, on: controller, duration: message.duration, style: style)
    }

    private func dismiss() {
        dismissWork?.cancel()
        dismissWork = nil
        if Self.visibleToast === self { Self.visibleToast = nil }
        UIView.animate(withDuration: 0.25, animations: { self.alpha = 0 }) { _ in
            self.removeFromSuperview()
        }
    }
}
