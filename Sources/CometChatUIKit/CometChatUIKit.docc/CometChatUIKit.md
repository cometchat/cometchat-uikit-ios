# ``CometChatUIKit``

A native UIKit toolkit — view controllers, cells and delegates. Not a wrapper
around SwiftUI.

## Overview

`CometChatUIKit` is a peer implementation, built directly on `UITableView` and
`UIViewController`. It shares the store and the data layer with the SwiftUI
toolkit, so the two can never disagree about *what* to show — only how.

It deliberately keeps **v5's vocabulary**: `hideBackButton`, `trailView`,
`datePattern`, fluent `set(...)`, `open` classes and a delegate. If you are
migrating from CometChatUIKitSwift 5.x, most of your customisation is a rename
rather than a rewrite.

```swift
import CometChatUIKit

let conversations = CometChatConversations()
conversations.set(title: "Chats")
    .set(hideBackButton: false)
    .set(datePattern: .dayDateTimeFormat)
conversations.delegate = self

navigationController?.pushViewController(conversations, animated: true)
```

> Note: The SwiftUI toolkit uses Android v6's names — `hideBackIcon`,
> `trailingView`, `dateTimeFormatter`. The difference is intentional. UIKit
> developers are migrating from v5 and SwiftUI developers are not, so each
> toolkit speaks the vocabulary its audience already knows.

### Customising

Three routes, in increasing order of power:

**Configure** — fluent setters and view slots:

```swift
conversations.set(trailView: { conversation in MyUnreadPill(for: conversation) })
conversations.set(addOptions: { _ in [UIAction(title: "Pin") { _ in … }] })
```

**Replace the cell** — supply your own `UITableViewCell` subclass:

```swift
conversations.listItemCellClass = MyConversationCell.self
```

**Subclass** — the override points v5 exposed are still `open`:
`defaultSetup`, `setupStyle`, `showEmptyView`, `showErrorView`, `reloadData`,
`configureMenu`, `updateNavigationBarTitleWithCount`.

```swift
final class AddMembersViewController: CometChatConversations {
    override func setupStyle() {
        super.setupStyle()
        view.backgroundColor = .systemGroupedBackground
    }
}
```

### Objective-C

The surface is `@objc` throughout, so the toolkit is usable from Objective-C
without a Swift shim.

## Topics

### Essentials

- ``CometChatConversations``
- ``CometChatConversationsDelegate``
- ``CometChatUsers``
- ``CometChatUsersDelegate``
- ``CometChatUserOption``
- ``CometChatGroups``
- ``CometChatGroupsDelegate``
- ``CometChatGroupListItem``
- ``CometChatGroupOption``
- ``CometChatMessageHeader``
- ``CometChatMessageHeaderDelegate``
- ``CometChatMessageList``
- ``CometChatMessageListDelegate``
- ``CometChatCallButtons``
- ``CometChatCallButtonsDelegate``
- ``CometChatCreatePoll``
- ``CometChatMessageInformation``
- ``CometChatMessageInformationDelegate``
- ``MessageInformationConfiguration``
- ``CometChatThreadHeader``
- ``CometChatSavedMessages``
- ``CometChatNotificationFeed``
- ``CometChatAIAssistantChatHistory``
- ``CometChatAIAssistantChatHistoryDelegate``
- ``CometChatAIAssistantChatHistoryOption``

### Elements

v5's standalone views, for screens you build around the Kit.

- ``CometChatAvatar``

### Calls

- ``CometChatCallLogs``
- ``CometChatCallLogListItem``
- ``CometChatCallOption``
- ``CometChatCallLogDetails``
- ``CometChatOutgoingCall``
- ``CometChatOngoingCall``
- ``CometChatCallPresenter``

### Message list rows

v5's cell factory and cell, kept by name. A template draws one message kind; the list
holds its own templates, with no `DataSource` chain.

- ``CometChatMessageTemplate``
- ``CometChatMessageBubble``
- ``CometChatMessageOption``
- ``MessageBubbleAlignment``
- ``MessageListAlignment``

### Composer panels

- ``CometChatStickerKeyboard``
- ``CometChatEmojiKeyboard``
- ``CometChatEmoji``
- ``CometChatEmojiCategory``

### Message list sheets

- ``CometChatReactionList``
- ``CometChatReactionListDelegate``
- ``ReactionListConfiguration``
- ``CometChatReactionListShimmer``

### Dialogs

- ``CometChatFlagMessage``
- ``CometChatFlagMessageDelegate``
- ``FlagMessageCell``

### Cells

- ``CometChatConversationListItem``
- ``CometChatUserListItem``
- ``CometChatReactionListItem``
- ``ReactionListTabCell``
- ``MessageInformationReceiptCell``
- ``CometChatSavedMessageListItem``
- ``SavedMessagesStateView``
- ``SavedMessagesShimmerView``
- ``NotificationFeedItemCell``
- ``NotificationFeedFilterChipsView``
- ``FilterChipData``
- ``NotificationFeedStateView``
- ``NotificationFeedShimmerView``
- ``CometChatAIAssistantChatHistoryListItem``
- ``CometChatAIAssistantChatHistoryNewChatView``
- ``CometChatAIAssistantChatHistoryShimmerView``

### Subclassing

- ``CometChatListBase``

### Theming and styling

- ``CometChatUIKitTheme``
- ``ConversationsStyle``
- ``UsersStyle``
- ``GroupsStyle``
- ``CometChatGroupMembers``
- ``CometChatGroupMembersDelegate``
- ``CometChatGroupMemberListItem``
- ``CometChatGroupMemberOption``
- ``GroupMembersStyle``
- ``CometChatScopeChange``
- ``ScopeChangeStyle``
- ``MessageHeaderStyle``
- ``MessageListStyle``
- ``MessageBubbleStyles``
- ``MessageBubbleStyle``
- ``CometChatActionBubbleStyle``
- ``CallActionBubbleStyle``
- ``CometChatDateSeparatorStyle``
- ``CometChatUnreadSeparatorStyle``
- ``NewMessageIndicatorStyle``
- ``AvatarStyle``
- ``StatusIndicatorStyle``
- ``CallButtonStyle``
- ``CallButtonItemStyle``
- ``CallLogStyle``
- ``DateStyle``
- ``CometChatCallLogDetailsStyle``
- ``OutgoingCallStyle``
- ``CometChatOngoingCallStyle``
- ``StickerKeyboardStyle``
- ``EmojiKeyboardStyle``
- ``MessageInformationStyle``
- ``ReceiptStyle``
- ``FlagMessageStyle``
- ``ThreadedMessageHeaderStyle``
- ``CreatePollStyle``
- ``ReactionListStyle``
- ``ReactionListItemStyle``
- ``SavedMessagesStyle``
- ``NotificationFeedStyle``
- ``AiAssistantChatHistoryStyle``
