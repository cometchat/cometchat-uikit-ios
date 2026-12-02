import SwiftUI
import CometChatCore
import CometChatCardsSwift

/// One feed item (CL `:206-235`, CI; v5 V5F `:315-356`, V5C `:49-58`): a 24-pt line with the
/// category on the left and the time on the right, insets 16; then the card, inset 8 / 16 / 16 / 8.
public struct NotificationFeedItemRow: View {
    private let item: ChatNotificationFeedItem
    private let activeCategory: String?
    private let style: ResolvedNotificationFeedStyle
    private let timeText: String?
    private let onTap: (() -> Void)?
    private let onAction: ((ChatNotificationFeedItem, [String: Any]) -> Void)?

    /// - Parameters:
    ///   - activeCategory: the active chip's category; the line drops the category under one.
    ///   - timeText: the right-hand time; `nil` draws none (`sentAt` unset).
    ///   - onAction: a card button — `["type": …, "action": …, "elementId": …]` (``actionMap(_:)``).
    public init(item: ChatNotificationFeedItem, activeCategory: String?, style: ResolvedNotificationFeedStyle,
                timeText: String?, onTap: (() -> Void)? = nil,
                onAction: ((ChatNotificationFeedItem, [String: Any]) -> Void)? = nil) {
        self.item = item
        self.activeCategory = activeCategory
        self.style = style
        self.timeText = timeText
        self.onTap = onTap
        self.onAction = onAction
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.cometChatMessageListWidth) private var listWidth

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                if item.showsCategory(activeCategory: activeCategory) {
                    Text(item.category)
                        .font(style.timestampFont)
                        .foregroundStyle(style.timestampTextColor)
                        .lineLimit(1)
                        .accessibilityIdentifier("cometchat.notificationFeed.category")
                }
                Spacer(minLength: 0)
                if let timeText {
                    Text(timeText)
                        .font(style.timestampFont)
                        .foregroundStyle(style.timestampTextColor)
                        .lineLimit(1)
                        .accessibilityIdentifier("cometchat.notificationFeed.time")
                }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 24)
            card
                .background(RoundedRectangle(cornerRadius: style.cardBorderRadius).fill(style.cardBackgroundColor))
                .overlay(RoundedRectangle(cornerRadius: style.cardBorderRadius)
                    .strokeBorder(style.cardBorderColor, lineWidth: style.cardBorderWidth))
                .clipShape(RoundedRectangle(cornerRadius: style.cardBorderRadius))
                .padding(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
        }
        .contentShape(.rect)
        .onTapGesture { onTap?() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(CometChatStrings.a11yNotificationFrom(item.category))
        .accessibilityIdentifier("cometchat.notificationFeed.item.\(item.id)")
    }

    /// The renderer, or Android's fallback line when the item has no card (CI `:130-135`).
    @ViewBuilder private var card: some View {
        if item.cardJSON.isEmpty {
            Text(CometChatStrings.notificationFeedUnableToDisplay)
                .font(theme.typography.bodyRegular)
                .foregroundStyle(theme.colors(for: colorScheme).textSecondary)
                .padding(EdgeInsets(top: 24, leading: 16, bottom: 24, trailing: 16))
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("cometchat.notificationFeed.fallback")
        } else {
            CardSchemaView(schema: item.cardJSON, listWidth: listWidth.map { $0 - 32 },
                           onAction: action, fillsWidth: true, theme: style.cardTheme)
                .accessibilityIdentifier("cometchat.notificationFeed.card")
        }
    }

    private var action: (@MainActor (CometChatCardActionEvent) -> Void)? {
        guard let onAction else { return nil }
        let item = self.item
        return { event in onAction(item, NotificationFeedItemRow.actionMap(event)) }
    }

    /// The card action, as the app receives it. `"type"` is the action's type, as Kotlin's map has
    /// it (KA `:165-169`); `"action"` is the `CometChatCardAction` itself — an `openUrl`'s URL, a
    /// `chatWithUser`'s uid — which Compose hands its app (`NotificationFeedItemCard.kt:119-125`,
    /// under `"type"`; notificationfeed android-bugs NF-A5); `"elementId"` is the element tapped.
    static func actionMap(_ event: CometChatCardActionEvent) -> [String: Any] {
        ["type": event.action.type, "action": event.action, "elementId": event.elementId]
    }
}
