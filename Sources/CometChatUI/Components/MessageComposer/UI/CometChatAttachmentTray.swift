import SwiftUI

/// The composer's staging strip — Compose's public `CometChatAttachmentTray`
/// (`messagecomposer/ui/CometChatAttachmentTray.kt`, ff3d94b42): a horizontally scrolling
/// row of ``CometChatAttachmentTile``s, keyed by file id, that renders **nothing** while
/// no tile is staged. Stateless: the host owns the tiles and acts on the intents.
///
/// v5's tray (`Attachment Tray/CometChatAttachmentTray.swift`) is the same strip.
public struct CometChatAttachmentTray: View {
    let tiles: [AttachmentUploadTile]
    let style: CometChatAttachmentTrayStyle
    let tileStyle: CometChatAttachmentTileStyle
    let onCancelTile: (AttachmentUploadTile) -> Void
    let onRemoveTile: (AttachmentUploadTile) -> Void
    let onRetryTile: (AttachmentUploadTile) -> Void
    let onTileClick: (AttachmentUploadTile) -> Void
    let onRejectedTile: (AttachmentUploadTile) -> Void

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    /// Creates a tray over the given tiles.
    ///
    /// - Parameters:
    ///   - tileStyle: The style each tile takes.
    ///   - onCancelTile: A tile's ✕ while it uploads.
    ///   - onRemoveTile: A tile's ✕ in any other state.
    ///   - onRetryTile: A tap on a failed tile.
    ///   - onTileClick: A tap on an uploaded tile.
    ///   - onRejectedTile: A tap on a rejected tile — show its reason.
    public init(tiles: [AttachmentUploadTile],
                style: CometChatAttachmentTrayStyle = .init(),
                tileStyle: CometChatAttachmentTileStyle = .init(),
                onCancelTile: @escaping (AttachmentUploadTile) -> Void = { _ in },
                onRemoveTile: @escaping (AttachmentUploadTile) -> Void = { _ in },
                onRetryTile: @escaping (AttachmentUploadTile) -> Void = { _ in },
                onTileClick: @escaping (AttachmentUploadTile) -> Void = { _ in },
                onRejectedTile: @escaping (AttachmentUploadTile) -> Void = { _ in }) {
        self.tiles = tiles; self.style = style; self.tileStyle = tileStyle
        self.onCancelTile = onCancelTile; self.onRemoveTile = onRemoveTile; self.onRetryTile = onRetryTile
        self.onTileClick = onTileClick; self.onRejectedTile = onRejectedTile
    }

    /// The row's height: the tallest tile and the vertical padding — v5's 72-pt row, 10 above
    /// and 6 below (`CometChatAttachmentTray.swift:23-65`); the ✕ overhangs into the top
    /// padding, as v5's does. A minimum here: cards grow with Dynamic Type.
    static func rowHeight(_ tray: ResolvedAttachmentTrayStyle, _ tile: ResolvedAttachmentTileStyle) -> CGFloat {
        max(tile.mediaTileSize, tile.audioCardHeight) + tray.contentPadding.top + tray.contentPadding.bottom
    }

    /// The scrolling row of tiles, or nothing while `tiles` is empty.
    public var body: some View {
        if !tiles.isEmpty {
            let s = ResolvedAttachmentTrayStyle(style)
            let t = ResolvedAttachmentTileStyle(tileStyle, theme: theme, colorScheme: colorScheme)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .center, spacing: s.tileSpacing) {
                    ForEach(tiles) { tile in
                        CometChatAttachmentTile(
                            tile: tile, style: tileStyle,
                            onCancel: { onCancelTile(tile) },
                            onRemove: { onRemoveTile(tile) },
                            onRetry: { onRetryTile(tile) },
                            onClick: { onTileClick(tile) },
                            onRejected: { onRejectedTile(tile) })
                    }
                }
                .padding(s.contentPadding)
            }
            .frame(maxWidth: .infinity, minHeight: Self.rowHeight(s, t))
            .background(s.backgroundColor)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("cometchat.composer.attachmentTray")
        }
    }
}
