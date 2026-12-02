import CometChatPushNotificationsChat

// The Notification Service Extension: it runs when a push arrives, before the banner shows, and
// the Push SDK's base class does the work — delivery receipts, the sender's avatar, a campaign's
// image, text without markdown. It shares the App Group with the app (`CometChatExtensionGroupID`
// in its Info.plist).
//
// Links the Push SDK's Core and Chat products and nothing else: an extension runs under a memory
// ceiling that cannot carry the Calls SDK.
class NotificationService: CometChatNotificationServiceExtension {}
