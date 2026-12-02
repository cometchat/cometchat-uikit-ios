import SwiftUI
// Separate module under SwiftPM; the SAME module in the CocoaPods build, where
// the pure layer ships inside this pod. canImport resolves both without a fork.
#if canImport(CometChatUI)
import CometChatUI
#endif
import CometChatCore

/// Adapts Core's shared poster cache to the SwiftUI toolkit's `VideoPosterSource`, as
/// `CometChatSharedImageSource` does for images.
public struct CometChatSharedVideoPosterSource: VideoPosterSource {
    private let loader: VideoPosterLoader

    public init() { self.loader = .shared }

    package init(loader: VideoPosterLoader) { self.loader = loader }

    public func poster(for url: URL) async -> Image? {
        await loader.poster(for: url).map(Image.init(uiImage:))
    }

    public func duration(for url: URL) async -> TimeInterval? {
        await loader.duration(for: url)
    }
}
