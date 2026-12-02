import Foundation

/// Strings owned by L2's mapper.
///
/// These live here rather than in L1 because they are *mapping* decisions — what
/// a deleted message reads as, how our own messages are prefixed. L1 renders the
/// resulting text and has no opinion about it.
enum CometChatCoreStrings {
    static let messageDeleted     = localized("conversation.message_deleted")
    static let you                = localized("conversation.you")
    static let customMessage      = localized("conversation.custom_message")
    static let interactiveMessage = localized("conversation.interactive_message")
    static let callMessage        = localized("conversation.call_message")
    static let mediaImage         = localized("conversation.media.image")
    static let mediaVideo         = localized("conversation.media.video")
    static let mediaAudio         = localized("conversation.media.audio")
    static let mediaFile          = localized("conversation.media.file")
    // Media previews — Android `cometchat_n_images` / `_videos` / `_audio` / `_files`.
    static let imagesCount        = localized("message.preview.n_images")
    static let videosCount        = localized("message.preview.n_videos")
    static let audioCount         = localized("message.preview.n_audio")
    static let filesCount         = localized("message.preview.n_files")
    // The composer's edit and reply previews — Android's keys (`DefaultReplyPreview.kt`,
    // `DefaultEditPreview.kt`).
    static let youTitle                = localized("cometchat_you")
    static let thisMessageDeleted      = localized("cometchat_this_message_deleted")
    static let messageImage            = localized("cometchat_message_image")
    static let messageVideo            = localized("cometchat_message_video")
    static let messageAudio            = localized("cometchat_message_audio")
    static let messageDocument         = localized("cometchat_message_document")
    static let poll                    = localized("cometchat_poll")
    static let messageSticker          = localized("cometchat_message_sticker")
    static let messageLocation         = localized("cometchat_message_location")
    static let collaborativeWhiteboard = localized("cometchat_collaborative_whiteboard")
    static let meeting                 = localized("cometchat_meeting")
    static let messageCard             = localized("cometchat_message_card")
    static let edit                    = localized("cometchat_edit")

    // The conversation list's preview line. Each one forwards to the public accessor in
    // `CometChatStrings+Conversations.swift`, where the Android key and cite live — so the
    // mapper reads one holder and there is still only one definition per string.
    static var startConversationHint: String { CometChatStrings.startConversationHint }
    static var messageTypeNotSupported: String { CometChatStrings.messageTypeNotSupported }
    static var aiAgentMessage: String { CometChatStrings.aiAgentMessage }
    static var messageGif: String { CometChatStrings.messageGif }
    static var messagePoll: String { CometChatStrings.messagePoll }
    static var messageCollaborativeDocument: String { CometChatStrings.messageCollaborativeDocument }
    static var messageCollaborativeWhiteboard: String { CometChatStrings.messageCollaborativeWhiteboard }
    static func meetingInitiatedByYou(_ who: String) -> String {
        CometChatStrings.meetingInitiatedByYou(who)
    }
    static func meetingInitiatedByOthers(_ who: String) -> String {
        CometChatStrings.meetingInitiatedByOthers(who)
    }
    static var actionJoined: String { CometChatStrings.actionJoined }
    static var actionLeft: String { CometChatStrings.actionLeft }
    static var actionKicked: String { CometChatStrings.actionKicked }
    static var actionBanned: String { CometChatStrings.actionBanned }
    static var actionUnbanned: String { CometChatStrings.actionUnbanned }
    static var actionAdded: String { CometChatStrings.actionAdded }
    static var actionMade: String { CometChatStrings.actionMade }
    static var scopeAdmin: String { CometChatStrings.scopeAdmin }
    static var scopeModerator: String { CometChatStrings.scopeModerator }
    static var scopeParticipant: String { CometChatStrings.scopeParticipant }
    static var call: String { CometChatStrings.call }
    static var callOutgoing: String { CometChatStrings.callOutgoing }
    static var callIncoming: String { CometChatStrings.callIncoming }
    static var callAccepted: String { CometChatStrings.callAccepted }
    static var callEnded: String { CometChatStrings.callEnded }
    static var callUnanswered: String { CometChatStrings.callUnanswered }
    static var callMissed: String { CometChatStrings.callMissed }
    static var callCancelled: String { CometChatStrings.callCancelled }
    static var callRejected: String { CometChatStrings.callRejected }
    static var callBusy: String { CometChatStrings.callBusy }

    private static func localized(_ key: String) -> String {
        String(localized: String.LocalizationValue(key), bundle: .module)
    }
}
