import SwiftUI
import UIKit

// Media loading — the L1 half (master §4.2).
//
// L1 declares the protocol and renders placeholder / loading / loaded / failed.
// It NEVER fetches, caches, or knows what a network is. L2 supplies the concrete
// cached loader, and it is injectable so integrators can substitute Kingfisher,
// Nuke or their own — matching Android, whose screenshot tests swap Coil's
// ImageLoader wholesale.

public enum ImageState: Equatable, Sendable {
    case none                 // no URL to load
    case loading
    case loaded(Image)
    case failed
}

public protocol ImageSource: Sendable {
    /// L1 asks; whether this hits a network, a cache or a bundle is entirely the
    /// implementation's business.
    func image(for url: URL) async -> Image?
}

/// Default. Renders initials everywhere, which is the correct behaviour for a
/// Kit with no loader configured — not a crash and not a blank.
public struct NoImageSource: ImageSource {
    public init() {}
    public func image(for url: URL) async -> Image? { nil }
}

extension EnvironmentValues {
    @Entry public var cometChatImageSource: any ImageSource = NoImageSource()
}

extension View {
    public func cometChatImageSource(_ source: any ImageSource) -> some View {
        environment(\.cometChatImageSource, source)
    }
}

// MARK: - Animated images (ENG-57503)
//
// SwiftUI's `Image` draws one frame of an animated `UIImage`, and `ImageSource` answers an `Image`,
// so a GIF in an image or sticker bubble, or in the viewer, drew as a still. A source that can also
// answer a `UIImage` with every frame conforms to `AnimatedImageSource` (the Kit's shared source
// does); those surfaces then show the frames in a `UIImageView`, which plays them. Any other source
// — an integrator's, the fixtures — draws exactly as before.

/// A source that can also answer an image with every frame of an animated GIF.
package protocol AnimatedImageSource: ImageSource {
    /// The image at `url` — with every frame when it is an animated GIF — or `nil` when it cannot load.
    func animatableImage(for url: URL) async -> UIImage?
}

/// A loaded image: the still to draw, and its frames when it animates.
package struct LoadedImage: Equatable {
    /// What a still surface draws — an animated image's first frame.
    package let still: Image
    /// The image with its frames, when it has more than one.
    package let animated: UIImage?

    package init(still: Image, animated: UIImage? = nil) {
        self.still = still; self.animated = animated
    }

    package init(_ image: UIImage) {
        let frames = image.images ?? []
        still = Image(uiImage: frames.first ?? image)
        animated = frames.count > 1 ? image : nil
    }
}

extension ImageSource {
    /// The image at `url`, with its frames when this source has them and it animates.
    package func loadedImage(for url: URL) async -> LoadedImage? {
        if let animating = self as? any AnimatedImageSource {
            return await animating.animatableImage(for: url).map(LoadedImage.init)
        }
        return await image(for: url).map { LoadedImage(still: $0) }
    }
}

/// A ``LoadedImage``, laid out as `image.resizable().aspectRatio(contentMode:)` is: the still, or —
/// when it animates and Reduce Motion is off — its frames, playing in the same frame.
package struct LoadedImageView: View {
    private let image: LoadedImage
    private let contentMode: ContentMode

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    package init(_ image: LoadedImage, contentMode: ContentMode) {
        self.image = image; self.contentMode = contentMode
    }

    package var body: some View {
        if let animated = image.animated, !reduceMotion {
            AnimatedImageView(image: animated, contentMode: contentMode)
                .aspectRatio(animated.size, contentMode: contentMode)
                .accessibilityElement()   // one element, as the still `Image` is, for the caller to name
        } else {
            image.still.resizable().aspectRatio(contentMode: contentMode)
        }
    }
}

/// A `UIImageView` playing an animated `UIImage`, filling whatever size it is offered.
package struct AnimatedImageView: UIViewRepresentable {
    let image: UIImage
    let contentMode: ContentMode

    package init(image: UIImage, contentMode: ContentMode) {
        self.image = image; self.contentMode = contentMode
    }

    package func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView()
        view.clipsToBounds = true
        // The offered size, never the image's own: the layout is the SwiftUI frame's.
        for axis in [NSLayoutConstraint.Axis.horizontal, .vertical] {
            view.setContentHuggingPriority(.defaultLow, for: axis)
            view.setContentCompressionResistancePriority(.defaultLow, for: axis)
        }
        return view
    }

    package func updateUIView(_ view: UIImageView, context: Context) {
        view.contentMode = contentMode == .fill ? .scaleAspectFill : .scaleAspectFit
        if view.image !== image { view.image = image }
    }

    package func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIImageView, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions(by: image.size)
    }
}

/// A synchronous image lookup, answered before the ``ImageSource`` is asked, so a loaded
/// image renders in the first pass — which a synchronous snapshot needs, and an async
/// `.task` can never guarantee. For the storybook and the snapshot tests only: `package`,
/// never set in production (`nil`), where a sticker loads exactly as before. Read by the
/// sticker keyboard's images.
package struct SynchronousImageSource: Sendable {
    package let image: @MainActor @Sendable (URL) -> Image?
    package init(_ image: @escaping @MainActor @Sendable (URL) -> Image?) { self.image = image }
}

extension EnvironmentValues {
    @Entry package var cometChatSynchronousImageSource: SynchronousImageSource? = nil
}

extension View {
    package func cometChatSynchronousImageSource(_ source: SynchronousImageSource?) -> some View {
        environment(\.cometChatSynchronousImageSource, source)
    }
}

/// Renders the four states over a fallback. Used by the avatar and, later, by
/// every media surface — so the state set is defined once.
public struct CometChatAsyncImage<Fallback: View>: View {
    private let url: URL?
    private let showsLoadingIndicator: Bool
    private let fallback: Fallback

    @Environment(\.cometChatImageSource) private var source
    @State private var state: ImageState = .none

    /// - Parameter showsLoadingIndicator: defaults to **false**.
    ///
    ///   At avatar size there is no room for a spinner and initials together —
    ///   compositing both made neither legible. The initials are already a valid
    ///   final state, and loads are usually sub-second, so a spinner that flashes
    ///   is worse than no spinner.
    ///
    ///   Larger media surfaces (a full-width image bubble) should pass `true`:
    ///   there is room, and the wait is real. The decision belongs at the call
    ///   site, not baked into this view.
    public init(url: URL?, showsLoadingIndicator: Bool = false,
                @ViewBuilder fallback: () -> Fallback) {
        self.url = url; self.showsLoadingIndicator = showsLoadingIndicator
        self.fallback = fallback()
    }

    public var body: some View {
        Group {
            switch state {
            case .loaded(let image):
                image.resizable().scaledToFill()
            case .loading:
                if showsLoadingIndicator {
                    fallback.overlay(ProgressView().controlSize(.small))
                } else {
                    fallback
                }
            case .none, .failed:
                // A failed load falls back to initials rather than showing a
                // broken-image glyph — the row must stay legible.
                fallback
            }
        }
        .task(id: url) {
            guard let url else { state = .none; return }
            state = .loading
            if let image = await source.image(for: url) { state = .loaded(image) }
            else { state = .failed }
        }
    }
}
