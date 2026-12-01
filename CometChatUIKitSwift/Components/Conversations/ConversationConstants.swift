//
//  ConversationConstants.swift
//  
//
//  Created by Pushpsen Airekar on 20/12/22.
//

import Foundation

public enum ConversationConstants {
    
    static var you: String { "YOU".localize() }
    static var tryAgain: String { "TRY_AGAIN".localize() }
    static var cancel: String { "CANCEL".localize() }
    static var searchText: String { "SEARCH".localize() }
    static var chats: String { "CHATS".localize() }
    static var delete: String { "DELETE_MESSAGE".localize() }
    static var deleteConversationMessage: String { "DELETE_CONVERSATION_MESSAGE".localize() }
    static var deleteConversation: String { "DELETE_CONVERSATION".localize() }
    static var typingText: String { "TYPING".localize() }
    static var isTyping: String { "IS_TYPING".localize() }
    static var inAThread: String { "IN_A_THREAD".localize() }
    static var thisMessageDeleted: String { "MESSAGE_WAS_DELETED".localize() }
    static var messageImage: String { "MESSAGE_IMAGE".localize() }
    static var messageVideo: String { "MESSAGE_VIDEO".localize() }
    static var messageAudio: String { "MESSAGE_AUDIO".localize() }
    static var messageFile: String { "MESSAGE_FILE".localize() }
    static var customMessageLocation: String { "CUSTOM_MESSAGE_LOCATION".localize() }
    static var customMessagePoll: String { "CUSTOM_MESSAGE_POLL".localize() }
    static var customMessageSticker: String { "CUSTOM_MESSAGE_STICKER".localize() }
    static var customMessageWhiteboard: String { "CUSTOM_MESSAGE_WHITEBOARD".localize() }
    static var customMessageDocument: String { "CUSTOM_MESSAGE_DOCUMENT".localize() }
    static var hasIntiatedGroupAudioCall: String { "HAS_INITIATED_GROUP_AUDIO_CALL".localize() }
    static var hasIntiatedGroupCall: String { "HAS_INITIATED_GROUP_VIDEO_CALL".localize() }
    static var youInitiatedGroupCall: String { "YOU_INITIATED_GROUP_VIDEO_CALL".localize() }
    static var youInitiatedGroupAudioCall: String { "YOU_INITIATED_GROUP_AUDIO_CALL".localize() }
    static var hasSentACall: String { "HAS_SENT_A_CALL".localize() }
    static var cardMessage: String { "CARD_MESSAGE".localize() }
    static var formMessage: String { "FORM_MESSAGE".localize() }
    static var schedulerMessage: String { "SCHEDULER_MESSAGE".localize() }
    static var notSupportedMessage: String { "MESSAGE_NOT_SUPPORTED".localize() }

    // Pin conversation. A wire value, not display copy — never localize this.
    /// `pinnedBy` value marking an admin-global pin. A user cannot unpin one, so the
    /// unpin affordance is suppressed when a conversation carries it.
    static let systemPinner = "app_system"

    static var pinConversation: String { "PIN_CONVERSATION".localize() }
    static var unpinConversation: String { "UNPIN_CONVERSATION".localize() }
    static var conversationPinned: String { "CONVERSATION_PINNED".localize() }
    static var conversationUnpinned: String { "CONVERSATION_UNPINNED".localize() }
    static var pinnedConversationsLimitReached: String { "PINNED_CONVERSATIONS_LIMIT_REACHED".localize() }
    static var pinConversationFailed: String { "PIN_CONVERSATION_FAILED".localize() }
    static var pinConversationNotAvailable: String { "PIN_CONVERSATION_NOT_AVAILABLE".localize() }
    static var pinConversationPermissionDenied: String { "PIN_CONVERSATION_PERMISSION_DENIED".localize() }
    static var pinnedIndicator: String { "PINNED".localize() }

}
