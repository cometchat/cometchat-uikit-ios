import SwiftUI
import UIKit
import ObjectiveC

// The link dialog and the link popup, as iOS v5 shows them
// (`CometChatCompactMessageComposer.swift:2676-2831, 2945-2983`, origin/master-v5), presented
// from the composer's host (appearance spec §4.16). The popup is the system
// `UIAlertController` (plan Q1). The Add / Edit Link dialog is the Kit's `ComposerLinkDialog`
// drawn as that alert (plan Q4): iOS 26's alert with text fields aborts the app when the text
// size changes under an editing field. A SwiftUI `.alert` could not disable Save while the
// link is blank, so the composer presents the controllers itself. Neither takes Kit styling:
// Compose's `linkDialog…` style properties are removed (spec §5), reversing android-bugs D-25.
//
// Behaviour is Compose's, unchanged (`CometChatLinkEditDialog.kt`, `CometChatLinkPopupDialog.kt`):
// Save is enabled while the link is not blank, prefixes `https://` unless the link starts
// with `http://` or `https://` (case-sensitively), and a blank text becomes the final link;
// neither field is trimmed (#69). The add / edit alert never offers Remove (#68). The
// popup offers Edit and Remove; its Cancel, and a tap outside either alert, are the
// dismissal Compose's `Dialog(onDismissRequest:)` gives. A tap on the popup's URL opens it
// through the environment's `openURL`, as Compose's clickable URL text does
// (`CometChatLinkPopupDialog.kt:78-86`: the link as stored, the popup left up, a URL that
// cannot be opened swallowed). Titles, placeholders and buttons are Android's strings.

/// Which link alert the composer shows — from its link editor's state (MC:551-561).
enum ComposerLinkAlertRequest: Equatable {
    /// Add Link, or Edit Link in edit mode: the text and the link, prefilled.
    case edit(text: String, url: String, isEditMode: Bool)
    /// The existing link at the caret: its URL, then Edit, Remove, Cancel.
    case popup(url: String)

    init?(_ editor: ComposerLinkEditorState) {
        if editor.showLinkPopup {
            self = .popup(url: editor.initialUrl)
        } else if editor.showLinkDialog {
            self = .edit(text: editor.initialText, url: editor.initialUrl, isEditMode: editor.isEditMode)
        } else {
            return nil
        }
    }
}

/// The two alerts, built as v5 builds them, with Compose's rules.
@MainActor
enum ComposerLinkAlerts {

    /// Kotlin's `isNotBlank()`.
    nonisolated static func canSave(url: String) -> Bool {
        !url.allSatisfy { $0.isWhitespace }
    }

    /// What Save applies, or `nil` when the link is blank (`CometChatLinkEditDialog.kt:231-238`).
    nonisolated static func applied(text: String, url: String) -> (text: String, url: String)? {
        guard canSave(url: url) else { return nil }
        let finalUrl = url.hasPrefix("http://") || url.hasPrefix("https://") ? url : "https://\(url)"
        let finalText = text.allSatisfy { $0.isWhitespace } ? finalUrl : text
        return (finalText, finalUrl)
    }

    /// The Add / Edit Link dialog (spec 16.1): the text field (sentence caps, a clear
    /// button), the link field (URL keyboard, no capitalisation or correction, a clear
    /// button), Cancel and Save — Save disabled while the link is blank.
    static func editAlert(text: String, url: String, isEditMode: Bool,
                          onSave: @escaping (_ text: String, _ url: String) -> Void,
                          onCancel: @escaping () -> Void) -> ComposerLinkDialog {
        let alert = ComposerLinkDialog(
            title: isEditMode ? CometChatStrings.composerEditLink : CometChatStrings.composerAddLink)
        alert.cardView.accessibilityIdentifier = "cometchat.composer.linkDialog"
        alert.addTextField { field in
            field.placeholder = CometChatStrings.composerLinkText
            field.text = text
            field.autocapitalizationType = .sentences
            field.clearButtonMode = .whileEditing
            field.accessibilityIdentifier = "cometchat.composer.linkDialog.text"
        }
        alert.addTextField { field in
            field.placeholder = CometChatStrings.composerLink
            field.text = url
            field.keyboardType = .URL
            field.autocapitalizationType = .none
            field.autocorrectionType = .no
            field.clearButtonMode = .whileEditing
            field.accessibilityIdentifier = "cometchat.composer.linkDialog.url"
        }
        alert.addAction(ComposerLinkDialogAction(title: CometChatStrings.cancel, style: .cancel) { onCancel() })
        let save = ComposerLinkDialogAction(title: CometChatStrings.composerSave, style: .default) { [weak alert] in
            let fields = alert?.textFields ?? []
            let text = fields.first?.text ?? ""
            let url = fields.count > 1 ? fields[1].text ?? "" : ""
            if let result = applied(text: text, url: url) { onSave(result.text, result.url) } else { onCancel() }
        }
        alert.addAction(save)
        alert.preferredAction = save
        for field in alert.textFields ?? [] {
            field.addAction(UIAction { [weak alert] _ in
                if let alert { updateSaveEnabled(alert) }
            }, for: .editingChanged)
        }
        updateSaveEnabled(alert)
        return alert
    }

    /// Save follows the link field (`CometChatLinkEditDialog.kt:229-241`).
    static func updateSaveEnabled(_ alert: ComposerLinkDialog) {
        let fields = alert.textFields ?? []
        let url = fields.count > 1 ? fields[1].text ?? "" : ""
        alert.actions.first { $0.style == .default }?.isEnabled = canSave(url: url)
    }

    /// The existing-link alert (spec 16.2): titled Link, the URL as the message in system
    /// 13 pt `linkColor`, then Edit, Remove (destructive) and Cancel.
    static func popupAlert(url: String, linkColor: UIColor,
                           onEdit: @escaping () -> Void, onRemove: @escaping () -> Void,
                           onCancel: @escaping () -> Void) -> UIAlertController {
        let alert = UIAlertController(title: CometChatStrings.composerLink, message: url, preferredStyle: .alert)
        alert.view.accessibilityIdentifier = "cometchat.composer.linkPopup"
        // v5 sets the URL as an attributed message (CCMC:2951-2956) — a private key, so
        // guarded: without it the plain message stays.
        let message = NSAttributedString(string: url, attributes: [
            .font: UIFontMetrics.default.scaledFont(for: UIFont.systemFont(ofSize: 13)), .foregroundColor: linkColor])
        // Only where KVC would find a setter or the ivar, so a future UIKit cannot throw.
        let settable = ["setAttributedMessage:", "_setAttributedMessage:"]
            .contains { alert.responds(to: NSSelectorFromString($0)) }
            || class_getInstanceVariable(UIAlertController.self, "_attributedMessage") != nil
        if settable { alert.setValue(message, forKey: "attributedMessage") }
        alert.addAction(UIAlertAction(title: CometChatStrings.composerEdit, style: .default) { _ in onEdit() })
        alert.addAction(UIAlertAction(title: CometChatStrings.composerRemove, style: .destructive) { _ in onRemove() })
        alert.addAction(UIAlertAction(title: CometChatStrings.cancel, style: .cancel) { _ in onCancel() })
        return alert
    }

    /// The popup's URL tap, once the alert is on screen (its message label exists only then):
    /// a tap on the label showing `url` calls `open`. The alert stays up, as Compose's
    /// dialog does. Returns the recogniser, or `nil` when the alert shows no such label.
    @discardableResult
    static func installURLTap(on alert: UIAlertController, url: String,
                              open: @escaping (String) -> Void) -> ComposerURLTap? {
        guard label(showing: url, in: alert.view) != nil else { return nil }
        let tap = ComposerURLTap(alert: alert, url: url, open: open)
        alert.view.addGestureRecognizer(tap)
        return tap
    }

    /// The label drawing `text` inside `view`, depth first.
    static func label(showing text: String, in view: UIView) -> UILabel? {
        if let label = view as? UILabel, label.text == text || label.attributedText?.string == text { return label }
        for sub in view.subviews { if let found = label(showing: text, in: sub) { return found } }
        return nil
    }
}

/// A tap on the link popup's URL (spec §4.16; Compose `CometChatLinkPopupDialog.kt:78-86`).
/// Leaves the touch to the alert's own views.
@MainActor
final class ComposerURLTap: UITapGestureRecognizer {
    private weak var alert: UIAlertController?
    private let url: String
    private let open: (String) -> Void

    init(alert: UIAlertController, url: String, open: @escaping (String) -> Void) {
        self.alert = alert
        self.url = url
        self.open = open
        super.init(target: nil, action: nil)
        addTarget(self, action: #selector(fire))
        cancelsTouchesInView = false
    }

    @objc private func fire() { handle(at: location(in: alert?.view)) }

    /// Opens the link when `point` (in the alert's view) falls on the URL's label.
    /// Returns whether it did.
    @discardableResult
    func handle(at point: CGPoint) -> Bool {
        guard let view = alert?.view, let label = ComposerLinkAlerts.label(showing: url, in: view),
              label.bounds.contains(label.convert(point, from: view)) else { return false }
        open(url)
        return true
    }
}

/// Presents the composer's link alert from the view controller that hosts it, and takes it
/// down when the composer's state no longer asks for it. A zero-size anchor in the one view
/// tree (plan D2): it draws nothing and takes no touches.
struct ComposerLinkAlertPresenter: UIViewRepresentable {
    let request: ComposerLinkAlertRequest?
    let linkColor: UIColor
    let onSave: (_ text: String, _ url: String) -> Void
    let onEdit: () -> Void
    let onRemove: () -> Void
    let onCancel: () -> Void
    /// A tap on the popup's URL (Compose's `uriHandler.openUri`).
    var onOpenURL: (String) -> Void = { _ in }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> Anchor {
        let anchor = Anchor()
        anchor.isUserInteractionEnabled = false
        anchor.isAccessibilityElement = false
        anchor.onWindow = { [weak coordinator = context.coordinator] in coordinator?.sync() }
        context.coordinator.anchor = anchor
        return anchor
    }

    func updateUIView(_ anchor: Anchor, context: Context) {
        context.coordinator.parent = self
        context.coordinator.anchor = anchor
        context.coordinator.sync()
    }

    static func dismantleUIView(_ anchor: Anchor, coordinator: Coordinator) {
        anchor.onWindow = nil
        coordinator.takeDown()
    }

    /// Reports when it joins a window — the earliest it can present from.
    final class Anchor: UIView {
        var onWindow: (() -> Void)?
        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil { onWindow?() }
        }
    }

    @MainActor
    final class Coordinator: NSObject {
        var parent: ComposerLinkAlertPresenter
        weak var anchor: UIView?
        /// The dialog or alert this presenter put up, and what it shows.
        private(set) weak var alert: UIViewController?
        private(set) var shown: ComposerLinkAlertRequest?
        /// The popup's URL tap, while the popup is up.
        private(set) var urlTap: ComposerURLTap?
        private var retryScheduled = false
        private var retries = 0
        /// Whether presenting and taking down animate — off in unit tests, whose host never
        /// finishes a transition.
        var animated = true

        init(parent: ComposerLinkAlertPresenter) { self.parent = parent }

        /// Makes the screen match `parent.request`.
        func sync() {
            let want = parent.request
            if alert != nil, want == shown { retries = 0; return }
            if let alert {
                // The state moved on without the alert (or to another one): take it down —
                // once it has finished arriving; UIKit ignores a dismissal mid-transition.
                if alert.isBeingPresented || alert.isBeingDismissed {
                    retry()
                    return
                }
                shown = nil
                self.alert = nil
                if alert.presentingViewController != nil {
                    alert.dismiss(animated: false) { [weak self] in self?.sync() }
                    return
                }
            }
            shown = nil
            guard let want else { return }
            guard let anchor, let window = anchor.window, let host = Self.presenter(from: anchor) else { return }
            if host.isBeingPresented || host.isBeingDismissed || host.presentedViewController != nil {
                retry()
                return
            }
            // Compose's dialog takes the focus from the input (the old card did the same).
            window.endEditing(true)
            let built = build(want)
            alert = built
            shown = want
            retries = 0
            // The message label exists once the alert's view loads — as `present` begins, before
            // the transition (which never ends in a unit-test host) — and again at the end.
            defer { installURLTap(built, want) }
            host.present(built, animated: animated) { [weak self, weak built] in
                guard let self, let built else { return }
                self.installURLTap(built, want)
                self.installOutsideTap(built)
            }
        }

        /// v5's tap-outside dismissal (CCMC:2835-2858), on the popup's dimming view. The
        /// dialog has its own (`ComposerLinkDialog.onTapOutside`, set in `build`).
        private func installOutsideTap(_ alert: UIViewController) {
            guard alert is UIAlertController, let dim = alert.view.superview else { return }
            let tap = UITapGestureRecognizer(target: self, action: #selector(self.tappedOutside(_:)))
            tap.cancelsTouchesInView = false
            dim.isUserInteractionEnabled = true
            dim.addGestureRecognizer(tap)
        }

        /// The popup's URL tap, once per alert.
        private func installURLTap(_ alert: UIViewController, _ request: ComposerLinkAlertRequest) {
            guard case let .popup(url) = request, let alert = alert as? UIAlertController,
                  urlTap == nil || urlTap?.view !== alert.view else { return }
            urlTap = ComposerLinkAlerts.installURLTap(on: alert, url: url) { [weak self] url in
                self?.parent.onOpenURL(url)
            }
        }

        /// The composer left the screen: take its alert with it.
        func takeDown() {
            guard let alert else { return }
            self.alert = nil
            shown = nil
            if alert.presentingViewController != nil { alert.dismiss(animated: false) }
        }

        private func build(_ request: ComposerLinkAlertRequest) -> UIViewController {
            switch request {
            case let .edit(text, url, isEditMode):
                let dialog = ComposerLinkAlerts.editAlert(
                    text: text, url: url, isEditMode: isEditMode,
                    onSave: { [weak self] text, url in self?.finish { $0.onSave(text, url) } },
                    onCancel: { [weak self] in self?.finish { $0.onCancel() } })
                // A tap outside: the dialog goes, as Cancel (MC:1993).
                dialog.onTapOutside = { [weak self] in self?.finish { $0.onCancel() } }
                return dialog
            case let .popup(url):
                return ComposerLinkAlerts.popupAlert(
                    url: url, linkColor: parent.linkColor,
                    onEdit: { [weak self] in self?.finish { $0.onEdit() } },
                    onRemove: { [weak self] in self?.finish { $0.onRemove() } },
                    onCancel: { [weak self] in self?.finish { $0.onCancel() } })
            }
        }

        /// An action ran — the alert is already going: forget it, then report.
        private func finish(_ report: (ComposerLinkAlertPresenter) -> Void) {
            alert = nil
            shown = nil
            report(parent)
        }

        @objc private func tappedOutside(_ gesture: UITapGestureRecognizer) {
            guard let alert, !alert.view.bounds.contains(gesture.location(in: alert.view)) else { return }
            alert.dismiss(animated: animated) { [weak self] in self?.finish { $0.onCancel() } }
        }

        /// Tries again shortly — a transition is under way. Bounded, so a transition that
        /// never ends cannot keep a timer alive; the next update tries again.
        private func retry() {
            guard !retryScheduled, retries < 50 else { return }
            retries += 1
            retryScheduled = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
                self?.retryScheduled = false
                self?.sync()
            }
        }

        /// The topmost view controller above the one hosting `view`.
        static func presenter(from view: UIView) -> UIViewController? {
            var responder: UIResponder? = view
            while let r = responder, !(r is UIViewController) { responder = r.next }
            var top = (responder as? UIViewController) ?? view.window?.rootViewController
            while let presented = top?.presentedViewController, !presented.isBeingDismissed { top = presented }
            return top
        }
    }
}
