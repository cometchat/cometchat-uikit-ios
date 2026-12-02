import UIKit
import CometChatSDK
import CometChatCore

/// v5's row-building helpers, carried so a v5 app's custom row keeps compiling — surface.md §5.9.
///
/// v5 used these from its three cell classes. v6 has one cell that reads the style, so the Kit
/// itself no longer calls them; they exist for the integrator who did.
@MainActor
public final class SearchUtils {

    public init() {}

    /// v5's conversation tail: the date over the unread badge.
    public func configureTailView(date: Date, unreadCount: Int,
                                  style: SearchStyle = .default,
                                  theme: CometChatUIKitTheme = .shared) -> UIView {
        let dateLabel = UILabel()
        dateLabel.text = ConversationDateText.string(for: date)
        dateLabel.font = style.conversationTimestampTextFont ?? theme.caption1Regular
        dateLabel.textColor = style.conversationDateTextColor ?? theme.textSecondary
        let badge = UILabel()
        badge.isHidden = unreadCount == 0
        badge.text = unreadCount < 999 ? " \(unreadCount) "
                                       : " \(CometChatStrings.unreadMessageCountMax) "
        badge.font = style.badgeFont ?? theme.caption1Medium
        badge.textColor = style.badgeTextColor ?? theme.primaryButtonIconTint
        badge.backgroundColor = style.badgeBackgroundColor ?? theme.primary
        badge.textAlignment = .center
        badge.clipsToBounds = true
        badge.layer.cornerRadius = 9
        let stack = UIStackView(arrangedSubviews: [dateLabel, badge])
        stack.axis = .vertical
        stack.spacing = 8
        stack.alignment = .trailing
        return stack
    }

    /// v5's message tail: the date alone. A message row has no badge in either source.
    public func configureMessageTailView(date: String,
                                         style: SearchStyle = .default,
                                         theme: CometChatUIKitTheme = .shared) -> UIView {
        let label = UILabel()
        label.text = date
        label.font = style.messageDateTextFont ?? theme.caption1Regular
        label.textColor = style.messageDateTextColor ?? theme.textSecondary
        return label
    }

    /// v5's subtitle builder, with the one correction D9 makes: the highlight is applied
    /// unconditionally rather than gated on a static the Kit never wrote (register S23).
    public static func configureSubtitleView(text: String, keyword: String,
                                             style: SearchStyle = .default,
                                             theme: CometChatUIKitTheme = .shared) -> UILabel {
        let label = UILabel()
        label.numberOfLines = 1
        label.attributedText = CometChatSearchListItem.highlighted(
            text, keyword: keyword,
            font: style.listItemSubTitleFont ?? theme.bodyRegular,
            color: style.listItemSubTitleTextColor ?? theme.textSecondary,
            highlight: style.highlightTextColor ?? theme.textHighlight)
        return label
    }
}

/// v5's media filter enum — **inert**, as in v5: nothing in either toolkit reads it, and
/// `SearchFilter` is what drives a chip. Carried because v5 ships it and a v5 app may name it.
public enum MessageFilterType: String, CaseIterable, Sendable {
    case image, video, audio, file
}
