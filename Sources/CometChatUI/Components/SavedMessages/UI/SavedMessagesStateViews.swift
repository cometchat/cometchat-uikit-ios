import SwiftUI
import CometChatCore

// The screen's empty, error and loading looks — v5's (savedmessages/CometChatUI.md §1.4). The
// scaffold's own `StateView` draws a 40-pt symbol and its `ShimmerList` eight 140 × 12 bars; v5
// draws a 120-pt asset and ten saved rows, so the screen passes these as the scaffold's slots.

/// v5's `StateView` (`Shared/Helpers/StateView.swift`): the 120 × 120 art, the title on one line,
/// the subtitle on two, centred, 20 between the blocks, two-thirds of the width — and **no retry
/// button**: Android ships none (SM-SV8).
public struct SavedMessagesStateView: View {
    private let icon: Image
    private let iconTint: Color?
    private let title: String
    private let subtitle: String
    private let style: ResolvedStateViewStyle

    /// - Parameter iconTint: a template tint (the empty state's `neutral300`); `nil` draws the
    ///   art in its own colours (the error state's).
    public init(icon: Image, iconTint: Color? = nil, title: String, subtitle: String,
                style: ResolvedStateViewStyle) {
        self.icon = icon; self.iconTint = iconTint; self.title = title; self.subtitle = subtitle
        self.style = style
    }

    public var body: some View {
        VStack(spacing: 20) {
            art
                .frame(width: 120, height: 120)
                .accessibilityHidden(true)
            VStack(spacing: 4) {
                Text(title).font(style.titleFont).foregroundStyle(style.titleColor)
                    .lineLimit(1).multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text(subtitle).font(style.subtitleFont).foregroundStyle(style.subtitleColor)
                    .lineLimit(2).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .containerRelativeFrame(.horizontal) { width, _ in width / 1.5 }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// v5's image view is aspect-fit in a 120-pt box: the art fills it, template-tinted or in its
    /// own colours.
    @ViewBuilder private var art: some View {
        if let iconTint {
            icon.resizable().renderingMode(.template).scaledToFit().foregroundStyle(iconTint)
        } else {
            icon.resizable().scaledToFit()
        }
    }
}

/// v5's `SavedMessagesShimmerView` (V5SH `:11`, `:36-56`): **ten** rows, each a 48-pt disc, a
/// 120 × 18 bar (radius 9) over a 210 × 12 bar (radius 6), 8 between them. Android draws nothing
/// while loading (SM-SV3); the state is Android's, the look v5's (SM-D9, §6.1 C5).
public struct SavedMessagesShimmer: View {
    private let surface: Color
    private let avatarSize: CGFloat
    static let rowCount = 10

    /// - Parameter style: the bars' surface and the disc's size (48 unless the row's avatar style
    ///   says otherwise).
    public init(style: ResolvedShimmerStyle) {
        self.surface = style.surface
        self.avatarSize = style.avatarSize
    }

    public var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<Self.rowCount, id: \.self) { _ in
                HStack(spacing: 12) {
                    Circle().fill(surface).frame(width: avatarSize, height: avatarSize)
                    VStack(alignment: .leading, spacing: 8) {
                        RoundedRectangle(cornerRadius: 9).fill(surface).frame(width: 120, height: 18)
                        RoundedRectangle(cornerRadius: 6).fill(surface).frame(width: 210, height: 12)
                    }
                    Spacer(minLength: 0)
                }
                .padding(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))
            }
        }
        // The zero minimum is load-bearing (traps.md): without it the frame is as tall as the
        // rows and the scaffold centres the overflow up under the bar.
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(CometChatStrings.audioLoadingAccessibility)
        .accessibilityIdentifier("cometchat.savedMessages.shimmer")
    }
}
