import UIKit
import CometChatCore

// The UIKit viewers' chrome in v5's look (imageviewer.md §6; V5M = v5
// `Components/Shared/Views/Gallery Bubble/CometChatMediaViewer.swift`): the bar, the
// no-preview page and the spinner. Hard-coded, as Kotlin's layout and v5's viewer —
// the UIKit toolkit has no viewer style (§6.1, L63). v5's alphas are the palette's
// `mediaViewer…` constants (appearance spec §1.3); its literal font sizes are scaled on
// the spec §2 curve — `UIFontMetrics.default`, uncapped.

/// A v5 literal font — "18 semibold", "12 medium" — scaled on the spec §2 curve, uncapped.
/// Labels set `adjustsFontForContentSizeCategory` so it follows the size as it changes.
func mediaViewerFont(_ size: CGFloat, _ weight: UIFont.Weight) -> UIFont {
    UIFontMetrics.default.scaledFont(for: .systemFont(ofSize: size, weight: weight))
}

/// A spec §1.3 constant. The viewers' are the same in both modes and not themeable.
@MainActor
func mediaViewerConstant(_ constant: CometChatPalette.Constant) -> UIColor {
    CometChatUIKitTheme.shared.composerConstant(constant)
}

/// The bar: an opaque black strip from the top edge through a 44 pt bar below the safe
/// area, with a white 15 % hairline under it (V5M:109-156). ✕ at leading 16; download
/// then share at trailing 16, spacing 12 — Android's order (KIA layout), v5's metrics.
/// The strip is Liquid Glass where `GlassRendering` says so — the glass path, iOS 26,
/// Reduce Transparency off — as the SwiftUI bar and the list's chrome (plan.md D7).
@MainActor
package final class MediaViewerBarView: UIView {

    static let barHeight: CGFloat = 44

    package let closeButton = UIButton(type: .system)
    package let downloadButton = UIButton(type: .system)
    package let shareButton = UIButton(type: .system)
    /// The 44 pt row under the safe area.
    package let row = UIView()
    private let separator = UIView()
    /// The glass under the row, while the strip is material.
    package private(set) var glassView: UIVisualEffectView?

    /// Whether the strip may be glass — the theme's render path; `GlassRendering` still
    /// decides per device. The viewers set their theme's before the view loads.
    package var renderPath: RenderPath = CometChatUIKitTheme.shared.renderPath {
        didSet { if renderPath != oldValue { applyChrome() } }
    }

    override package init(frame: CGRect) {
        super.init(frame: frame)
        translatesAutoresizingMaskIntoConstraints = false
        tintColor = .white

        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)

        separator.backgroundColor = mediaViewerConstant(.mediaViewerSeparator)   // V5M:125
        separator.translatesAutoresizingMaskIntoConstraints = false
        addSubview(separator)

        closeButton.setImage(UIImage(systemName: "xmark"), for: .normal)
        closeButton.accessibilityLabel = CometChatStrings.backAccessibility
        closeButton.accessibilityIdentifier = "mediaViewer.back"

        // v5's `FileDownloadControl` glyph: 20 pt in a 28 pt control.
        downloadButton.setImage(UIImage(systemName: "arrow.down.to.line",
                                        withConfiguration: UIImage.SymbolConfiguration(pointSize: 20)),
                                for: .normal)
        // Kotlin's content descriptions (`cometchat_activity_image_viewer.xml:45`, `:55`).
        downloadButton.accessibilityLabel = CometChatStrings.download
        downloadButton.accessibilityIdentifier = "mediaViewer.download"

        shareButton.setImage(UIImage(systemName: "square.and.arrow.up"), for: .normal)
        shareButton.accessibilityLabel = CometChatStrings.share
        shareButton.accessibilityIdentifier = "mediaViewer.share"

        for b in [closeButton, downloadButton, shareButton] {
            b.tintColor = .white
            b.translatesAutoresizingMaskIntoConstraints = false
        }
        row.addSubview(closeButton)

        let actions = UIStackView(arrangedSubviews: [downloadButton, shareButton])
        actions.axis = .horizontal
        actions.alignment = .center
        actions.spacing = 12
        actions.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(actions)

        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor),
            row.trailingAnchor.constraint(equalTo: trailingAnchor),
            row.bottomAnchor.constraint(equalTo: bottomAnchor),
            row.heightAnchor.constraint(equalToConstant: Self.barHeight),

            separator.leadingAnchor.constraint(equalTo: leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: trailingAnchor),
            separator.bottomAnchor.constraint(equalTo: bottomAnchor),
            separator.heightAnchor.constraint(equalToConstant: 1 / max(UITraitCollection.current.displayScale, 1)),

            closeButton.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
            closeButton.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            closeButton.widthAnchor.constraint(equalToConstant: 32),
            closeButton.heightAnchor.constraint(equalToConstant: 32),

            actions.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
            actions.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            downloadButton.widthAnchor.constraint(equalToConstant: 28),
            downloadButton.heightAnchor.constraint(equalToConstant: 28),
            shareButton.widthAnchor.constraint(equalToConstant: 32),
            shareButton.heightAnchor.constraint(equalToConstant: 32),
        ])

        applyChrome()
        NotificationCenter.default.addObserver(self, selector: #selector(reduceTransparencyChanged),
                                               name: UIAccessibility.reduceTransparencyStatusDidChangeNotification,
                                               object: nil)
    }

    package required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Whether the strip is Liquid Glass right now.
    package var chromeIsMaterial: Bool { glassView != nil }

    /// The strip: glass where Core's one rule says so, v5's opaque black everywhere else —
    /// the fallback path, Reduce Transparency and iOS 18–25 (V5M:113).
    package func applyChrome(reduceTransparency: Bool = UIAccessibility.isReduceTransparencyEnabled) {
        let material = GlassRendering.isMaterial(renderPath: renderPath, reduceTransparency: reduceTransparency)
        glassView?.removeFromSuperview()
        glassView = nil
        if material, #available(iOS 26.0, *) {
            backgroundColor = .clear
            let glass = UIVisualEffectView(effect: UIGlassEffect())
            glass.translatesAutoresizingMaskIntoConstraints = false
            insertSubview(glass, at: 0)
            NSLayoutConstraint.activate([
                glass.leadingAnchor.constraint(equalTo: leadingAnchor),
                glass.trailingAnchor.constraint(equalTo: trailingAnchor),
                glass.topAnchor.constraint(equalTo: topAnchor),
                glass.bottomAnchor.constraint(equalTo: bottomAnchor),
            ])
            glassView = glass
        } else {
            backgroundColor = .black
        }
    }

    @objc private func reduceTransparencyChanged() { applyChrome() }

    /// Pins the strip to the top of `host`, its row under the safe area.
    func install(in host: UIView) {
        host.addSubview(self)
        NSLayoutConstraint.activate([
            topAnchor.constraint(equalTo: host.topAnchor),
            leadingAnchor.constraint(equalTo: host.leadingAnchor),
            trailingAnchor.constraint(equalTo: host.trailingAnchor),
            row.topAnchor.constraint(equalTo: host.safeAreaLayoutGuide.topAnchor),
        ])
    }

    /// Whether the bar is slid away.
    package private(set) var isSlidAway = false

    /// Kotlin's `hideToolbar` / `showToolbar` (KIA:187-197): translate by the bar's
    /// height with an accelerate-decelerate curve. The media stays where it was.
    func setSlidAway(_ away: Bool, animated: Bool = true) {
        guard away != isSlidAway else { return }
        isSlidAway = away
        let change = { self.transform = away ? CGAffineTransform(translationX: 0, y: -self.bounds.height) : .identity }
        if animated {
            // `ViewPropertyAnimator`'s default duration, 300 ms.
            UIView.animate(withDuration: 0.3, delay: 0, options: [.curveEaseInOut, .beginFromCurrentState],
                           animations: change)
        } else {
            change()
        }
    }
}

/// "No preview available" — v5's page (V5M:412-485): a 96 pt circle in white 12 % with
/// v5's `unsupported` glyph (`cc-unsupported`) at 40 pt, the title, the subtitle and a Download button in the theme's
/// primary colour, in its dark appearance: the viewers force dark (L62, ENG-57717).
@MainActor
package final class MediaViewerNoPreviewView: UIView {

    package let titleLabel = UILabel()
    package let subtitleLabel = UILabel()
    package let downloadButton = UIButton(type: .system)
    /// v5's `unsupported`, original colours, aspect-fit in 40 × 40 (V5M:418-421, 455-456).
    package let glyphView = UIImageView(image: CometChatAsset.unsupported.uiImage)
    private let onDownload: () -> Void

    init(theme: CometChatUIKitTheme, onDownload: @escaping () -> Void) {
        self.onDownload = onDownload
        super.init(frame: .zero)
        backgroundColor = .clear

        let circle = UIView()
        circle.translatesAutoresizingMaskIntoConstraints = false
        circle.backgroundColor = mediaViewerConstant(.mediaViewerNoPreviewCircle)   // V5M:415
        circle.layer.cornerRadius = 48
        circle.isAccessibilityElement = false
        circle.accessibilityElementsHidden = true      // `cometchat_item_no_preview.xml:39`

        let glyph = glyphView
        glyph.translatesAutoresizingMaskIntoConstraints = false
        glyph.contentMode = .scaleAspectFit
        circle.addSubview(glyph)

        titleLabel.text = CometChatStrings.noPreviewAvailable
        titleLabel.textColor = .white
        titleLabel.font = mediaViewerFont(18, .semibold)                            // V5M:426
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 0

        subtitleLabel.text = CometChatStrings.noPreviewSubtitle
        subtitleLabel.textColor = mediaViewerConstant(.mediaViewerNoPreviewSubtitle)   // V5M:432
        subtitleLabel.font = mediaViewerFont(15, .regular)                          // V5M:433
        subtitleLabel.adjustsFontForContentSizeCategory = true
        subtitleLabel.textAlignment = .center
        subtitleLabel.numberOfLines = 0

        var config = UIButton.Configuration.filled()
        config.baseBackgroundColor = theme.primary        // dynamic colours resolve per appearance
        config.baseForegroundColor = .white
        config.background.cornerRadius = 12               // v5 `Radius.r3`
        config.cornerStyle = .fixed
        config.image = UIImage(systemName: "arrow.down.to.line",
                               withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold))
        config.imagePadding = 6
        config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 24, bottom: 0, trailing: 24)
        var title = AttributedString(CometChatStrings.download)
        title.font = mediaViewerFont(16, .semibold)                                 // V5M:481
        config.attributedTitle = title
        downloadButton.configuration = config
        downloadButton.translatesAutoresizingMaskIntoConstraints = false
        downloadButton.accessibilityLabel = CometChatStrings.download
        downloadButton.accessibilityIdentifier = "mediaViewer.noPreview.download"
        downloadButton.addTarget(self, action: #selector(tapDownload), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [circle, titleLabel, subtitleLabel, downloadButton])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 12
        stack.setCustomSpacing(20, after: circle)
        stack.setCustomSpacing(24, after: subtitleLabel)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            circle.widthAnchor.constraint(equalToConstant: 96),
            circle.heightAnchor.constraint(equalToConstant: 96),
            glyph.centerXAnchor.constraint(equalTo: circle.centerXAnchor),
            glyph.centerYAnchor.constraint(equalTo: circle.centerYAnchor),
            glyph.widthAnchor.constraint(equalToConstant: 40),
            glyph.heightAnchor.constraint(equalToConstant: 40),

            downloadButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 48),
            downloadButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 220),

            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            stack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 32),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -32),
        ])
    }

    package required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// The Download button's fill, as drawn.
    package var downloadBackgroundColor: UIColor? { downloadButton.configuration?.baseBackgroundColor }

    @objc private func tapDownload() { onDownload() }
}

/// v5's large white spinner (V5M:378-384).
@MainActor
func makeMediaViewerSpinner() -> UIActivityIndicatorView {
    let spinner = UIActivityIndicatorView(style: .large)
    spinner.color = .white
    spinner.hidesWhenStopped = true
    spinner.translatesAutoresizingMaskIntoConstraints = false
    spinner.accessibilityIdentifier = "mediaViewer.spinner"
    return spinner
}

// MARK: - Seams

/// Loads a page's image. The viewer uses the Kit's shared loader, which also reads a
/// composer's staged `file://` copy (imageviewer.md §3.4); tests supply their own.
package protocol MediaViewerImageLoading: Sendable {
    func image(for url: URL) async -> UIImage?
}

extension CometChatImageLoader: MediaViewerImageLoading {}

// MARK: - Presentation

/// `present(_:animated:)` from the responder chain (imageviewer.md §5.4), as Android's
/// `startActivity` from a view's context.
package enum MediaViewerPresenter {

    /// The controller `responder` belongs to, then the top of its presentation stack.
    @MainActor package static func presenter(for responder: UIResponder) -> UIViewController? {
        var next: UIResponder? = responder
        while let r = next, !(r is UIViewController) { next = r.next }
        guard var top = next as? UIViewController else { return nil }
        while let presented = top.presentedViewController, !presented.isBeingDismissed { top = presented }
        return top
    }

    /// Presents `viewer` from `responder`'s controller. Returns whether it did.
    @discardableResult
    @MainActor package static func present(_ viewer: UIViewController, from responder: UIResponder,
                                           animated: Bool = true) -> Bool {
        guard let host = presenter(for: responder) else { return false }
        host.present(viewer, animated: animated)
        return true
    }
}
