import SwiftUI

/// The attachment tray's style — Compose's `CometChatAttachmentTrayStyle`
/// (`messagecomposer/style/CometChatAttachmentTrayStyle.kt` at ff3d94b42): its 3
/// properties, its names. The composer's `attachmentTrayStyle`. The defaults are v5's tray
/// (`CometChatAttachmentTray.swift:23-65`, origin/master-v5; appearance spec 14.1).
///
/// Sparse: every property is optional and resolved at render.
public struct CometChatAttachmentTrayStyle: Equatable, Sendable {
    /// The strip's background. Default transparent.
    public var backgroundColor: Color?
    /// Around the row of tiles. Default 12 at the sides, 10 above (room for the tiles' ✕)
    /// and 6 below.
    public var contentPadding: EdgeInsets?
    /// Between tiles. Default 8.
    public var tileSpacing: CGFloat?

    /// Creates a tray style; each `nil` takes its default.
    public init(backgroundColor: Color? = nil, contentPadding: EdgeInsets? = nil, tileSpacing: CGFloat? = nil) {
        self.backgroundColor = backgroundColor
        self.contentPadding = contentPadding
        self.tileSpacing = tileSpacing
    }
}

/// ``CometChatAttachmentTrayStyle`` resolved: every `nil` filled with its default.
/// The tray's row height adds `contentPadding`'s top and bottom to the tallest tile; a
/// tile's ✕ overhangs into the top padding.
package struct ResolvedAttachmentTrayStyle: Equatable {
    /// Fill behind the horizontally scrolling strip of tiles (default clear).
    public let backgroundColor: Color
    /// Inset of the row of tiles inside the strip (default 12 at the sides, 10 above, 6 below).
    public let contentPadding: EdgeInsets
    /// Horizontal gap between adjacent tiles (default 8).
    public let tileSpacing: CGFloat

    /// Resolves `s`; the tray's defaults are fixed, not taken from the theme.
    public init(_ s: CometChatAttachmentTrayStyle) {
        backgroundColor = s.backgroundColor ?? .clear
        contentPadding = s.contentPadding ?? EdgeInsets(top: 10, leading: 12, bottom: 6, trailing: 12)
        tileSpacing = s.tileSpacing ?? 8
    }
}
