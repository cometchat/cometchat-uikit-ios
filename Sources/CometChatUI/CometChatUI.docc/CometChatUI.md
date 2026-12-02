# ``CometChatUI``

Presentational SwiftUI components over plain value types. Bring your own data.

## Overview

`CometChatUI` is the **pure layer**. It renders conversations, avatars, badges and
list chrome from ordinary Swift values, and it has **no dependency on
`CometChatSDK`** — a constraint enforced by the package manifest, not by
convention.

That is what makes it previewable, snapshot-testable and runnable with no app id,
no session and no network:

```swift

CometChatConversations(
    state: .populated(entries, hasMore: false),
    onItemClick: { conversation in openChat(conversation) }
)
```

Reach for this layer when you already have your own data pipeline, when you are
writing previews or tests, or when you want the Kit's appearance without its
networking. If you want components that talk to CometChat for you, use
``CometChatSwiftUI`` instead — it is built on exactly these views.

### Customising

Every component takes its slots as initialiser arguments *and* accepts them as
environment modifiers. Both exist on purpose: arguments are what the UIKit
toolkit and Objective-C callers are built on, modifiers are what a SwiftUI app
wants at the root.

```swift
CometChatConversations(state: state)
    .cometChatConversationTrailingView { conversation in
        MyUnreadPill(count: conversation.unreadCount)
    }
```

When both are supplied, **the initialiser argument wins**. The full precedence
chain is: initialiser argument, then environment modifier, then theme, then the
Kit's default.

## Topics

### Essentials

- ``CometChatConversations``
- ``ConversationListItem``
- ``CometChatUsers``
- ``UserListItem``
- ``UserSectionHeader``
- ``CometChatGroups``
- ``GroupListItem``
- ``CometChatMessageHeader``
- ``CometChatMessageList``
- ``CometChatCallButtons``
- ``CometChatStickerKeyboard``
- ``StickerKeyboardMetrics``
- ``CometChatEmojiKeyboard``
- ``EmojiKeyboardMetrics``
- ``CometChatReactionList``
- ``ReactionTabStrip``
- ``ReactedUserRow``
- ``ReactionListShimmer``
- ``ReactionListMetrics``
- ``CometChatMessageInformation``
- ``MessageInformationReceiptRow``
- ``MessageInformationMetrics``
- ``CometChatFlagMessage``
- ``FlagMessageCard``
- ``FlagMessageReasonChip``
- ``FlagMessageRemarkField``
- ``CometChatThreadHeader``
- ``CometChatSavedMessages``
- ``SavedMessageListItem``
- ``SavedMessagesStateView``
- ``SavedMessagesShimmer``
- ``CometChatNotificationFeed``
- ``NotificationFeedFilterChips``
- ``NotificationFeedItemRow``
- ``NotificationFeedStateView``
- ``NotificationFeedShimmer``
- ``CometChatAIAssistantChatHistory``
- ``AIAssistantChatHistoryListItem``
- ``AIAssistantChatHistoryNewChatBar``
- ``AIAssistantChatHistoryShimmer``
- ``AIAssistantChatHistoryElement``

### Message bubbles

A bubble factory draws one `MessageKind`. The list starts from the built-ins and applies
yours after them, so the last factory registered for a kind wins.

- ``CometChatMessageBubble``
- ``BubbleFactory``
- ``BubbleFactoryMap``
- ``MessageRowSlot``
- ``TextBubbleFactory``
- ``ImageBubbleFactory``
- ``VideoBubbleFactory``
- ``FileBubbleFactory``
- ``AudioBubbleFactory``
- ``VoiceNoteBubbleFactory``
- ``StickerBubbleFactory``
- ``PollBubbleFactory``
- ``MeetingBubbleFactory``
- ``CollaborativeBubbleFactory``
- ``CardBubbleFactory``
- ``AIAssistantBubbleFactory``
- ``GroupActionBubbleFactory``
- ``CallActionBubbleFactory``
- ``UnsupportedBubbleFactory``

### Bubble actions

What a bubble's taps raise when its factory has no callback of its own.

- ``MessageMediaClickAction``
- ``MessageFileClickAction``
- ``MessageDownloadAction``
- ``PollVoteAction``
- ``MessageCollaborativeJoinAction``
- ``MessageMeetingJoinAction``

### Theming

- ``CometChatTheme``
- ``CometChatColorScheme``
- ``CometChatTypography``
- ``CometChatShapes``

### Styling a component

Style properties are sparse optionals resolved at render time rather than values
baked in at construction, which is what lets two themes render in one process.

- ``CometChatConversationsStyle``
- ``ConversationListItemStyle``
- ``CometChatUsersStyle``
- ``UserListItemStyle``
- ``ResolvedUsersStyle``
- ``ResolvedUserListItemStyle``
- ``CometChatGroupsStyle``
- ``GroupListItemStyle``
- ``CometChatGroupMembers``
- ``GroupMemberListItem``
- ``CometChatScopeChange``
- ``CometChatGroupMembersStyle``
- ``ScopeChangeStyle``
- ``CometChatMessageHeaderStyle``
- ``CometChatMessageListStyle``
- ``MessageBubbleStyle``
- ``TextBubbleStyle``
- ``ImageBubbleStyle``
- ``VideoBubbleStyle``
- ``FileBubbleStyle``
- ``AudioBubbleStyle``
- ``AudiosBubbleStyle``
- ``MeetCallBubbleStyle``
- ``PollBubbleStyle``
- ``CollaborativeBubbleStyle``
- ``DeleteBubbleStyle``
- ``CallActionBubbleStyle``
- ``DateSeparatorStyle``
- ``UnreadSeparatorStyle``
- ``MessageQuoteStyle``
- ``MessageReactionStyle``
- ``ThreadIndicatorStyle``
- ``NewMessageIndicatorStyle``
- ``CometChatAIConversationStarterStyle``
- ``CometChatAISmartRepliesStyle``
- ``CometChatAIConversationSummaryStyle``
- ``CometChatCallButtonsStyle``
- ``CallButtonStyle``
- ``StatusIndicatorStyle``
- ``PopupMenuStyle``
- ``CometChatStickerKeyboardStyle``
- ``ResolvedStickerKeyboardStyle``
- ``CometChatEmojiKeyboardStyle``
- ``ResolvedEmojiKeyboardStyle``
- ``CometChatReactionListStyle``
- ``CometChatReactionListItemStyle``
- ``CometChatReactionListShimmerStyle``
- ``ResolvedReactionListStyle``
- ``ResolvedReactionListItemStyle``
- ``ResolvedReactionListShimmerStyle``
- ``CometChatMessageInformationStyle``
- ``ResolvedMessageInformationStyle``
- ``CometChatFlagMessageStyle``
- ``CometChatThreadHeaderStyle``
- ``CometChatSavedMessagesStyle``
- ``SavedMessageListItemStyle``
- ``ResolvedSavedMessagesStyle``
- ``ResolvedSavedMessageListItemStyle``
- ``CometChatNotificationFeedStyle``
- ``ResolvedNotificationFeedStyle``
- ``CometChatAIAssistantChatHistoryStyle``
- ``ResolvedAIAssistantChatHistoryStyle``
- ``AvatarStyle``
- ``BadgeStyle``
- ``DateStyle``
- ``ReceiptStyle``
- ``StateViewStyle``

### Hiding and showing parts

- ``ConversationsElement``
- ``UsersElement``
- ``MessageHeaderElement``
- ``ReactionListElement``
- ``MessageListElement``
- ``ThreadHeaderElement``
- ``SavedMessagesElement``

### Shared elements

- ``CometChatAvatar``
- ``CometChatBadgeCount``
- ``CometChatReceipts``
- ``CometChatConnectionNoticeBar``
- ``CometChatBackButton``
- ``CometChatGroupTypeBadge``
- ``StateView``
- ``ShimmerList``

### List chrome

- ``CometChatListScaffold``
- ``ListScaffoldState``

### Liquid Glass

Glass belongs to the navigation layer and never to content — a message bubble
must not be glass. These render on iOS 26 and fall back cleanly below it.

- ``CometChatGlassChrome``
- ``CometChatGlassCircle``

### Images

- ``CometChatAsyncImage``
- ``NoImageSource``
