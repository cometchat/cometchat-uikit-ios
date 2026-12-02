import SwiftUI

/// A sticker's or a tab's image through the Kit's ``ImageSource``: a spinner while
/// it loads, the image aspect-fit once loaded, and `failure` if it cannot load —
/// Compose's `SubcomposeAsyncImage` with its `loading` and `error` slots
/// (`StickerGrid.kt:110-144`, `StickerTabBar.kt:134-159`).
///
/// A URL that is empty or cannot be formed fails at once, as Coil fails a request
/// with no data — so that state needs no loader and renders the same everywhere.
///
/// The ``ImageSource`` hands back a still `Image`, so a GIF shows its first frame.
///
/// The message list's sticker bubble reuses it (bubbles.md §4.10), with v5's `neutralColor100`
/// behind its spinner (`CometChatStickerBubble.swift:21`) — `loadingBackground`, `nil` in the keyboard.
struct StickerImage<Failure: View>: View {
    private let url: String
    private let spinnerSize: ControlSize
    private let loadingBackground: Color?
    private let failure: Failure

    @Environment(\.cometChatImageSource) private var source
    @Environment(\.cometChatSynchronousImageSource) private var synchronousSource
    @State private var state: ImageState

    init(url: String, spinnerSize: ControlSize, loadingBackground: Color? = nil,
         @ViewBuilder failure: () -> Failure) {
        self.url = url
        self.spinnerSize = spinnerSize
        self.loadingBackground = loadingBackground
        self.failure = failure()
        _state = State(initialValue: Self.loadableURL(url) == nil ? .failed : .loading)
    }

    static func loadableURL(_ string: String) -> URL? {
        string.isEmpty ? nil : URL(string: string)
    }

    /// The storybook's and snapshots' synchronous image, if one is set (never in production).
    private var synchronousImage: Image? {
        guard let synchronousSource, let loadable = Self.loadableURL(url) else { return nil }
        return synchronousSource.image(loadable)
    }

    /// What renders: a loading image the synchronous source already has shows at once.
    static func shown(_ state: ImageState, synchronous: Image?) -> ImageState {
        if case .loading = state, let synchronous { return .loaded(synchronous) }
        return state
    }

    var body: some View {
        ZStack {
            switch Self.shown(state, synchronous: synchronousImage) {
            case .loaded(let image):
                image.resizable().scaledToFit()
            case .loading:
                if let loadingBackground {
                    ZStack {
                        loadingBackground
                        ProgressView().controlSize(spinnerSize)
                    }
                } else {
                    ProgressView().controlSize(spinnerSize)
                }
            case .failed:
                failure
            case .none:
                Color.clear
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: url) {
            guard let loadable = Self.loadableURL(url) else { state = .failed; return }
            if let synchronousImage { state = .loaded(synchronousImage); return }
            state = .loading
            if let image = await source.image(for: loadable) { state = .loaded(image) }
            else { state = .failed }
        }
    }
}
