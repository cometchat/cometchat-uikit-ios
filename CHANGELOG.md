# Changelog

All notable changes to the CometChat iOS UI Kit v6. Each entry is that release's notes,
as published on the [GitHub release](https://github.com/cometchat/cometchat-uikit-ios/releases).

## v6.0.0-beta.1 (2026-12-02)


### New
- Introduced the iOS UI Kit v6 as a single Swift package for iOS 18 and later, distributed through Swift Package Manager and built for Swift 6.
- Added two native toolkits over one shared core: `CometChatSwiftUI` for SwiftUI apps and `CometChatUIKit` for UIKit apps. `CometChatUI` provides the presentational SwiftUI views for apps that supply their own data, and `CometChatCore` holds the shared state and logic.
- Added `CometChatSession` for set-up and authentication, with `initialize(appID:region:)`, `login(uid:authKey:)`, `login(authToken:)` and `logout()`.
- Added the chat components in both toolkits: Conversations, Users, Groups, Group Members, Message Header, Message List, Message Composer, Thread Header and Search.
- Added the message components in both toolkits: Pinned Messages, Saved Messages, Reaction List, Message Information, Create Poll, Flag Message, Emoji Keyboard, Sticker Keyboard and the Image Viewer.
- Added the calling components in both toolkits: Call Buttons, Call Logs, Call Log Details, Outgoing Call and Ongoing Call.
- Added the Notification Feed component in both toolkits.
- Added AI features: conversation starters, smart replies, conversation summary, AI assistant chats and `CometChatAIAssistantChatHistory`.
- Added theming and customisation through theme tokens, per-component styles, view slots and menu options. The UIKit toolkit also supports subclassing through `open` override points and the fluent `set(...)` API.
- Added Liquid Glass on supported system chrome, with a fallback appearance where it is unavailable.
- Added localisation in 19 locales.
- Added the Sample, Push Sample and AI Sample apps, each in SwiftUI and UIKit, with a split layout on iPad.

### Enhancements
- None

### Fixes
- None

