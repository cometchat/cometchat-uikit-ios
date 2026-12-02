import SwiftUI

// Compose's `CometChatImageViewerStyle` (CST = `imageviewer/style/CometChatImageViewerStyle.kt`:24-54):
// six properties, one style for both screens. Sparse, as every style here — a nil
// property takes v5's value (imageviewer.md §6.1).
//
// L63: nothing the Kit opens passes a style. The list and the composer present the
// viewer with its defaults, as Android's activities build the screen with
// `CometChatImageViewerStyle.default()`; this style reaches only a viewer the app
// composes itself.

/// The image and video viewers' style. Every property optional; `nil` takes the default.
public struct CometChatImageViewerStyle: Equatable, Sendable {
    /// The page behind the media; faded by a dismiss drag. Default black.
    public var backgroundColor: Color?
    /// The bar strip. Default black — v5's opaque strip (Compose: black at 50 %).
    /// Where the strip is Liquid Glass (`GlassRendering`: the glass path, iOS 26, Reduce
    /// Transparency off) the material owns it and this is not read.
    public var toolbarBackgroundColor: Color?
    /// ✕, download and share. Default white.
    public var iconTintColor: Color?
    /// The loading spinner. Default white — v5 (Compose: primary).
    public var loadingIndicatorColor: Color?
    /// The bar's download glyph. Default `arrow.down.to.line`.
    public var downloadIcon: Image?
    /// The bar's share glyph. Default `square.and.arrow.up`.
    public var shareIcon: Image?

    public init(backgroundColor: Color? = nil, toolbarBackgroundColor: Color? = nil,
                iconTintColor: Color? = nil, loadingIndicatorColor: Color? = nil,
                downloadIcon: Image? = nil, shareIcon: Image? = nil) {
        self.backgroundColor = backgroundColor
        self.toolbarBackgroundColor = toolbarBackgroundColor
        self.iconTintColor = iconTintColor
        self.loadingIndicatorColor = loadingIndicatorColor
        self.downloadIcon = downloadIcon
        self.shareIcon = shareIcon
    }
}

/// Resolved once per body.
package struct ResolvedImageViewerStyle {
    public let backgroundColor: Color
    public let toolbarBackgroundColor: Color
    public let iconTintColor: Color
    public let loadingIndicatorColor: Color
    public let downloadIcon: Image
    public let shareIcon: Image
    /// Whether the bar strip is Liquid Glass — `GlassRendering`'s answer, as the list's
    /// chrome (plan.md D7): the glass path, on iOS 26, with Reduce Transparency off.
    /// Everywhere else, iOS 18–25 included, v5's opaque strip (imageviewer.md §6).
    public let toolbarIsMaterial: Bool

    public init(_ s: CometChatImageViewerStyle, renderPath: RenderPath, reduceTransparency: Bool = false) {
        backgroundColor = s.backgroundColor ?? .black
        toolbarBackgroundColor = s.toolbarBackgroundColor ?? .black
        iconTintColor = s.iconTintColor ?? .white
        loadingIndicatorColor = s.loadingIndicatorColor ?? .white
        downloadIcon = s.downloadIcon ?? Image(systemName: "arrow.down.to.line")
        shareIcon = s.shareIcon ?? Image(systemName: "square.and.arrow.up")
        toolbarIsMaterial = GlassRendering.isMaterial(renderPath: renderPath, reduceTransparency: reduceTransparency)
    }
}
