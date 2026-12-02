# ``CometChatSwiftUI``

Connected SwiftUI components. Point them at CometChat and they fetch, paginate
and stay live.

## Overview

This is the layer most apps want. Each component owns a store that talks to
`CometChatSDK` — fetching, paginating, merging realtime events — and renders it
through the pure views in ``CometChatUI``.

```swift
import CometChatSwiftUI

try await CometChatSession.initialize(appID: appID, region: region)
try await CometChatSession.login(uid: uid, authKey: authKey)

CometChatConversations(
    onItemClick: { conversation in openChat(conversation) },
    onError: { error in report(error) }
)
```

Callbacks speak **SDK types**, so what you receive from `onItemClick` is a
`CometChatSDK.Conversation` you can pass straight to the rest of your app.

### It is the pure layer plus data

Everything ``CometChatUI`` exposes is available here — every slot, every style
property, every visibility flag — plus the data wiring. Anything you can
customise on the pure component you can customise on this one.

```swift
CometChatConversations(onItemClick: open)
    .cometChatConversationTrailingView { conversation in
        MyUnreadPill(count: conversation.unreadCount)
    }
```

### Bring your own store

The store is injectable and non-final, so tests and previews can supply seeded
state instead of a live session, and an app with its own caching can subclass it.

If you want the appearance with none of the networking, drop to ``CometChatUI``.
If you are writing a UIKit app, use `CometChatUIKit` — a native toolkit, not a
wrapper around these views.

## Topics

### Essentials

- ``CometChatConversations``
- ``CometChatUsers``
- ``CometChatGroups``
- ``CometChatGroupMembers``
- ``CometChatMessageHeader``
- ``CometChatMessageList``
- ``CometChatMessageBubble``
- ``CometChatCallButtons``
- ``CometChatStickerKeyboard``
- ``CometChatEmojiKeyboard``
- ``CometChatReactionList``
- ``CometChatMessageInformation``
- ``CometChatFlagMessage``
- ``CometChatThreadHeader``
- ``CometChatSavedMessages``
- ``CometChatNotificationFeed``
- ``CometChatAIAssistantChatHistory``

### Calls

- ``CometChatCallLogs``
- ``CometChatCallLogDetails``
- ``CometChatOutgoingCall``
- ``CometChatOngoingCall``

### Images

- ``CometChatSharedImageSource``
