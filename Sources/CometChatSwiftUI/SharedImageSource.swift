import SwiftUI
// Separate module under SwiftPM; the SAME module in the CocoaPods build, where
// the pure layer ships inside this pod. canImport resolves both without a fork.
#if canImport(CometChatUI)
import CometChatUI
#endif
import CometChatCore

/// Adapts Core's shared cache to the SwiftUI toolkit's `ImageSource` protocol.
///
/// The cache itself lives in Core so both toolkits share it; only the final
/// `UIImage → Image` wrap is SwiftUI-specific.
public struct CometChatSharedImageSource: ImageSource {
    private let loader: CometChatImageLoader

    public init(loader: CometChatImageLoader = .shared) { self.loader = loader }

    public func image(for url: URL) async -> Image? {
        await loader.image(for: url).map(Image.init(uiImage:))
    }
}

/// The image and sticker bubbles and the viewer play a GIF's frames (ENG-57503).
extension CometChatSharedImageSource: AnimatedImageSource {
    package func animatableImage(for url: URL) async -> UIImage? {
        await loader.animatedImage(for: url)
    }
}
