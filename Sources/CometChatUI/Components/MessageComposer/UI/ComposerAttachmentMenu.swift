import SwiftUI
import UIKit

// States 15, 16 — the attachment menu. Compose opens a popup menu of its options above
// the attachment button (MC:1404-1485); the look is v5's attachment sheet — a sheet of
// rows, each a highlight-tinted icon and a title, with a grabber, as tall as its rows
// (`CometChatCompactMessageComposer.swift:1121-1158`, `CometChatActionSheet`, origin/master-v5).
// The popup's style applies to the sheet (android-bugs #95, D-55).

/// One row of the menu — Compose's `MenuItem.withIcons(id, name, startIcon)`: only the
/// option's id, title and icon are used (MC:1396-1402; android-bugs #98).
struct ComposerAttachmentMenuItem: Identifiable, Equatable {
    let id: String
    let title: String
    let icon: String?
}

/// The menu's content — the rows, top to bottom in the options' order.
struct ComposerAttachmentMenu: View {
    let items: [ComposerAttachmentMenuItem]
    let style: ResolvedAttachmentPopupStyle
    let onSelect: (String) -> Void

    /// v5's row allowance in the sheet's detent (`actionItems.count * 50`) and its insets
    /// above and below the rows (`CometChatSpacing.Padding.p3`). The rows themselves have no
    /// fixed height (appearance spec 11.6).
    static let rowHeight: CGFloat = 50
    static let verticalInset: CGFloat = 12
    /// v5's gap between an option's icon and its title (appearance spec 11.6).
    static let iconTitleSpacing: CGFloat = 8

    /// v5's detent: rows × 50, the insets inside it (`CometChatCompactMessageComposer.swift:1143-1158`,
    /// appearance spec 11.1).
    static func detentHeight(rows: Int, rowHeight: CGFloat = Self.rowHeight) -> CGFloat {
        CGFloat(rows) * rowHeight
    }

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 24

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(items) { item in
                    Button { onSelect(item.id) } label: {
                        HStack(spacing: Self.iconTitleSpacing) {
                            if let image = Self.image(item.icon) {
                                image
                                    .resizable()
                                    .scaledToFit()
                                    .foregroundStyle(style.startIconTint)
                                    .frame(width: iconSize, height: iconSize)
                                    .accessibilityHidden(true)
                            }
                            Text(item.title)
                                .font(style.itemTextStyle)
                                .foregroundStyle(style.itemTextColor)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, style.itemPaddingHorizontal)
                        .padding(.vertical, style.itemPaddingVertical)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("cometchat.composer.attachmentOption.\(item.id)")
                }
            }
            .padding(.vertical, Self.verticalInset)
        }
        .scrollBounceBehavior(.basedOnSize)
        .overlay {
            if style.strokeWidth > 0 {
                RoundedRectangle(cornerRadius: style.cornerRadius)
                    .strokeBorder(style.strokeColor, lineWidth: style.strokeWidth)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cometchat.composer.attachmentMenu")
    }

    /// An option's icon: one of the Kit's assets by that name (`cc-poll`, …), else an SF
    /// Symbol, else an image in the app's bundle.
    static func image(_ name: String?) -> Image? {
        guard let name, !name.isEmpty else { return nil }
        if let asset = CometChatAsset(rawValue: name) { return Image(asset) }
        if UIImage(systemName: name) != nil { return Image(systemName: name) }
        if UIImage(named: name) != nil { return Image(name) }
        return nil
    }
}

/// The menu's own surface — Liquid Glass where Core's one rule says so (`style.isMaterial`),
/// else v5's opaque `background1` (`CometChatActionSheet`, origin/master-v5).
///
/// The menu is a **panel of options the Kit draws itself**, so it takes the treatment the
/// long-press option card and the quick-reactions bar already take (appearance spec §4.22 rows
/// 22.2, 22.5): the fill drops to clear and the material carries the surface. What the system
/// owns is the *host* — the detent, the grabber, the corner radius, the dimming and the drag —
/// and none of those moves: the material is cut to the shape the system already clips the sheet
/// to, which is why this draws it with radius 0 (`CometChatGlassChrome` does the same for a bar
/// whose clipping belongs to someone else). Measured, not assumed: a `.sheet` on iOS 26 paints
/// an opaque background of its own unless the presentation background is replaced, which is what
/// this view is installed as (spec §4.26).
struct ComposerAttachmentMenuSurface: View {
    let style: ResolvedAttachmentPopupStyle

    @ViewBuilder var body: some View {
        if style.isMaterial, #available(iOS 26.0, *) {
            Rectangle().fill(.clear).glassEffect(.regular, in: .rect(cornerRadius: 0))
        } else {
            Rectangle().fill(style.surfaceFill)
        }
    }
}

extension View {
    /// Presents the menu as v5's sheet: rows × 50 tall, a grabber, v5's corner, and the menu's
    /// own surface — glass on the glass path, v5's `background1` everywhere else.
    func composerAttachmentMenuPresentation(rows: Int, style: ResolvedAttachmentPopupStyle,
                                            rowHeight: CGFloat) -> some View {
        self
            .presentationDetents([.height(ComposerAttachmentMenu.detentHeight(rows: rows, rowHeight: rowHeight))])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(style.cornerRadius)
            .presentationBackground { ComposerAttachmentMenuSurface(style: style) }
    }
}
