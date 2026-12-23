# Changelog

All notable changes to the CometChat iOS UI Kit v6. Each entry is that release's notes,
as published on the [GitHub release](https://github.com/cometchat/cometchat-uikit-ios/releases).

## v6.0.0-beta.2 (2026-12-23)

## V6.0.0-beta.2 

### New
- Added full right-to-left support in both toolkits. Layouts, swipe actions, menus, horizontal lists and directional icons mirror in right-to-left languages. Audio and video players keep a left-to-right layout.
- Added a layout-direction setting. Set it globally with `CometChatSession.initialize(…, layoutDirection:)` or `CometChatSession.setLayoutDirection(_:)`, or per component with `.cometChatLayoutDirection(_:)` in SwiftUI and `set(layoutDirection:)` in UIKit. When it is not set, components follow the app's direction.
- Added locale-aware formatting. Dates, times, durations, counts, badges and file sizes now use the digits and formats of the Kit's locale.
- Added bidirectional text handling. Message text, quotes, lists and translations keep their own reading direction inside bubbles. User and group names inserted into localized sentences are isolated so mixed-direction text displays correctly.
- Added a Language & Direction screen to every sample app, and translated the sample apps' own text into all 19 locales.
- Added runtime detection of the Calls SDK. Calling works when your app includes `CometChatCallsSDK`; without it, the Kit runs chat only and hides the call buttons.

### Enhancements
- Merged the presentational SwiftUI views into `CometChatSwiftUI`, so SwiftUI apps import a single module.
- Aligned the SwiftUI toolkit's names with the UIKit toolkit. Component types, initializer parameters, slot modifiers and style properties now use the same names in both toolkits.
- Improved file messages in both toolkits. The download action opens the saved file, and the card omits the size when it is unknown.
- Updated the group action messages in the Chats list to read as complete sentences in all 19 locales.
- Improved Arabic localization of plurals, group events, date labels, the Edited label and call-back labels.
- Improved the search date label so that it names the day.
- Updated the received-bubble link color to meet the 4.5:1 contrast minimum.
- Improved attachment handling in the composer. Picked files are memory-mapped and appear as tiles before the upload starts.
- Updated Reply In Thread to use dedicated wording in every locale.
- Improved accessibility in poll creation, file cards, group member scope selection and call log rows.

### Fixes
- Fixed SwiftUI chat and thread header buttons that did not respond to taps on iOS 18.
- Fixed the message header in both toolkits not updating when the appearance changed from dark to light while a chat was open.
- Fixed a late `refreshUser` or `refreshGroup` response replacing the message header's subject after the user or group had changed.
- Fixed a second tap on a call button placing a second call while the first was starting. The SwiftUI call buttons now keep their appearance during this time.
- Fixed poll votes being sent by option position instead of by option key.
- Fixed duplicate reports. A report is now sent once per tap from Flag Message and from the UIKit message list, and only one reason can be selected.
- Fixed the report dialog hiding the remark field and buttons. Quoted messages now show mention names instead of raw IDs.
- Fixed the composer continuing to send to the thread after the thread was closed. Changing the receiver now ends typing and clears the previous reply, edit and quote.
- Fixed italic text written in the composer not rendering as italic next to letters or in CJK text. The rich-text editor no longer crashes on out-of-range selections or link ranges.
- Fixed mention suggestions showing results from earlier queries, and mention-all being sent as a user.
- Fixed searches in Users, Groups and Group Members ignoring the keyword set on the request builder. Refreshing during a Users search now repeats the search.
- Fixed stale pages from an earlier request appearing in Users after a refresh or search.
- Fixed a jump to a message being overridden by a page load or unread-count load that was already in progress.
- Fixed read receipts marking messages other than the one named in the receipt.
- Fixed a reply or edit in another thread changing the subscription of the open thread in Message List and Thread Header.
- Fixed retargeting a live message list to another chat leaving rows and pending work from the previous chat.
- Fixed state callbacks in Message List running on every render instead of once per state change.
- Fixed the SwiftUI message list hiding date separators when the sticky date was hidden, and the date pill overlapping the Today separator on open.
- Fixed bubble-tap handlers set above the message list not replacing the default handlers.
- Fixed markdown links opening addresses other than web, phone and mail links.
- Fixed the UIKit voice note player and video swiping interrupting the audio session of a live call or playing video.
- Fixed Share in the media viewer sending a different file with the same name.
- Fixed the image viewer crashing or showing the wrong item when the media list changed.
- Fixed Message Information showing receipts from a previous message after a late fetch.
- Fixed Notification Feed missing items that arrived while it was off screen, listing items twice, and keeping old pages after a category switch or refresh. Polling now stops when the feed leaves the screen.
- Fixed Conversations showing empty swipe actions, ignoring the style's border and corner radius, and not showing custom options as swipe actions in SwiftUI. A custom destructive swipe action no longer removes the row.
- Fixed swipe Delete removing the conversation row twice.
- Fixed a second tap on a selected conversation not deselecting it in single-selection mode.
- Fixed a conversation date from a future day reading as last week.
- Fixed a call without a status crashing a Conversations row.
- Fixed Call Logs loading the next page during a refresh.
- Fixed Call Log Details removing the system back button and swipe-back when the back button was hidden.
- Fixed the Groups scroll-to-top action not scrolling the list. The join alert is now modal.
- Fixed Pinned Messages losing its rows when the screen reappeared with the same chat.
- Fixed the SwiftUI Users and Groups lists not drawing their large title on first appearance when Reduce Transparency was on.
- Fixed the emoji and sticker keyboards calling outdated callbacks, and Create Poll losing focus when a blank option row was removed.
- Fixed the Chats row's sender prefix widening the row instead of truncating, and touches on UIKit file cards not reaching the card.
- Fixed failed custom sounds not falling back to the default sound, and saved-message paging not ending.

### Removals
- Removed the `CometChatUI` product, which was announced in v6.0.0-beta.1. Its views are now part of `CometChatSwiftUI`.
- Removed the `COMETCHAT_UIKIT_NO_CALLS` environment variable. The Kit now detects the Calls SDK at run time.
- Made SwiftUI types outside the component surface internal. These include the list-item, shimmer and drawing helper views that were previously public.

### Breaking Changes
- **Replace `import CometChatUI` with `import CometChatSwiftUI`,** and remove the `CometChatUI` product from your target's dependencies.
- **Apps that use calling must add the Calls SDK themselves.** The Kit no longer brings it in. Add `https://github.com/cometchat/calls-sdk-ios.git` (from `5.1.0`) and the `CometChatCallsSDK` product to your app target:

  ```swift
  .package(url: "https://github.com/cometchat/calls-sdk-ios.git", from: "5.1.0"),
  // target dependencies
  .product(name: "CometChatCallsSDK", package: "calls-sdk-ios"),
  ```
- **Update SwiftUI type, parameter, slot-modifier and style-property names to the UIKit toolkit's names.** For example, `CometChatConversationsStyle` is now `ConversationsStyle` and `CometChatCallButtonsStyle` is now `CallButtonStyle`:

  ```swift
  // Before
  CometChatConversations(style: CometChatConversationsStyle())
  // After
  CometChatConversations(style: ConversationsStyle())
  ```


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

