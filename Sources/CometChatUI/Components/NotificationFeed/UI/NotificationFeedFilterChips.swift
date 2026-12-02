import SwiftUI
import CometChatCore

/// The filter chips — Compose's `NotificationFeedFilterChips` (CC) with v5's look (V5CH): a 50-pt
/// horizontally scrolling rail on the header colour, 34-pt chips 8 apart, inset 16 / 8.
public struct NotificationFeedFilterChips: View {
    private let chips: [NotificationFeedFilterChip]
    private let style: ResolvedNotificationFeedStyle
    private let onChipClick: (String?) -> Void

    /// - Parameter onChipClick: the tapped chip's category — `nil` for "All" (CF `:158-160`).
    public init(chips: [NotificationFeedFilterChip], style: ResolvedNotificationFeedStyle,
                onChipClick: @escaping (String?) -> Void) {
        self.chips = chips
        self.style = style
        self.onChipClick = onChipClick
    }

    public var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(chips) { chip in
                    NotificationFeedChip(chip: chip, style: style) { onChipClick(chip.category) }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
        }
        .frame(minHeight: 50)
        .background(style.headerBackgroundColor)
        .accessibilityIdentifier("cometchat.notificationFeed.chips")
    }
}

/// One chip (CC `:94-133`; V5CH `:130-190`): label then, with unreads, its badge 6 pt after.
struct NotificationFeedChip: View {
    let chip: NotificationFeedFilterChip
    let style: ResolvedNotificationFeedStyle
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 6) {
                Text(chip.label)
                    .font(style.chipFont)
                    .foregroundStyle(chip.isActive ? style.chipActiveTextColor : style.chipInactiveTextColor)
                    .lineLimit(1)
                if let badge = chip.badgeText {
                    Text(verbatim: badge)
                        .font(style.badgeFont)
                        .foregroundStyle(chip.isActive ? style.badgeActiveTextColor : style.badgeInactiveTextColor)
                        .lineLimit(1)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(chip.isActive ? style.badgeActiveBackgroundColor
                                                                  : style.badgeInactiveBackgroundColor))
                        .overlay(Capsule().strokeBorder(style.badgeActiveBorderColor,
                                                        lineWidth: chip.isActive ? 1 : 0))
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 34)
            .background(Capsule().fill(chip.isActive ? style.chipActiveBackgroundColor
                                                     : style.chipInactiveBackgroundColor))
            .overlay(Capsule().strokeBorder(style.chipBorderColor, lineWidth: chip.isActive ? 0 : 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(chip.label)
        .accessibilityValue(chip.badgeText ?? "")
        .accessibilityAddTraits(chip.isActive ? .isSelected : [])
        .accessibilityIdentifier("cometchat.notificationFeed.chip.\(chip.id)")
    }
}
