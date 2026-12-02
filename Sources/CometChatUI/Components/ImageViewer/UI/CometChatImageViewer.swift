import SwiftUI

// Compose's `CometChatImageViewerScreen` (CIS:40-170), pure: lists in, callbacks out.
// Behaviour is Compose's (imageviewer.md §4.2); the look is v5's `CometChatMediaViewer`
// (§6): media laid out below an opaque bar, down to the bottom edge.

/// The full-screen image viewer — a pager of zoomable images.
///
/// ```swift
/// CometChatImageViewer(imageUrls: urls, fileNames: names, mimeTypes: mimes,
///                      initialPage: 2,
///                      onBack: { dismiss() },
///                      onShare: { url, name, mime in share(url, name, mime) })
/// ```
///
/// Images load through the environment's `ImageSource`. A page whose MIME is non-empty
/// and not `image/*` shows "No preview available" with its own Download (CIS:72-87).
/// Gestures: pinch and double tap zoom; one finger pans a zoomed image, turns the page
/// at minimum scale, or — mostly vertical — drags the viewer away (§3.2, `.swiftUI`).
/// There is no caption and no page indicator: Android's viewer has neither.
public struct CometChatImageViewer: View {

    private let imageUrls: [String]
    private let fileNames: [String]
    private let mimeTypes: [String]
    private let style: CometChatImageViewerStyle
    private let onBack: () -> Void
    private let onDownload: (_ url: String, _ fileName: String, _ mimeType: String) -> Void
    private let onShare: (_ url: String, _ fileName: String, _ mimeType: String) -> Void

    @State private var model: ImageViewerModel
    @Environment(\.cometChatRenderPath) private var renderPath
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.displayScale) private var displayScale
    @Environment(\.layoutDirection) private var layoutDirection

    /// - Parameters:
    ///   - imageUrls: the images, in order. Empty renders nothing (CIS:51).
    ///   - fileNames: parallel to `imageUrls` — download and share.
    ///   - mimeTypes: parallel to `imageUrls` — the no-preview rule and share.
    ///   - initialPage: clamped to the list.
    ///   - onBack: the ✕ and the dismiss gesture.
    ///   - onDownload: the bar's download and the no-preview page's, with the page's
    ///     data. The default does nothing, leaving the button inert, as Compose's.
    ///   - onShare: the bar's share, with the page's data.
    public init(imageUrls: [String], fileNames: [String], mimeTypes: [String],
                initialPage: Int = 0,
                style: CometChatImageViewerStyle = CometChatImageViewerStyle(),
                onBack: @escaping () -> Void,
                onDownload: @escaping (_ url: String, _ fileName: String, _ mimeType: String) -> Void = { _, _, _ in },
                onShare: @escaping (_ url: String, _ fileName: String, _ mimeType: String) -> Void) {
        self.init(imageUrls: imageUrls, fileNames: fileNames, mimeTypes: mimeTypes,
                  initialPage: initialPage, style: style, seed: nil,
                  onBack: onBack, onDownload: onDownload, onShare: onShare)
    }

    /// One image — Compose's single-item overload (CIS:151-171).
    public init(imageUrl: String, fileName: String, mimeType: String,
                style: CometChatImageViewerStyle = CometChatImageViewerStyle(),
                onBack: @escaping () -> Void,
                onDownload: @escaping (_ url: String, _ fileName: String, _ mimeType: String) -> Void = { _, _, _ in },
                onShare: @escaping (_ url: String, _ fileName: String, _ mimeType: String) -> Void) {
        self.init(imageUrls: [imageUrl], fileNames: [fileName], mimeTypes: [mimeType],
                  initialPage: 0, style: style, onBack: onBack, onDownload: onDownload, onShare: onShare)
    }

    /// Stories and tests: start in a given state.
    package init(imageUrls: [String], fileNames: [String], mimeTypes: [String],
                 initialPage: Int, style: CometChatImageViewerStyle, seed: ImageViewerSeed?,
                 onBack: @escaping () -> Void,
                 onDownload: @escaping (String, String, String) -> Void,
                 onShare: @escaping (String, String, String) -> Void) {
        self.imageUrls = imageUrls
        self.fileNames = fileNames
        self.mimeTypes = mimeTypes
        self.style = style
        self.onBack = onBack
        self.onDownload = onDownload
        self.onShare = onShare
        _model = State(wrappedValue: ImageViewerModel(pageCount: imageUrls.count,
                                                      initialPage: initialPage, seed: seed))
    }

    package var viewModel: ImageViewerModel { model }

    public var body: some View {
        if imageUrls.isEmpty {
            EmptyView()
        } else {
            content
        }
    }

    private var content: some View {
        let resolved = ResolvedImageViewerStyle(style, renderPath: renderPath,
                                                reduceTransparency: reduceTransparency)
        return GeometryReader { screen in
            let screenHeight = screen.size.height + screen.safeAreaInsets.top + screen.safeAreaInsets.bottom
            ZStack(alignment: .top) {
                resolved.backgroundColor.opacity(model.backgroundAlpha)
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    Color.clear.frame(height: MediaViewerBar.height)
                    GeometryReader { pageArea in
                        pager(resolved)
                            .onAppear {
                                model.setGeometry(container: pageArea.size, screenHeight: screenHeight,
                                                  displayScale: displayScale)
                            }
                            .onChange(of: pageArea.size) { _, size in
                                model.setGeometry(container: size, screenHeight: screenHeight,
                                                  displayScale: displayScale)
                            }
                    }
                    .ignoresSafeArea(edges: .bottom)
                }

                MediaViewerBar(style: resolved, onBack: onBack,
                               onDownload: { act(onDownload) }, onShare: { act(onShare) })
                    .offset(y: model.toolbarVisible
                            ? 0 : -(MediaViewerBar.height + screen.safeAreaInsets.top + 1))
            }
        }
        .accessibilityAction(.escape, onBack)
        .onAppear { model.onDismiss = onBack }
    }

    private func pager(_ resolved: ResolvedImageViewerStyle) -> some View {
        PagerLayout(count: imageUrls.count, current: model.currentPage, dragX: model.pageDragX,
                    rightToLeft: layoutDirection == .rightToLeft) { index in
            page(index, resolved)
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 1)
                .onChanged { model.dragChanged(translation: $0.translation) }
                .onEnded { model.dragEnded(translation: $0.translation, velocity: $0.velocity) }
        )
        .simultaneousGesture(
            MagnifyGesture()
                .onChanged { model.pinchChanged(magnification: $0.magnification) }
                .onEnded { _ in model.pinchEnded() }
        )
        .simultaneousGesture(
            SpatialTapGesture(count: 2).onEnded { model.doubleTap(at: $0.location) }
        )
        // Drag and offsets share one unmirrored space; RTL is applied by the pager.
        .environment(\.layoutDirection, .leftToRight)
        .onAppear { model.isRightToLeft = layoutDirection == .rightToLeft }
        .onChange(of: layoutDirection) { _, d in model.isRightToLeft = d == .rightToLeft }
        .accessibilityElement(children: .contain)
        .accessibilityScrollAction { edge in
            switch edge {
            case .trailing, .bottom: model.goToPage(model.currentPage + 1)
            default: model.goToPage(model.currentPage - 1)
            }
        }
    }

    @ViewBuilder
    private func page(_ index: Int, _ resolved: ResolvedImageViewerStyle) -> some View {
        let data = MediaViewerRules.page(index, urls: imageUrls, fileNames: fileNames, mimeTypes: mimeTypes)
        if MediaViewerRules.showsNoPreview(mimeType: data.mimeType, in: .image) {
            NoPreviewPage { onDownload(data.url, data.fileName, data.mimeType) }
                .environment(\.layoutDirection, layoutDirection)
        } else {
            ImagePreviewPage(index: index, url: data.url, model: model, spinnerColor: resolved.loadingIndicatorColor)
        }
    }

    /// The bar acts on the current page (CIS:119-134).
    private func act(_ action: (String, String, String) -> Void) {
        let data = MediaViewerRules.page(model.currentPage, urls: imageUrls, fileNames: fileNames, mimeTypes: mimeTypes)
        action(data.url, data.fileName, data.mimeType)
    }
}

/// One zoomable image and its spinner (CIS:89-111; CIP).
struct ImagePreviewPage: View {
    let index: Int
    let url: String
    let model: ImageViewerModel
    let spinnerColor: Color

    @Environment(\.cometChatImageSource) private var source

    var body: some View {
        let s = model.state(index)
        let ds = max(model.displayScale, 1)
        ZStack {
            if let image = s.image {
                // A GIF plays, zoomed and panned as a still is (ENG-57503).
                LoadedImageView(LoadedImage(still: image, animated: s.animatedImage), contentMode: .fit)
                    .scaleEffect(s.scale)
                    .offset(x: s.offset.x / ds, y: (s.offset.y + s.dragOffsetY) / ds) // RTL-pinned: image pixels do not mirror
                    .opacity(s.sourcePixels == .zero ? 0 : 1)
                    .accessibilityLabel(CometChatStrings.imagePreview)
                    .accessibilityAddTraits(.isImage)
                    .background {
                        // The decoded size: the image's intrinsic size, which the Kit's
                        // loader decodes at scale 1 — points are pixels.
                        image.fixedSize().hidden()
                            .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
                                model.measured(page: index, pixels: size)
                            }
                    }
            }
            if s.isLoading {
                MediaViewerSpinner(color: spinnerColor)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: url) { await model.load(page: index, url: url, source: source) }
    }
}
