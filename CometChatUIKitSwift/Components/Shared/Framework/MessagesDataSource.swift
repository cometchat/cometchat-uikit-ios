//
//  File.swift
//
//
//  Created by Pushpsen Airekar on 14/02/23.
//

import Foundation
import CometChatSDK
import UIKit
import CometChatCardsSwift

/// The innermost data source of the `DataSourceDecorator` chain.
///
/// Routing rule: a hook a decorator can override (bubbles, content views, bottom views,
/// option builders, templates) is called on the chain head, `ChatConfigurator.getDataSource()`,
/// never on `self`. Decoration is composition, so `self` here is always this innermost object:
/// a hook called on `self` skips every decorator above it, and extensions such as Message
/// Translation, Profanity / Data Masking, Thumbnail Generation and Link Preview stop applying.
///
/// The chain has no cycle: the head forwards inward to this builder, which calls back to the
/// head at most once more (content view → bubble), and every decorator override calls `super`.
/// The 2026-09 stack overflow (`EXC_BAD_ACCESS` in `__chkstk_darwin`) was frame size, not
/// recursion: bubble builders copied the 36-property `MessageBubbleStyle` per sub-style read.
/// The `AdditionalConfiguration` sub-style accessors fixed it; routing hooks to `self` (5.1.22
/// to 5.2.4) only bypassed the decorators (ENG-57765).
public class MessagesDataSource: DataSource {
    
    public func getFlagMessageOption(controller: UIViewController?) -> CometChatMessageOption {
        return CometChatMessageOption(id: MessageOptionConstants.reportMessage, title: "REPORT_MESSAGE".localize(), icon: AssetConstants.report)
    }

    public func getEditOption(controller: UIViewController?) -> CometChatMessageOption {
        return CometChatMessageOption(id: MessageOptionConstants.editMessage, title: "EDIT".localize(), icon: AssetConstants.edit)
    }
    
    public func getDeleteOption(controller: UIViewController?) -> CometChatMessageOption {
        
        var messageOptionStyle = MessageOptionStyle()
        messageOptionStyle.titleColor = CometChatTheme.errorColor
        messageOptionStyle.imageTintColor = CometChatTheme.errorColor
        
        return CometChatMessageOption(id: MessageOptionConstants.deleteMessage, title: "DELETE_MESSAGE".localize(), icon: AssetConstants.delete, style: messageOptionStyle)
    }
    
    public func getReplyOption(controller: UIViewController?) -> CometChatMessageOption {
        return CometChatMessageOption(id: MessageOptionConstants.reply, title: "REPLY".localize(), icon: AssetConstants.reply)
    }
    
    public func getShareOption(controller: UIViewController?) -> CometChatMessageOption {
        return CometChatMessageOption(id: MessageOptionConstants.shareMessage, title: "SHARE".localize(), icon: AssetConstants.share)
    }
    
    public func getMarkAsUnreadOption(controller: UIViewController?) -> CometChatMessageOption {
        return CometChatMessageOption(id: MessageOptionConstants.markMessageAsUnread, title: "MARK_AS_UNREAD".localize(), icon: AssetConstants.markAsUnread)
    }
    
    public func getMessagePrivatelyOption(controller: UIViewController?) -> CometChatMessageOption {
        return CometChatMessageOption(id: MessageOptionConstants.messagePrivately, title: "MESSAGE_PRIVATELY".localize(), icon: AssetConstants.privately)
    }
    
    public func getReplyInThreadOption(controller: UIViewController?) -> CometChatMessageOption {
        return CometChatMessageOption(id: MessageOptionConstants.replyInThread, title: "REPLY_IN_THREAD".localize(), icon: AssetConstants.thread)
    }

    /// Offered in both group and 1-1 conversations: subscribing applies to
    /// `receiverType: user` too, and unsubscribing genuinely suppresses the 1-1
    /// notification, so there is no receiver-type gate.
    ///
    /// Hidden on a reply, and never gated on `replyCount`: following a message with no
    /// replies yet is the point, whereas a subscription rooted at a reply id would create a
    /// thread row the user can never open.
    ///
    /// Both option sites call this rather than repeating the gates — the delete gates
    /// already drifted between the two.
    public func isThreadSubscriptionAvailable(messageObject: BaseMessage,
                                              additionalConfiguration: AdditionalConfiguration) -> Bool {
        CometChatUIKit.isThreadSubscriptionEnabled()
            && !additionalConfiguration.hideThreadSubscriptionOption
            && messageObject.parentMessageId == 0
    }

    /// Title and icon flip on the message's own flag — the single source of truth — so one
    /// option id covers both directions.
    public func getThreadSubscriptionOption(controller: UIViewController?, message: BaseMessage) -> CometChatMessageOption {
        let isSubscribed = message.threadSubscribed
        return CometChatMessageOption(
            id: MessageOptionConstants.threadSubscription,
            title: isSubscribed ? "THREAD_UNSUBSCRIBE".localize() : "THREAD_SUBSCRIBE".localize(),
            icon: isSubscribed ? AssetConstants.unfollowThread : AssetConstants.followThread
        )
    }
    
    /// Pin and save share one eligibility rule, so both option sites call this rather
    /// than repeating the gates — the delete gates already drifted between the two.
    /// Pin is additionally scope-gated; save is per-user and never is.
    public func getPinSaveOptions(messageObject: BaseMessage,
                                  controller: UIViewController?,
                                  group: Group?,
                                  additionalConfiguration: AdditionalConfiguration) -> [CometChatMessageOption] {
        var options = [CometChatMessageOption]()

        // Action messages are system chrome, not user content.
        guard messageObject.messageCategory != .action else { return options }
        // Nothing to point at once the message is gone, unsent, or still under review.
        guard messageObject.deletedAt == 0.0 else { return options }
        guard messageObject.metaData?["error"] as? Bool != true else { return options }
        guard !MessageUtils.isMessageModerationPending(message: messageObject) else { return options }
        // An id is only assigned once the server accepts the message.
        guard messageObject.id > 0 else { return options }

        if additionalConfiguration.enablePinMessage,
           !additionalConfiguration.hidePinMessageOption,
           CometChat.isPinMessageEnabled(),
           GroupMembersUtils.allowPinMessage(group: group) {
            options.append(getPinMessageOption(controller: controller, message: messageObject))
        }

        if additionalConfiguration.enableSaveMessage,
           !additionalConfiguration.hideSaveMessageOption,
           CometChat.isSaveMessageEnabled() {
            options.append(getSaveMessageOption(controller: controller, message: messageObject))
        }

        return options
    }

    /// Title, icon and id all flip on the current state, so pin and unpin arrive at
    /// `onItemClick` as distinct ids and the handler never has to re-derive intent.
    public func getPinMessageOption(controller: UIViewController?, message: BaseMessage) -> CometChatMessageOption {
        let isPinned = MessageUtils.isPinned(message: message)
        return CometChatMessageOption(
            id: isPinned ? MessageOptionConstants.unpinMessage : MessageOptionConstants.pinMessage,
            title: isPinned ? "UNPIN_MESSAGE".localize() : "PIN_MESSAGE".localize(),
            icon: isPinned ? AssetConstants.unpinMessage : AssetConstants.pinMessage
        )
    }

    public func getSaveMessageOption(controller: UIViewController?, message: BaseMessage) -> CometChatMessageOption {
        let isSaved = MessageUtils.isSaved(message: message)
        return CometChatMessageOption(
            id: isSaved ? MessageOptionConstants.unsaveMessage : MessageOptionConstants.saveMessage,
            title: isSaved ? "UNSAVE_MESSAGE".localize() : "SAVE_MESSAGE".localize(),
            icon: isSaved ? AssetConstants.unsaveMessage : AssetConstants.saveMessage
        )
    }

    public func getReplyToMessageOption(controller: UIViewController?) -> CometChatMessageOption {
        return CometChatMessageOption(id: MessageOptionConstants.replyMessage, title: "REPLY_TO_MESSAGE".localize(), icon: AssetConstants.reply)
    }
    
    public func getCopyOption(controller: UIViewController?) -> CometChatMessageOption {
        return CometChatMessageOption(id: MessageOptionConstants.copyMessage, title: "COPY".localize(), icon: AssetConstants.copy)
    }
    
    public func getForwardOption(controller: UIViewController?) -> CometChatMessageOption {
        return CometChatMessageOption(id: MessageOptionConstants.forwardMessage, title: "FORWARD_MESSAGE".localize(), icon: AssetConstants.forward)
    }
    
    public func getInformationOption(controller: UIViewController?) -> CometChatMessageOption {
        return CometChatMessageOption(id: MessageOptionConstants.messageInformation, title: "INFO".localize(), icon: AssetConstants.messageInfo)
    }
    
    public func isSentByMe(loggedInUser: User, message: BaseMessage) -> Bool {
        return loggedInUser.uid == message.sender?.uid;
    }
    
    public func getTextMessageOptions(loggedInUser: CometChatSDK.User, messageObject: CometChatSDK.BaseMessage, controller: UIViewController?, group: Group?, additionalConfiguration: AdditionalConfiguration) -> [CometChatMessageOption]? {
        
        let isSentByMe = isSentByMe(loggedInUser: loggedInUser, message: messageObject)
        let isGroupOwner = group?.owner == loggedInUser.uid
        var messageOptions = [CometChatMessageOption]()
        
        // For RBAC permission denied errors, return empty options (no context menu)
        // Only apply to actual messages, not action messages (like "user added to group")
        if let metaData = messageObject.metaData, metaData["rbac_permission_denied"] as? Bool == true, messageObject.messageCategory == .message {
            return messageOptions
        }
        
        if MessageUtils.isMessageModerationDisapproved(message: messageObject) {
            if !additionalConfiguration.hideCopyMessageOption {
                messageOptions.append(getCopyOption(controller: controller))
            }
            if (isSentByMe || group?.scope == .admin || group?.scope == .moderator || isGroupOwner) &&
                !additionalConfiguration.hideDeleteMessageOption {
                messageOptions.append(getDeleteOption(controller: controller))
            }
            return messageOptions
        }
        
        if !additionalConfiguration.hideReplyMessageOption{
            messageOptions.append(getReplyToMessageOption(controller: controller))
        }
        
        if (messageObject.parentMessageId == 0) && !additionalConfiguration.hideReplyInThreadOption {
            messageOptions.append(getReplyInThreadOption(controller: controller))
        }

        // Deliberately not gated on parentMessageId: a thread reply is pinnable and
        // savable, unlike thread subscription which is rooted at the parent.
        messageOptions.append(contentsOf: getPinSaveOptions(messageObject: messageObject,
                                                            controller: controller,
                                                            group: group,
                                                            additionalConfiguration: additionalConfiguration))

        if isThreadSubscriptionAvailable(messageObject: messageObject,
                                         additionalConfiguration: additionalConfiguration) {
            messageOptions.append(getThreadSubscriptionOption(controller: controller, message: messageObject))
        }

        if isMessageCategory(message: messageObject) && !additionalConfiguration.hideShareMessageOption {
            messageOptions.append(getShareOption(controller: controller))
        }
        
        if additionalConfiguration.showMarkAsUnreadOption && !isSentByMe && messageObject.parentMessageId <= 0 {
            messageOptions.append(getMarkAsUnreadOption(controller: controller))
        }
        
        if !additionalConfiguration.hideCopyMessageOption{
            messageOptions.append(getCopyOption(controller: controller))
        }
        
        if (isSentByMe || group?.scope == .admin || group?.scope == .moderator || isGroupOwner) && !additionalConfiguration.hideEditMessageOption {
            messageOptions.append(getEditOption(controller: controller))
        }
        
        if isSentByMe && !additionalConfiguration.hideMessageInfoOption {
            messageOptions.append(getInformationOption(controller: controller))
        }
        
        if (isSentByMe || group?.scope == .admin || group?.scope == .moderator || isGroupOwner) && !additionalConfiguration.hideDeleteMessageOption  {
            messageOptions.append(getDeleteOption(controller: controller))
        }
        
        if (group != nil && !isSentByMe) && !additionalConfiguration.hideMessagePrivatelyOption {
            messageOptions.append(getMessagePrivatelyOption(controller: controller))
        }
        
        if isSentByMe && (messageObject.metaData?["error"] as? Bool == true){
            return nil
        }
        
        if !isSentByMe && !additionalConfiguration.hideFlagMessageOption && messageObject.messageCategory == .message && FlagReasonsManager.shared.flagReasons.count > 0{
            messageOptions.append(getFlagMessageOption(controller: controller))
        }
        
        return messageOptions
    }
    
    public func getImageMessageOptions(loggedInUser: CometChatSDK.User, messageObject: CometChatSDK.BaseMessage, controller: UIViewController?, group: Group?, additionalConfiguration: AdditionalConfiguration) -> [CometChatMessageOption]? {
        var messageOptions = [CometChatMessageOption]()
        messageOptions.append(contentsOf: ChatConfigurator.getDataSource().getCommonOptions(loggedInUser: loggedInUser, messageObject: messageObject, controller: controller, group: group, additionalConfiguration: additionalConfiguration))
        return messageOptions
    }
    
    public func getVideoMessageOptions(loggedInUser: CometChatSDK.User, messageObject: CometChatSDK.BaseMessage, controller: UIViewController?, group: Group?, additionalConfiguration: AdditionalConfiguration) -> [CometChatMessageOption]? {
        var messageOptions = [CometChatMessageOption]()
        messageOptions.append(contentsOf: ChatConfigurator.getDataSource().getCommonOptions(loggedInUser: loggedInUser, messageObject: messageObject, controller: controller, group: group, additionalConfiguration: additionalConfiguration))
        return messageOptions
    }
    
    public func getAudioMessageOptions(loggedInUser: CometChatSDK.User, messageObject: CometChatSDK.BaseMessage, controller: UIViewController?, group: Group?, additionalConfiguration: AdditionalConfiguration) -> [CometChatMessageOption]? {
        var messageOptions = [CometChatMessageOption]()
        messageOptions.append(contentsOf: ChatConfigurator.getDataSource().getCommonOptions(loggedInUser: loggedInUser, messageObject: messageObject, controller: controller, group: group, additionalConfiguration: additionalConfiguration))
        return messageOptions
    }
    
    public func getFileMessageOptions(loggedInUser: CometChatSDK.User, messageObject: CometChatSDK.BaseMessage, controller: UIViewController?, group: Group?, additionalConfiguration: AdditionalConfiguration) -> [CometChatMessageOption]? {
        var messageOptions = [CometChatMessageOption]()
        messageOptions.append(contentsOf: ChatConfigurator.getDataSource().getCommonOptions(loggedInUser: loggedInUser, messageObject: messageObject, controller: controller, group: group, additionalConfiguration: additionalConfiguration))
        return messageOptions
    }
    
    public func getDeleteMessageBubble(messageObject: CometChatSDK.BaseMessage, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        
        let isLoggedInUser = messageObject.sender?.uid == LoggedInUserInformation.getUID()
        let deleteBubbleStyle = additionalConfiguration?.deleteBubbleStyle(isLoggedInUser)
        
        let deleteBubble = CometChatDeleteBubble()
        if let deleteBubbleStyle { deleteBubble.style = deleteBubbleStyle }
        return deleteBubble
    }
    
    public func getGroupActionBubble(messageObject: CometChatSDK.BaseMessage, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        let isLoggedIn = (messageObject.sender?.uid == LoggedInUserInformation.getUID())
        let actionBubbleStyle = additionalConfiguration?.actionBubbleStyle
        let view = CometChatGroupActionBubble()
        view.set(messageObject: messageObject)
        if let style = actionBubbleStyle{ view.style = style}
        return view
    }
    
    public func getBottomView(message: CometChatSDK.BaseMessage, controller: UIViewController?, alignment: MessageBubbleAlignment, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        return UIStackView()
    }
    
    public func getTextMessageTemplate() -> CometChatMessageTemplate {
        self.getTextMessageTemplate(additionalConfiguration: nil)
    }
    
    public func getTextMessageTemplate(additionalConfiguration: AdditionalConfiguration?) -> CometChatMessageTemplate {
        return CometChatMessageTemplate(category: MessageCategoryConstants.message, type: MessageTypeConstants.text, contentView: { message, alignment, controller in
            guard let textMessage = message as? TextMessage else { return UIView() }
            if (textMessage.deletedAt != 0.0) {
                if let deletedBubble = self.getDeleteMessageBubble(messageObject: textMessage, additionalConfiguration: additionalConfiguration) {
                    return deletedBubble
                }
            }
            return ChatConfigurator.getDataSource().getTextMessageContentView(message: textMessage, controller: controller, alignment: alignment, style: TextBubbleStyle(), additionalConfiguration: additionalConfiguration)
            
        }, bubbleView: nil, headerView: nil, footerView: nil) { message, alignment, controller in
            guard let textMessage = message as? TextMessage else { return nil }
            return ChatConfigurator.getDataSource().getBottomView(message: textMessage, controller: controller, alignment: alignment, additionalConfiguration: additionalConfiguration)
        } options: { message, group, controller in
            guard let textMessage = message as? TextMessage , let user = LoggedInUserInformation.getUser() else { return [] }
            return ChatConfigurator.getDataSource().getMessageOptions(loggedInUser: user, messageObject: textMessage, controller: controller, group: group, additionalConfiguration: additionalConfiguration ?? AdditionalConfiguration())
        }

    }
    
    public func getAIAssistantMessageTemplate(additionalConfiguration: AdditionalConfiguration?) -> CometChatMessageTemplate {
        return CometChatMessageTemplate(category: MessageCategoryConstants.agentic, type: MessageTypeConstants.assistant, contentView: { message, alignment, controller in
            guard let aiMessage = message as? AIAssistantMessage else { return UIView() }
            if (aiMessage.deletedAt != 0.0) {
                if let deletedBubble = self.getDeleteMessageBubble(messageObject: aiMessage, additionalConfiguration: additionalConfiguration) {
                    return deletedBubble
                }
            }
            return ChatConfigurator.getDataSource().getAIAssistantMessageContentView(message: aiMessage, controller: controller, alignment: alignment, style: AIAssistantBubbleStyle(), additionalConfiguration: additionalConfiguration)
            
        }, bubbleView: nil, headerView: nil, footerView: nil) { message, alignment, controller in
            guard let textMessage = message as? TextMessage else { return nil }
            return ChatConfigurator.getDataSource().getBottomView(message: textMessage, controller: controller, alignment: alignment, additionalConfiguration: additionalConfiguration)
        } options: { message, group, controller in
            // In group context, provide copy-only action for agent messages
            if group != nil, let aiMessage = message as? AIAssistantMessage, !aiMessage.text.isEmpty {
                return [CometChatMessageOption(id: MessageOptionConstants.copyMessage, title: "COPY".localize(), icon: AssetConstants.copy)]
            }
            return []
        }
    }
    
    public func getTextMessageContentView(message: TextMessage, controller: UIViewController?, alignment: MessageBubbleAlignment, style: TextBubbleStyle?, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        return ChatConfigurator.getDataSource().getTextMessageBubble(messageText: message.text, message: message, controller: controller, alignment: alignment, style: style, additionalConfiguration: additionalConfiguration)
    }
    
    public func getAIAssistantMessageContentView(message: AIAssistantMessage, controller: UIViewController?, alignment: MessageBubbleAlignment, style: AIAssistantBubbleStyle?, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        return ChatConfigurator.getDataSource().getAIAssistantMessageBubble(messageText: message.text, message: message, controller: controller, alignment: alignment, style: style, additionalConfiguration: additionalConfiguration)
    }
    
    
    public func getAudioMessageTemplate(additionalConfiguration: AdditionalConfiguration?) -> CometChatMessageTemplate {
        return CometChatMessageTemplate(category: MessageCategoryConstants.message, type: MessageTypeConstants.audio, contentView: { message, alignment, controller in
            guard let mediaMessage = message as? MediaMessage else { return UIView() }
            if (mediaMessage.deletedAt != 0.0) {
                if let deletedBubble = self.getDeleteMessageBubble(messageObject: mediaMessage, additionalConfiguration: additionalConfiguration) {
                    return deletedBubble
                }
            }
            return ChatConfigurator.getDataSource().getAudioMessageContentView(message: mediaMessage, controller: controller, alignment: alignment, style: AudioBubbleStyle(), additionalConfiguration: additionalConfiguration)
            
        }, bubbleView: nil, headerView: nil, footerView: nil) { message, alignment, controller in
            guard let mediaMessage = message as? MediaMessage else { return nil }
            return ChatConfigurator.getDataSource().getBottomView(message: mediaMessage, controller: controller, alignment: alignment, additionalConfiguration: additionalConfiguration)
        } options: { message, group, controller in
            guard let mediaMessage = message as? MediaMessage , let user = LoggedInUserInformation.getUser() else {return [] }
            return ChatConfigurator.getDataSource().getMessageOptions(loggedInUser: user, messageObject: mediaMessage, controller: controller, group: group, additionalConfiguration: additionalConfiguration ?? AdditionalConfiguration())
        }

    }
    
    public func getAudioMessageContentView(message: CometChatSDK.MediaMessage, controller: UIViewController?, alignment: MessageBubbleAlignment, style: AudioBubbleStyle?, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        // A recorded voice note keeps the classic single audio bubble; picked audio
        // files render with the new AudiosBubble. The cross-platform contract is
        // metaData.audioType == "voice_note"; the legacy Bool key is still honored.
        let isVoiceNote = (message.metaData?["audioType"] as? String) == "voice_note"
            || (message.metaData?["voiceNote"] as? Bool == true)
        if !isVoiceNote && useNewAttachmentBubbles(message, additionalConfiguration) {
            return getAudiosBubbleContentView(message: message, controller: controller)
        }
        return ChatConfigurator.getDataSource().getAudioMessageBubble(audioUrl: message.attachment?.fileUrl, title: message.attachment?.fileName, message: message, controller: controller, style: style, additionalConfiguration: additionalConfiguration)
    }
    
    /// Kept registered on purpose after the form bubble's retirement: form messages still
    /// arrive from other platforms, and this template renders them as a "message type not
    /// supported" bubble (see `getFormBubble`) instead of a blank or unhandled row.
    /// `FormBubbleStyle` stays too — the form-field elements still read it.
    public func getFormMessageTemplate(additionalConfiguration: AdditionalConfiguration?) -> CometChatMessageTemplate {
        return CometChatMessageTemplate(category: MessageCategoryConstants.interactive, type: MessageTypeConstants.form, contentView: { message, alignment, controller in
            guard let formMessage = message as? FormMessage else { return UIView() }
            if (formMessage.deletedAt != 0.0) {
                if let deletedBubble = self.getDeleteMessageBubble(messageObject: formMessage, additionalConfiguration: additionalConfiguration) {
                    return deletedBubble
                }
            }
            return ChatConfigurator.getDataSource().getFormMessageContentView(message: formMessage, controller: controller, alignment: alignment, style: FormBubbleStyle(), additionalConfiguration: additionalConfiguration)
            
        }, bubbleView: nil, headerView: nil, footerView: nil) { message, alignment, controller in
            guard let formMessage = message as? FormMessage else { return nil }
            return ChatConfigurator.getDataSource().getBottomView(message: formMessage, controller: controller, alignment: alignment, additionalConfiguration: additionalConfiguration)
        } options: { message, group, controller in
            guard let formMessage = message as? FormMessage , let user = LoggedInUserInformation.getUser() else {return [] }
            return ChatConfigurator.getDataSource().getMessageOptions(loggedInUser: user, messageObject: formMessage, controller: controller, group: group, additionalConfiguration: additionalConfiguration ?? AdditionalConfiguration())
        }

    }
    
    public func getSchedulerMessageTemplate(additionalConfiguration: AdditionalConfiguration?) -> CometChatMessageTemplate {
        return CometChatMessageTemplate(category: MessageCategoryConstants.interactive, type: MessageTypeConstants.scheduler, contentView: { message, alignment, controller in
            guard let meetingMessage = message as? SchedulerMessage else { return UIView() }
            if (meetingMessage.deletedAt != 0.0) {
                if let deletedBubble = self.getDeleteMessageBubble(messageObject: meetingMessage, additionalConfiguration: additionalConfiguration) {
                    return deletedBubble
                }
            }
            return ChatConfigurator.getDataSource().getSchedulerBubble(message: meetingMessage, controller: controller, alignment: alignment, style: SchedulerBubbleStyle(), additionalConfiguration: additionalConfiguration)
        }, bubbleView: nil, headerView: nil, footerView: nil, bottomView: { message, alignment, controller in
            guard let cardMessage = message as? CardMessage else { return nil }
            return ChatConfigurator.getDataSource().getBottomView(message: cardMessage, controller: controller, alignment: alignment, additionalConfiguration: additionalConfiguration)
        }, options: { message, group, controller in
            guard let meetingMessage = message as? SchedulerMessage , let user = LoggedInUserInformation.getUser() else {return [] }
            return ChatConfigurator.getDataSource().getMessageOptions(loggedInUser: user, messageObject: meetingMessage, controller: controller, group: group, additionalConfiguration: additionalConfiguration ?? AdditionalConfiguration())
        })
    }
    
    public func getCardMessageTemplate(additionalConfiguration: AdditionalConfiguration?) -> CometChatMessageTemplate {
        return CometChatMessageTemplate(category: MessageCategoryConstants.interactive, type: MessageTypeConstants.card, contentView: { message, alignment, controller in
            guard let cardMessage = message as? CardMessage else { return UIView() }
            if (cardMessage.deletedAt != 0.0) {
                if let deletedBubble = self.getDeleteMessageBubble(messageObject: cardMessage, additionalConfiguration: additionalConfiguration) {
                    return deletedBubble
                }
            }
            return ChatConfigurator.getDataSource().getCardMessageContentView(message: cardMessage, controller: controller, alignment: alignment, style: CardBubbleStyle(), additionalConfiguration: additionalConfiguration)
            
        }, bubbleView: nil, headerView: nil, footerView: nil) { message, alignment, controller in
            guard let cardMessage = message as? CardMessage else { return nil }
            return ChatConfigurator.getDataSource().getBottomView(message: cardMessage, controller: controller, alignment: alignment, additionalConfiguration: additionalConfiguration)
        } options: { message, group, controller in
            guard let cardMessage = message as? CardMessage , let user = LoggedInUserInformation.getUser() else {return [] }
            return ChatConfigurator.getDataSource().getMessageOptions(loggedInUser: user, messageObject: cardMessage, controller: controller, group: group, additionalConfiguration: additionalConfiguration ?? AdditionalConfiguration())
        }

    }
    
    public func getFormMessageContentView(message: FormMessage, controller: UIViewController?, alignment: MessageBubbleAlignment, style: FormBubbleStyle?, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        return ChatConfigurator.getDataSource().getFormBubble(message: message, controller: controller, alignment: alignment, style: style, additionalConfiguration: additionalConfiguration)
        
    }
    
    public func getSchedulerContentView(message: SchedulerMessage, controller: UIViewController?, alignment: MessageBubbleAlignment, style: SchedulerBubbleStyle?, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        return ChatConfigurator.getDataSource().getSchedulerBubble(message: message, controller: controller, alignment: alignment, style: style, additionalConfiguration: additionalConfiguration)
    }
    
    public func getCardMessageContentView(message: CardMessage, controller: UIViewController?, alignment: MessageBubbleAlignment, style: CardBubbleStyle?, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        return ChatConfigurator.getDataSource().getCardBubble(message: message, controller: controller, alignment: alignment, style: style, additionalConfiguration: additionalConfiguration)
        
    }
    
    /// Template for developer card messages (SDK's CardMessage with category "card").
    /// Uses a sentinel type "developer_card" to avoid collisions with the interactive "card" type.
    public func getDeveloperCardMessageTemplate(additionalConfiguration: AdditionalConfiguration?) -> CometChatMessageTemplate {
        return CometChatMessageTemplate(category: MessageCategoryConstants.card, type: "developer_card", contentView: { message, alignment, controller in
            guard let cardMessage = message as? CometChatSDK.CardMessage else { return UIView() }
            if (cardMessage.deletedAt != 0.0) {
                if let deletedBubble = self.getDeleteMessageBubble(messageObject: cardMessage, additionalConfiguration: additionalConfiguration) {
                    return deletedBubble
                }
            }
            let bubble = CometChatCardBubble()
            bubble.set(cardMessage: cardMessage)
            return bubble
            
        }, bubbleView: nil, headerView: nil, footerView: nil) { message, alignment, controller in
            guard let message = message else { return nil }
            return ChatConfigurator.getDataSource().getBottomView(message: message, controller: controller, alignment: alignment, additionalConfiguration: additionalConfiguration)
        } options: { message, group, controller in
            guard let message = message, let user = LoggedInUserInformation.getUser() else { return [] }
            return ChatConfigurator.getDataSource().getCommonOptions(loggedInUser: user, messageObject: message, controller: controller, group: group, additionalConfiguration: additionalConfiguration ?? AdditionalConfiguration())
        }
    }
    
    public func getVideoMessageTemplate(additionalConfiguration: AdditionalConfiguration?) -> CometChatMessageTemplate {
        return CometChatMessageTemplate(category: MessageCategoryConstants.message, type: MessageTypeConstants.video, contentView: { message, alignment, controller in
            guard let mediaMessage = message as? MediaMessage else { return UIView() }
            if (mediaMessage.deletedAt != 0.0) {
                if let deletedBubble = self.getDeleteMessageBubble(messageObject: mediaMessage, additionalConfiguration: additionalConfiguration) {
                    return deletedBubble
                }
            }
            return ChatConfigurator.getDataSource().getVideoMessageContentView(message: mediaMessage, controller: controller, alignment: alignment, style: VideoBubbleStyle(), additionalConfiguration: additionalConfiguration)
            
        }, bubbleView: nil, headerView: nil, footerView: nil) { message, alignment, controller in
            guard let mediaMessage = message as? MediaMessage else { return nil }
            return ChatConfigurator.getDataSource().getBottomView(message: mediaMessage, controller: controller, alignment: alignment, additionalConfiguration: additionalConfiguration)
        } options: { message, group, controller in
            guard let mediaMessage = message as? MediaMessage , let user = LoggedInUserInformation.getUser() else { return [] }
            return ChatConfigurator.getDataSource().getMessageOptions(loggedInUser: user, messageObject: mediaMessage, controller: controller, group: group, additionalConfiguration: additionalConfiguration ?? AdditionalConfiguration())
        }
    }
    
    public func getVideoMessageContentView(message: CometChatSDK.MediaMessage, controller: UIViewController?, alignment: MessageBubbleAlignment, style: VideoBubbleStyle?, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        if useNewAttachmentBubbles(message, additionalConfiguration) {
            return getMediaGridBubbleContentView(VideoBubble(), message: message, controller: controller)
        }
        return ChatConfigurator.getDataSource().getVideoMessageBubble(videoUrl: message.attachment?.fileUrl, thumbnailUrl: nil, message: message, controller: controller, style: style, additionalConfiguration: additionalConfiguration)
    }
    
    public func getImageMessageTemplate(additionalConfiguration: AdditionalConfiguration?) -> CometChatMessageTemplate {
        return CometChatMessageTemplate(category: MessageCategoryConstants.message, type: MessageTypeConstants.image, contentView: { message, alignment, controller in
            guard let mediaMessage = message as? MediaMessage else { return UIView() }
            if (mediaMessage.deletedAt != 0.0) {
                if let deletedBubble = self.getDeleteMessageBubble(messageObject: mediaMessage, additionalConfiguration: additionalConfiguration) {
                    return deletedBubble
                }
            }
            return ChatConfigurator.getDataSource().getImageMessageContentView(message: mediaMessage, controller: controller, alignment: alignment, style: ImageBubbleStyle(), additionalConfiguration: additionalConfiguration)
            
        }, bubbleView: nil, headerView: nil, footerView: nil) { message, alignment, controller in
            guard let mediaMessage = message as? MediaMessage else { return nil }
            return ChatConfigurator.getDataSource().getBottomView(message: mediaMessage, controller: controller, alignment: alignment, additionalConfiguration: additionalConfiguration)
        } options: { message, group, controller in
            guard let mediaMessage = message as? MediaMessage , let user = LoggedInUserInformation.getUser() else { return [] }
            return ChatConfigurator.getDataSource().getMessageOptions(loggedInUser: user, messageObject: mediaMessage, controller: controller, group: group, additionalConfiguration: additionalConfiguration ?? AdditionalConfiguration())
        }

    }
    
    public func getImageMessageContentView(message: CometChatSDK.MediaMessage, controller: UIViewController?, alignment: MessageBubbleAlignment, style: ImageBubbleStyle?, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        if useNewAttachmentBubbles(message, additionalConfiguration) {
            return getMediaGridBubbleContentView(ImagesBubble(), message: message, controller: controller)
        }
        return ChatConfigurator.getDataSource().getImageMessageBubble(imageUrl: message.attachment?.fileUrl, caption: message.caption, message: message, controller: controller, style: style, additionalConfiguration: additionalConfiguration)
    }

    /// Total attachments on the message.
    func galleryAttachmentCount(_ message: CometChatSDK.MediaMessage) -> Int {
        return message.attachments?.count ?? 0
    }

    /// Whether a media message should render with the new per-type batch bubbles.
    /// Gated by the `enableMultipleAttachments` flag (default true) and requires at
    /// least one attachment; when false, the deprecated single-attachment bubbles are
    /// used instead.
    func useNewAttachmentBubbles(_ message: CometChatSDK.MediaMessage, _ additionalConfiguration: AdditionalConfiguration?) -> Bool {
        let enabled = additionalConfiguration?.enableMultipleAttachments ?? true
        return enabled && galleryAttachmentCount(message) >= 1
    }

    /// Builds an image/video grid bubble (ImagesBubble or VideoBubble). Tapping any
    /// tile opens a fullscreen, swipeable viewer over the message's media.
    /// Per-attachment server-generated thumbnail URLs from the thumbnail-generation
    /// extension. Supports both the per-attachment shape (`attachments: [{url_small}]`)
    /// and the legacy single-attachment shape (`url_small` at the root → index 0).
    static func serverThumbnailURLs(for message: CometChatSDK.MediaMessage) -> [Int: String] {
        guard let injected = message.metaData?["@injected"] as? [String: Any],
              let extensions = injected["extensions"] as? [String: Any],
              let thumb = extensions["thumbnail-generation"] as? [String: Any] else { return [:] }
        var result: [Int: String] = [:]
        if let list = thumb["attachments"] as? [[String: Any]] {
            for (index, entry) in list.enumerated() {
                if let url = (entry["url_small"] as? String) ?? (entry["url_medium"] as? String) {
                    result[index] = url
                }
            }
        }
        if result.isEmpty, let url = (thumb["url_small"] as? String) ?? (thumb["url_medium"] as? String) {
            result[0] = url
        }
        return result
    }

    func getMediaGridBubbleContentView(_ bubble: CometChatMediaGridBubble, message: CometChatSDK.MediaMessage, controller: UIViewController?) -> UIView {
        if let controller = controller { bubble.set(controller: controller) }
        bubble.isOutgoing = LoggedInUserInformation.isLoggedInUser(uid: message.senderUid)
        bubble.messageId = message.id
        // Another user's link to a file on this device is never followed (iOS-SEC-1).
        bubble.set(attachments: MessageMediaTrust.attachments(of: message), caption: message.caption,
                   thumbnails: MessageMediaTrust.thumbnails(MessagesDataSource.serverThumbnailURLs(for: message), of: message))

        let mediaItems = bubble.mediaAttachments
        let messageId = message.id
        bubble.onMediaTap = { [weak controller, weak bubble] index, _ in
            guard let controller = controller, !mediaItems.isEmpty else { return }
            // Every tile — including a broken one (kind mismatch the viewer can't
            // render) — opens the fullscreen viewer at its index. A broken page shows
            // the black "no preview available" slide, identical to swiping to it, so
            // tapping and sliding stay consistent.
            let viewer = CometChatMediaViewer(mediaItems: mediaItems, startIndex: index)
            viewer.messageId = messageId
            // Opens in the direction of the list the bubble sits in, not the app's.
            if let host = bubble?.kitEnclosingHost {
                host.kitPresent(viewer, from: controller, animated: true)
            } else {
                controller.present(viewer, animated: true)
            }
        }
        return bubble
    }

    /// Builds an audios bubble (one inline player per audio-file attachment).
    func getAudiosBubbleContentView(message: CometChatSDK.MediaMessage, controller: UIViewController?) -> UIView {
        let bubble = AudiosBubble()
        if let controller = controller { bubble.set(controller: controller) }
        bubble.isOutgoing = LoggedInUserInformation.isLoggedInUser(uid: message.senderUid)
        // No kind pre-filter: the bubble itself gives OS-undecodable formats a
        // downloadable file card, so filtering here would silently drop them.
        bubble.set(attachments: MessageMediaTrust.attachments(of: message), caption: message.caption)
        return bubble
    }
   
    
    public func getGroupActionTemplate(additionalConfiguration: AdditionalConfiguration?) -> CometChatMessageTemplate {
        return CometChatMessageTemplate(category: MessageCategoryConstants.action, type: MessageTypeConstants.groupMember, contentView: { message, alignment, controller in
            guard let message = message else { return UIView() }
            return self.getGroupActionBubble(messageObject: message, additionalConfiguration: additionalConfiguration)
        }, bubbleView: nil, headerView: nil, footerView: nil, bottomView: nil, options: nil)
    }
    
    //Doubt: Why no view is building
    public func getDefaultMessageActionsTemplate(additionalConfiguration: AdditionalConfiguration?) -> CometChatMessageTemplate {
        return CometChatMessageTemplate(category: MessageCategoryConstants.action, type: MessageTypeConstants.message, contentView: nil, bubbleView: nil, headerView: nil, footerView: nil, bottomView: nil, options: nil)
    }
    
    public func getFileMessageTemplate(additionalConfiguration: AdditionalConfiguration?) -> CometChatMessageTemplate {
        return CometChatMessageTemplate(category: MessageCategoryConstants.message, type: MessageTypeConstants.file, contentView: { message, alignment, controller in
            guard let mediaMessage = message as? MediaMessage else { return UIView() }
            if (mediaMessage.deletedAt != 0.0) {
                if let deletedBubble = self.getDeleteMessageBubble(messageObject: mediaMessage, additionalConfiguration: additionalConfiguration) {
                    return deletedBubble
                }
            }
            return ChatConfigurator.getDataSource().getFileMessageContentView(message: mediaMessage, controller: controller, alignment: alignment, style: FileBubbleStyle(), additionalConfiguration: additionalConfiguration)
            
        }, bubbleView: nil, headerView: nil, footerView: nil) { message, alignment, controller in
            guard let mediaMessage = message as? MediaMessage else { return nil }
            return ChatConfigurator.getDataSource().getBottomView(message: mediaMessage, controller: controller, alignment: alignment, additionalConfiguration: additionalConfiguration)
        } options: { message, group, controller in
            guard let mediaMessage = message as? MediaMessage , let user = LoggedInUserInformation.getUser() else {return [] }
            return ChatConfigurator.getDataSource().getMessageOptions(loggedInUser: user, messageObject: mediaMessage, controller: controller, group: group, additionalConfiguration: additionalConfiguration ?? AdditionalConfiguration())
        }

    }
    
    public func getFileMessageContentView(message: CometChatSDK.MediaMessage, controller: UIViewController?, alignment: MessageBubbleAlignment, style: FileBubbleStyle?, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        if useNewAttachmentBubbles(message, additionalConfiguration) {
            let bubble = FilesBubble()
            if let controller = controller { bubble.set(controller: controller) }
            bubble.isOutgoing = LoggedInUserInformation.isLoggedInUser(uid: message.senderUid)
            // No kind pre-filter: legacy mixed-kind file messages, and files another
            // OS classifies as media (e.g. ogg sent from an old device, viewed where
            // it's decodable), must all render — every attachment gets a file card.
            bubble.set(attachments: MessageMediaTrust.attachments(of: message), caption: message.caption)
            return bubble
        }
        return ChatConfigurator.getDataSource().getFileMessageBubble(fileUrl: message.attachment?.fileUrl, fileMimeType: message.attachment?.fileMimeType, title: message.attachment?.fileName, id: message.id, message: message, controller: controller, style: style, additionalConfiguration: additionalConfiguration)
    }

    public func getAllMessageTemplates(additionalConfiguration: AdditionalConfiguration?) -> [CometChatMessageTemplate] {
        return [
            ChatConfigurator.getDataSource().getTextMessageTemplate(additionalConfiguration: additionalConfiguration),
            ChatConfigurator.getDataSource().getImageMessageTemplate(additionalConfiguration: additionalConfiguration),
            ChatConfigurator.getDataSource().getVideoMessageTemplate(additionalConfiguration: additionalConfiguration),
            ChatConfigurator.getDataSource().getAudioMessageTemplate(additionalConfiguration: additionalConfiguration),
            ChatConfigurator.getDataSource().getFileMessageTemplate(additionalConfiguration: additionalConfiguration),
            ChatConfigurator.getDataSource().getGroupActionTemplate(additionalConfiguration: additionalConfiguration),
            ChatConfigurator.getDataSource().getFormMessageTemplate(additionalConfiguration: additionalConfiguration),
            ChatConfigurator.getDataSource().getCardMessageTemplate(additionalConfiguration: additionalConfiguration),
            ChatConfigurator.getDataSource().getSchedulerMessageTemplate(additionalConfiguration: additionalConfiguration),
            ChatConfigurator.getDataSource().getAIAssistantMessageTemplate(additionalConfiguration: additionalConfiguration),
            ChatConfigurator.getDataSource().getDeveloperCardMessageTemplate(additionalConfiguration: additionalConfiguration)
        ]
    }
    
    public func getMessageTemplate(messageType: String, messageCategory: String, additionalConfiguration: AdditionalConfiguration?) -> CometChatMessageTemplate? {
        var template : CometChatMessageTemplate?
        if (messageCategory != MessageCategoryConstants.call) {
            // Developer card messages (category "card") have arbitrary types — resolve by category
            if messageCategory == MessageCategoryConstants.card {
                template = ChatConfigurator.getDataSource()
                    .getDeveloperCardMessageTemplate(additionalConfiguration: additionalConfiguration)
            } else {
            switch (messageType) {
            case MessageTypeConstants.text:
                template = ChatConfigurator.getDataSource()
                    .getTextMessageTemplate(additionalConfiguration: additionalConfiguration)
                
            case MessageTypeConstants.assistant:
                template = ChatConfigurator.getDataSource().getAIAssistantMessageTemplate(additionalConfiguration: additionalConfiguration)
                
            case MessageTypeConstants.image:
                template = ChatConfigurator.getDataSource()
                    .getImageMessageTemplate(additionalConfiguration: additionalConfiguration)
                
            case MessageTypeConstants.video:
                template = ChatConfigurator.getDataSource()
                    .getVideoMessageTemplate(additionalConfiguration: additionalConfiguration)
                
            case MessageTypeConstants.groupMember:
                template = ChatConfigurator.getDataSource()
                    .getGroupActionTemplate(additionalConfiguration: additionalConfiguration)
                
            case MessageTypeConstants.file:
                template = ChatConfigurator.getDataSource()
                    .getFileMessageTemplate(additionalConfiguration: additionalConfiguration)
                
            case MessageTypeConstants.audio:
                template = ChatConfigurator.getDataSource()
                    .getAudioMessageTemplate(additionalConfiguration: additionalConfiguration)
                
            case MessageTypeConstants.form:
                template = ChatConfigurator.getDataSource()
                    .getFormMessageTemplate(additionalConfiguration: additionalConfiguration)
                
            case MessageTypeConstants.card:
                template = ChatConfigurator.getDataSource()
                    .getCardMessageTemplate(additionalConfiguration: additionalConfiguration)
                default: break }
            }
        }
        return template
    }
    
    public func getMessageOptions(loggedInUser: CometChatSDK.User, messageObject: CometChatSDK.BaseMessage, controller: UIViewController?, group: Group?, additionalConfiguration: AdditionalConfiguration) -> [CometChatMessageOption]? {
        var options = [CometChatMessageOption]()
        if (messageObject.messageCategory == .message) {
            switch messageObject.messageType {
            case .text:
                options = ChatConfigurator.getDataSource().getTextMessageOptions(loggedInUser: loggedInUser, messageObject: messageObject, controller: controller, group: group, additionalConfiguration: additionalConfiguration) ?? []
                
            case .image:
                options = ChatConfigurator.getDataSource().getImageMessageOptions(loggedInUser: loggedInUser, messageObject: messageObject, controller: controller, group: group, additionalConfiguration: additionalConfiguration) ?? []
                
            case .video:
                options = ChatConfigurator.getDataSource().getVideoMessageOptions(loggedInUser: loggedInUser, messageObject: messageObject, controller: controller, group: group, additionalConfiguration: additionalConfiguration) ?? []
            case .audio:
                options = ChatConfigurator.getDataSource().getAudioMessageOptions(loggedInUser: loggedInUser, messageObject: messageObject, controller: controller, group: group, additionalConfiguration: additionalConfiguration) ?? []
            case .file:
                options = ChatConfigurator.getDataSource().getFileMessageOptions(loggedInUser: loggedInUser, messageObject: messageObject, controller: controller, group: group, additionalConfiguration: additionalConfiguration) ?? []
            case .custom:
                options = ChatConfigurator.getDataSource().getCommonOptions(loggedInUser: loggedInUser, messageObject: messageObject, controller: controller, group: group, additionalConfiguration: additionalConfiguration)
            case .groupMember: options = []
            @unknown default: break
            }
        }
        if let messageObject = messageObject as? InteractiveMessage, messageObject.messageCategory == .interactive {
            switch messageObject.type {
            case MessageTypeConstants.form, MessageTypeConstants.card, MessageTypeConstants.scheduler:
                options = ChatConfigurator.getDataSource().getCommonOptions(loggedInUser: loggedInUser, messageObject: messageObject, controller: controller, group: group, additionalConfiguration: additionalConfiguration)
            default: break
            }
        }
        // Developer card messages (category "card")
        if messageObject.messageCategory == .card {
            options = ChatConfigurator.getDataSource().getCommonOptions(loggedInUser: loggedInUser, messageObject: messageObject, controller: controller, group: group, additionalConfiguration: additionalConfiguration)
        }
        return options
    }
    
    public func getCommonOptions(loggedInUser: CometChatSDK.User, messageObject: CometChatSDK.BaseMessage, controller: UIViewController?, group: Group?, additionalConfiguration: AdditionalConfiguration) -> [CometChatMessageOption] {
        var options = [CometChatMessageOption]()
        let isSentByMe = isSentByMe(loggedInUser: loggedInUser, message: messageObject)
        
        // For RBAC permission denied errors, return empty options (no context menu)
        // Only apply to actual messages, not action messages (like "user added to group")
        if let metaData = messageObject.metaData, metaData["rbac_permission_denied"] as? Bool == true, messageObject.messageCategory == .message {
            return options
        }
        
        if MessageUtils.isMessageModerationDisapproved(message: messageObject) {
            if (isSentByMe || group?.scope == .admin || group?.scope == .moderator) &&
                !additionalConfiguration.hideDeleteMessageOption {
                options.append(getDeleteOption(controller: controller))
            }
            return options
        }
        
        if !additionalConfiguration.hideReplyMessageOption {
            options.append(getReplyToMessageOption(controller: controller))
        }
        
        if additionalConfiguration.showMarkAsUnreadOption && !isSentByMe && messageObject.parentMessageId <= 0 {
            options.append(getMarkAsUnreadOption(controller: controller))
        }
        
        if (messageObject.parentMessageId == 0) && !additionalConfiguration.hideReplyInThreadOption {
            options.append(getReplyInThreadOption(controller: controller))
        }

        // See getTextMessageOptions — same eligibility, shared helper so the two
        // option sites cannot drift apart the way the delete gates already have.
        options.append(contentsOf: getPinSaveOptions(messageObject: messageObject,
                                                     controller: controller,
                                                     group: group,
                                                     additionalConfiguration: additionalConfiguration))

        if isThreadSubscriptionAvailable(messageObject: messageObject,
                                         additionalConfiguration: additionalConfiguration) {
            options.append(getThreadSubscriptionOption(controller: controller, message: messageObject))
        }

        if isMessageCategory(message: messageObject) {
            options.append(getShareOption(controller: controller))
        }

        // Media messages with a caption are caption-editable (same permissions as text).
        if let media = messageObject as? MediaMessage,
           !(media.caption ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           (isSentByMe || group?.scope == .admin || group?.scope == .moderator),
           !additionalConfiguration.hideEditMessageOption {
            options.append(getEditOption(controller: controller))
        }

        if isSentByMe && !additionalConfiguration.hideMessageInfoOption {
            options.append(getInformationOption(controller: controller))
        }
        
        if (isSentByMe || group?.scope == .admin || group?.scope == .moderator) && !additionalConfiguration.hideDeleteMessageOption  {
            options.append(getDeleteOption(controller: controller))
        }
        
        if group != nil && !isSentByMe && !additionalConfiguration.hideMessagePrivatelyOption {
            options.append(getMessagePrivatelyOption(controller: controller))
        }
        
        if !isSentByMe && !additionalConfiguration.hideFlagMessageOption && messageObject.messageCategory == .message && FlagReasonsManager.shared.flagReasons.count > 0{
            options.append(getFlagMessageOption(controller: controller))
        }
        
        return options
    }
    
    /// Preview text for a media message: the multi-attachment summary ("N photos" /
    /// "N videos" / "N files" / "N attachments") when it carries more than one
    /// attachment, otherwise the supplied single-attachment string.
    static func mediaPreviewText(message: BaseMessage, single: String) -> String {
        guard let media = message as? MediaMessage,
              let attachments = media.attachments, attachments.count > 1 else { return single }
        return multiAttachmentPreviewText(for: attachments)
    }

    static func multiAttachmentPreviewText(for attachments: [Attachment]) -> String {
        let count = attachments.count
        let mimes = attachments.map { $0.fileMimeType.lowercased() }
        if mimes.allSatisfy({ $0.hasPrefix("image/") }) {
            return String(format: "preview_photos_count".localize(), CometChatLocalize.isolatedNumber(count))
        }
        if mimes.allSatisfy({ $0.hasPrefix("video/") }) {
            return String(format: "preview_videos_count".localize(), CometChatLocalize.isolatedNumber(count))
        }
        if mimes.allSatisfy({ $0.hasPrefix("audio/") }) {
            return String(format: "preview_audios_count".localize(), CometChatLocalize.isolatedNumber(count))
        }
        if mimes.allSatisfy({ !$0.hasPrefix("image/") && !$0.hasPrefix("video/") && !$0.hasPrefix("audio/") }) {
            return String(format: "preview_files_count".localize(), CometChatLocalize.isolatedNumber(count))
        }
        return String(format: "attachment_count".localize(), CometChatLocalize.isolatedNumber(count))
    }

    public func getMessageTypeToSubtitle(messageType: String, controller: UIViewController) -> String? {
        var subtitle = messageType
        switch (messageType) {
        case MessageTypeConstants.text:
            subtitle = ""
        case MessageTypeConstants.image:
            subtitle = "MESSAGE_IMAGE".localize()
        case MessageTypeConstants.video:
            subtitle = "MESSAGE_VIDEO".localize()
        case MessageTypeConstants.file:
            subtitle = "MESSAGE_FILE".localize()
        case MessageTypeConstants.audio:
            subtitle = "MESSAGE_AUDIO".localize()
        case MessageTypeConstants.form:
            subtitle = "FORM".localize()
        case MessageTypeConstants.card:
            subtitle = "CARD".localize()
        case MessageTypeConstants.assistant:
            subtitle = "AGENT_MESSAGE_PREVIEW".localize()
        default: break
        }
        return subtitle
    }
    
    public func takePhotoOption(controller: UIViewController?) -> CometChatMessageComposerAction{
        return CometChatMessageComposerAction(id: ComposerAttachmentConstants.camera, text: "TAKE_A_PHOTO".localize(), startIcon: UIImage(systemName: "camera.fill") ?? UIImage(), endIcon: nil, startIconTint: nil, endIconTint: nil, textColor: nil, textFont: nil)
    }
    
    public func photoLibraryOption(controller: UIViewController?) -> CometChatMessageComposerAction{
        return   CometChatMessageComposerAction(id: ComposerAttachmentConstants.photo, text: "PHOTO_LIBRARY".localize(), startIcon:  UIImage(systemName: "photo.fill") ?? UIImage(), endIcon: nil, startIconTint: nil, endIconTint: nil, textColor: nil, textFont: nil)
    }
    
    public func videoLibraryOption(controller: UIViewController?) -> CometChatMessageComposerAction{
        return   CometChatMessageComposerAction(id: ComposerAttachmentConstants.video, text: "VIDEO_LIBRARY".localize(), startIcon:  UIImage(systemName: "video.fill") ?? UIImage(), endIcon: nil, startIconTint: nil, endIconTint: nil, textColor: nil, textFont: nil)
    }
    
    public func audioLibraryOption(controller: UIViewController?) -> CometChatMessageComposerAction{
        return   CometChatMessageComposerAction(id: ComposerAttachmentConstants.audio, text: "AUDIO_LIBRARY".localize(), startIcon:  UIImage(systemName: "music.note") ?? UIImage(), endIcon: nil, startIconTint: nil, endIconTint: nil, textColor: nil, textFont: nil)
    }
    
    public func fileAttachmentOption(controller: UIViewController?) -> CometChatMessageComposerAction{
        return    CometChatMessageComposerAction(id: ComposerAttachmentConstants.file, text: "CUSTOM_MESSAGE_DOCUMENT".localize(), startIcon: UIImage(systemName: "doc.on.doc.fill") ?? UIImage(), endIcon: nil, startIconTint: nil, endIconTint: nil, textColor: nil, textFont: nil)
    }
    
    
    public func getAttachmentOptions(controller: UIViewController, user: CometChatSDK.User?, group: CometChatSDK.Group?, id: [String: Any]?, additionalConfiguration: AdditionalConfiguration) -> [CometChatMessageComposerAction]? {
        
        var composerAction: [CometChatMessageComposerAction] = []
        
        if !additionalConfiguration.hideImageAttachmentOption{
            composerAction.append(takePhotoOption(controller: controller))
            composerAction.append(photoLibraryOption(controller: controller))
        }
        
        if !additionalConfiguration.hideVideoAttachmentOption{
            composerAction.append(videoLibraryOption(controller: controller))
        }
        
        if !additionalConfiguration.hideAudioAttachmentOption{
            composerAction.append(audioLibraryOption(controller: controller))
        }
        
        if !additionalConfiguration.hideFileAttachmentOption{
            composerAction.append(fileAttachmentOption(controller: controller))
        }
        
        return composerAction
    }
    
    public func getAIOptions(controller: UIViewController, user: CometChatSDK.User?, group: CometChatSDK.Group?, id: [String : Any]?, aiOptionsStyle: AIOptionsStyle?) -> [CometChatMessageComposerAction]? {
        return [CometChatMessageComposerAction]()
    }
    
    public func getAllMessageTypes() -> [String]? {
        return [
            MessageTypeConstants.text,
            MessageTypeConstants.image,
            MessageTypeConstants.audio,
            MessageTypeConstants.video,
            MessageTypeConstants.file,
            MessageTypeConstants.groupMember,
            MessageTypeConstants.form,
            MessageTypeConstants.card,
            MessageTypeConstants.scheduler,
            MessageTypeConstants.assistant
        ]
    }
    
    public func getAllMessageCategories() -> [String]? {
        return [MessageCategoryConstants.message, MessageCategoryConstants.action, MessageCategoryConstants.custom, MessageCategoryConstants.interactive, MessageCategoryConstants.agentic, MessageCategoryConstants.card]
    }
    
    public func getAuxiliaryOptions(user: CometChatSDK.User?, group: CometChatSDK.Group?, controller: UIViewController?, id: [String : Any]?) -> UIView? {
        return UIStackView()
    }
    
    public func getId() -> String {
        return "messageUtils";
    }
    
    public func getVideoMessageBubble(videoUrl: String?, thumbnailUrl: String?, message: CometChatSDK.MediaMessage?, controller: UIViewController?, style: VideoBubbleStyle?, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        // Another user's link to a file on this device is never followed (iOS-SEC-1).
        let thumbnailUrl = MessageMediaTrust.link(thumbnailUrl, in: message)
        
        // Offline ON (read once for this bubble): the on-device copy before the network; with neither
        // a copy nor a connection, "available when online".
        let offlineSource: OfflineMediaSource.Source? = OfflineGate.isOn() ? OfflineMediaSource.resolve(for: message) : nil
        if case .unavailableOffline? = offlineSource { return OfflineMediaPlaceholder.make(for: message) }

        let videoBubble = CometChatVideoBubble()
        
        let isLoggedInUser = LoggedInUserInformation.isLoggedInUser(uid: message?.senderUid)
        if let style = additionalConfiguration?.videoBubbleStyle(isLoggedInUser) { videoBubble.style = style }
        
        if let thumbnailUrl = thumbnailUrl {
            videoBubble.set(thumnailImageUrl: thumbnailUrl, sentAt: Double(message?.sentAt ?? 0))
        }
        
        ///setting local url
        if case .local(let path)? = offlineSource {
            videoBubble.set(videoURL: URL(fileURLWithPath: path).absoluteString)
        } else if LoggedInUserInformation.isLoggedInUser(uid: message?.senderUid),
           let localFileURLString = message?.metaData?["fileURL"] as? String,
           let localURL = URL(string: localFileURLString),
           localURL.checkFileExist(),
           thumbnailUrl == nil
        {
            videoBubble.set(videoURL: localFileURLString)
        } else {
            videoBubble.set(videoURL: MessageMediaTrust.link(message?.attachment?.fileUrl, in: message) ?? "")
        }
        
        if let controller = controller {
            videoBubble.set(controller: controller)
        }
        return videoBubble
    }
    
    public func getAIAssistantMessageBubble(messageText: String?, message: CometChatSDK.AIAssistantMessage?, controller: UIViewController?, alignment: MessageBubbleAlignment, style: AIAssistantBubbleStyle?, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        
        // Check if the message contains structured elements (text + card mix)
        if let message = message, let elements = message.getElements(), !elements.isEmpty {
            return buildElementsView(for: message, elements: elements, additionalConfiguration: additionalConfiguration)
        }
        
        // Fallback: render plain markdown text
        let aiBubble = CometChatAIAssistantBubble().withoutAutoresizingMaskConstraints()
        aiBubble.set(text: messageText ?? "")
        // Assistant messages are always incoming.
        if let style = additionalConfiguration?.aiAssistantBubbleStyle(false) {
            aiBubble.style = style
        }
        
        return aiBubble
    }
    
    /// Builds a stack view walking through AIAssistantMessage elements in order.
    private func buildElementsView(for message: AIAssistantMessage, elements: [AIAssistantElement], additionalConfiguration: AdditionalConfiguration?) -> UIView {
        let stackView = UIStackView()
        stackView.axis = .vertical
        stackView.spacing = 8
        stackView.alignment = .fill
        stackView.translatesAutoresizingMaskIntoConstraints = false
        
        for element in elements {
            let elementType = element.getType()
            
            if elementType == "text" {
                // Render text element as markdown
                // SDK spec: getData() for type "text" returns the text string directly
                let text: String?
                if let directString = element.getData() as? String {
                    text = directString
                } else if let dataDict = element.getData() as? [String: Any], let t = dataDict["text"] as? String {
                    // Fallback for any legacy format where value might be wrapped
                    text = t
                } else {
                    text = nil
                }
                
                if let text = text, !text.isEmpty {
                    let textBubble = CometChatAIAssistantBubble().withoutAutoresizingMaskConstraints()
                    textBubble.set(text: text)
                    // Assistant messages are always incoming.
                    if let style = additionalConfiguration?.aiAssistantBubbleStyle(false) {
                        textBubble.style = style
                    }
                    stackView.addArrangedSubview(textBubble)
                }
            } else if elementType == "card" {
                // Render card element using CometChatCardView
                if let data = element.getData() {
                    let cardDict: [String: Any]
                    if let dataDict = data as? [String: Any], let card = dataDict["card"] as? [String: Any] {
                        cardDict = card
                    } else if let dataDict = data as? [String: Any] {
                        cardDict = dataDict
                    } else {
                        continue
                    }
                    
                    if let jsonData = try? JSONSerialization.data(withJSONObject: cardDict, options: []),
                       let jsonString = String(data: jsonData, encoding: .utf8) {
                        let cardView = CometChatCardView()
                        cardView.translatesAutoresizingMaskIntoConstraints = false
                        cardView.themeMode = .auto
                        
                        // Set action callback before cardJson (triggers render)
                        cardView.actionCallback = { event in
                            CometChatCardEvents.ccCardActionClicked(message: message, action: event)
                        }
                        cardView.cardJson = jsonString
                        
                        // Wrap in a padded container for clean presentation
                        let cardContainer = UIView()
                        cardContainer.translatesAutoresizingMaskIntoConstraints = false
                        cardContainer.addSubview(cardView)

                        // Constrain the card to a responsive width so it doesn't span the full
                        // screen. Use the portrait width (shorter screen dimension) so the size is
                        // stable across rotation, take ~68% of it on phones, and cap it so cards
                        // don't sprawl on iPad / large screens. Left-align via leading + trailing(<=).
                        let portraitWidth = min(UIScreen.main.bounds.width, UIScreen.main.bounds.height)
                        let cardWidth = min(portraitWidth * 0.68, 440)
                        let cardWidthConstraint = cardView.widthAnchor.constraint(equalToConstant: cardWidth)
                        cardWidthConstraint.priority = .required

                        NSLayoutConstraint.activate([
                            cardView.topAnchor.constraint(equalTo: cardContainer.topAnchor, constant: 4),
                            cardView.leadingAnchor.constraint(equalTo: cardContainer.leadingAnchor),
                            cardView.trailingAnchor.constraint(lessThanOrEqualTo: cardContainer.trailingAnchor),
                            cardView.bottomAnchor.constraint(equalTo: cardContainer.bottomAnchor, constant: -4),
                            cardWidthConstraint
                        ])

                        stackView.addArrangedSubview(cardContainer)
                    }
                }
            }
        }
        
        return stackView
    }
    
    public func getTextMessageBubble(messageText: String?, message: CometChatSDK.TextMessage?, controller: UIViewController?, alignment: MessageBubbleAlignment, style: TextBubbleStyle?, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        
        let isLoggedInUser = LoggedInUserInformation.isLoggedInUser(uid: message?.senderUid)
        var textBubbleStyle: TextBubbleStyle
        if let style = additionalConfiguration?.textBubbleStyle(isLoggedInUser) {
            textBubbleStyle = style
        } else {
            let bubbleType: BubbleStyleType = isLoggedInUser ? .outgoing : .incoming
            textBubbleStyle = TextBubbleStyle(styleType: bubbleType)
        }
        
        let textFormatter = additionalConfiguration?.textFormatter ?? []
        let text = messageText ?? message?.text ?? ""
        
        // Standard text bubble
        let textBubble = CometChatTextBubble()
        textBubble.controller = controller
        textBubble.style = textBubbleStyle
        
        // Code block backgrounds stay direction-derived: outgoing sits on the
        // coloured bubble, incoming on the neutral one.
        let codeBackgroundColor: UIColor = isLoggedInUser
            ? CometChatTheme.white.withAlphaComponent(0.1)
            : CometChatTheme.neutralColor200
        
        // Body text and code blocks follow style.textColor so an integrator's
        // customisation reaches markdown, matching the plain-text path.
        let baseTextColor = textBubble.style.textColor
        let codeTextColor = textBubble.style.textColor
        
        textBubble.codeBlockBackgroundColor = codeBackgroundColor
        textBubble.inlineCodeBackgroundColor = codeBackgroundColor
        
        // Check if text contains markdown formatting and parse it
        if containsMarkdownFormatting(text) {
            // Pass message and formatters to text bubble for mention styling in addTextSegment
            // Don't convert mentions here - let addTextSegment handle it with proper styling
            if let message = message {
                textBubble.message = message
                textBubble.textFormatters = textFormatter
                textBubble.alignment = alignment
            }
            
            // Use setMarkdownText for proper code block rendering with padding and rounded corners
            // Pass original text with mention tags - addTextSegment will process them with styling
            // Inline code follows textColor once the integrator customises it;
            // the built-in defaults keep the purple/white accent.
            let defaultTextColor = isLoggedInUser ? CometChatTheme.white : CometChatTheme.neutralColor900
            let inlineCodeTextColor: UIColor? = textBubble.style.textColor != defaultTextColor
                ? textBubble.style.textColor
                : (isLoggedInUser ? CometChatTheme.white : CometChatTheme.extendedPrimaryColor700)
            
            textBubble.setMarkdownText(
                text,
                baseFont: textBubble.style.textFont,
                baseColor: baseTextColor,
                codeTextColor: codeTextColor,
                inlineCodeTextColor: inlineCodeTextColor
            )
        } else if let attributedString = MessageUtils.processTextFormatter(for: message, customText: messageText, in: textBubble.label, textFormatter: textFormatter, controller: controller, alignment: alignment) {
            textBubble.set(attributedText: attributedString)
        } else {
            textBubble.set(text: text)
        }
        
        return textBubble
    }
    
    /// Checks if text contains markdown formatting syntax
    private func containsMarkdownFormatting(_ text: String) -> Bool {
        return RichTextFormatterManager.shared.containsMarkdownFormatting(text)
    }
    
    public func getImageMessageBubble(imageUrl: String?, caption: String?, message: CometChatSDK.MediaMessage?, controller: UIViewController?, style: ImageBubbleStyle?, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        // Another user's link to a file on this device is never followed (iOS-SEC-1).
        let imageUrl = MessageMediaTrust.link(imageUrl, in: message)
        let fileUrl = MessageMediaTrust.link(message?.attachment?.fileUrl, in: message)
        
        // Offline ON (read once for this bubble): the on-device copy before the network; with neither
        // a copy nor a connection, "available when online" (BEH-MEDIA-13, AC-12.3).
        let offlineSource: OfflineMediaSource.Source? = OfflineGate.isOn()
            ? OfflineMediaSource.resolve(for: message, extraPaths: CometChatImageBubble.offlineCopies(fileUrl: fileUrl, thumbnailUrl: imageUrl))
            : nil
        if case .unavailableOffline? = offlineSource { return OfflineMediaPlaceholder.make(for: message) }

        let imageBubble = CometChatImageBubble()
        imageBubble.pin(anchors: [.height, .width], to: 232)
        
        var localImageURL: String?
        if case .local(let path)? = offlineSource {
            localImageURL = URL(fileURLWithPath: path).absoluteString
        } else if LoggedInUserInformation.isLoggedInUser(uid: message?.senderUid) {
            localImageURL = message?.metaData?["fileURL"] as? String ///setting image from local path
        }
        
        imageBubble.set(imageUrl: fileUrl ?? "", localFileURL: localImageURL, thumbnailURL: imageUrl)

        if let style = style { imageBubble.style = style }
        let isLoggedInUser = LoggedInUserInformation.isLoggedInUser(uid: message?.senderUid)
        if let style = additionalConfiguration?.imageBubbleStyle(isLoggedInUser) { imageBubble.style = style }
        
        if let controller = controller {
            imageBubble.set(controller: controller)
        }
        
        return imageBubble
    }
    
    public func getAudioMessageBubble(audioUrl: String?, title: String?, message: CometChatSDK.MediaMessage?, controller: UIViewController?, style: AudioBubbleStyle?, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        let offlineSource: OfflineMediaSource.Source? = OfflineGate.isOn() ? OfflineMediaSource.resolve(for: message) : nil
        if case .unavailableOffline? = offlineSource { return OfflineMediaPlaceholder.make(for: message) }

        let audioBubble = CometChatAudioBubble()
        audioBubble.pin(anchors: [.height], to: 50)
        audioBubble.pin(anchors: [.width], to: 240)
        
        // Get duration from metadata if available
        let audioDuration = message?.metaData?["audioDuration"] as? Int
        if case .local(let path)? = offlineSource {
            // The SDK's cached copy has no extension, which the player cannot open (iOS-VOICE-1).
            let playable = OfflineMediaSource.playablePath(path, fileExtension: OfflineMediaSource.fileExtension(of: message))
            let local = URL(fileURLWithPath: playable).absoluteString
            audioBubble.set(fileURL: local, localFileURL: local, audioDuration: audioDuration)
        } else {
            // Another user's link to a file on this device is never followed (iOS-SEC-1).
            audioBubble.set(fileURL: MessageMediaTrust.link(message?.attachment?.fileUrl, in: message) ?? "",
                            localFileURL: MessageMediaTrust.link(message?.metaData?["fileURL"] as? String, in: message),
                            audioDuration: audioDuration)
        }
        
        
        if let style = style { audioBubble.style = style }
        let isLoggedInUser = LoggedInUserInformation.isLoggedInUser(uid: message?.senderUid)
        if let style = additionalConfiguration?.audioBubbleStyle(isLoggedInUser) { audioBubble.style = style }

        
        if let controller = controller {
            audioBubble.set(controller: controller)
        }
        return audioBubble
    }
    
    public func getFileMessageBubble(fileUrl: String?, fileMimeType: String?, title: String?, id: Int?, message: CometChatSDK.MediaMessage?, controller: UIViewController?, style: FileBubbleStyle?, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        
        let offlineSource: OfflineMediaSource.Source? = OfflineGate.isOn() ? OfflineMediaSource.resolve(for: message) : nil
        if case .unavailableOffline? = offlineSource { return OfflineMediaPlaceholder.make(for: message) }

        let fileLocalURL = URL(string: message?.metaData?["fileURL"] as? String ?? "")

        let fileBubble = CometChatFileBubble()
        fileBubble.set(title: message?.attachment?.fileName.capitalized ?? fileLocalURL?.lastPathComponent ?? "")
        fileBubble.fileImage = CometChatFileBubble.getFileIcon(for: message!, localURL: URL(string: (message?.metaData?["fileURL"] as? String) ?? ""))
        
        var subtitleString = ""
        subtitleString.append(contentsOf: "\(message?.sentAt.toDateFormatted() ?? Int(Date().timeIntervalSince1970).toDateFormatted())")
        subtitleString.append(contentsOf: " • ")
        subtitleString.append(contentsOf: message?.attachment?.fileExtension.capitalized ?? fileLocalURL?.pathExtension ?? "")

        
        fileBubble.set(subtitle: subtitleString)
        // Another user's link to a file on this device is never followed (iOS-SEC-1).
        fileBubble.set(fileUrl: MessageMediaTrust.link(message?.attachment?.fileUrl, in: message) ?? "")
        if case .local(let path)? = offlineSource {
            fileBubble.set(cacheFileURL: URL(fileURLWithPath: path).absoluteString)
        } else {
            fileBubble.set(cacheFileURL: MessageMediaTrust.link(message?.metaData?["fileURL"] as? String, in: message))
        }
        
        if let controller = controller {
            fileBubble.set(controller: controller)
        }
        
        if let style = style { fileBubble.style = style }
        let isLoggedInUser = LoggedInUserInformation.isLoggedInUser(uid: message?.senderUid)
        if let style = additionalConfiguration?.fileBubbleStyle(isLoggedInUser) { fileBubble.style = style }
        
        return fileBubble
    }
    
    /// The retired form bubble's replacement: an "unsupported message type" bubble.
    public func getFormBubble(message: FormMessage?, controller: UIViewController?, alignment: MessageBubbleAlignment, style: FormBubbleStyle?, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        let isLoggedInUser = message?.sender?.uid == LoggedInUserInformation.getUID()
        let deleteBubbleStyle = additionalConfiguration?.deleteBubbleStyle(isLoggedInUser)
        
        let deleteBubble = CometChatDeleteBubble()
        deleteBubble.messageText = "MESSAGE_TYPE_NOT_SUPPORTED".localize()
        if let deleteBubbleStyle { deleteBubble.style = deleteBubbleStyle }
        return deleteBubble
    }
    
    public func getSchedulerBubble(message: SchedulerMessage?, controller: UIViewController?, alignment: MessageBubbleAlignment, style: SchedulerBubbleStyle?, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        let isLoggedInUser = message?.sender?.uid == LoggedInUserInformation.getUID()
        let deleteBubbleStyle = additionalConfiguration?.deleteBubbleStyle(isLoggedInUser)
        
        let deleteBubble = CometChatDeleteBubble()
        deleteBubble.messageText = "MESSAGE_TYPE_NOT_SUPPORTED".localize()
        if let deleteBubbleStyle { deleteBubble.style = deleteBubbleStyle }
        return deleteBubble
    }
    
    
    public func getCardBubble(message: CardMessage?, controller: UIViewController?, alignment: MessageBubbleAlignment, style: CardBubbleStyle?, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        
        //retuning message type not supported
        let isLoggedInUser = message?.sender?.uid == LoggedInUserInformation.getUID()
        let deleteBubbleStyle = additionalConfiguration?.deleteBubbleStyle(isLoggedInUser)
        
        let deleteBubble = CometChatDeleteBubble()
        deleteBubble.messageText = "MESSAGE_TYPE_NOT_SUPPORTED".localize()
        if let deleteBubbleStyle { deleteBubble.style = deleteBubbleStyle }
        return deleteBubble
        
    }
    
    public func getLastConversationMessage(conversation: Conversation) -> String? {
        return self.getLastConversationMessage(conversation: conversation, additionalConfiguration: nil)?.string
    }
    
    public func getLastConversationMessage(conversation: CometChatSDK.Conversation, additionalConfiguration: AdditionalConfiguration?) -> NSAttributedString? {
        var lastMessage = ""
        var lastMessageImage: String?
        var attributedLastMessage = NSAttributedString(string: "")
        let textFormatter = additionalConfiguration?.textFormatter
        
        if let currentMessage = conversation.lastMessage {
            
            if currentMessage.deletedAt > 0.0 {
                lastMessage = ConversationConstants.thisMessageDeleted
                lastMessageImage = "deleted-message"
                
            } else {
                
                switch currentMessage.messageCategory {
                case .message:
                    switch currentMessage.messageType {
                    case .text:
                        if let textMessage = currentMessage as? TextMessage, let additionalConfiguration {
                            // Determine font and color from either conversationsStyle or searchStyle
                            let font: UIFont
                            let color: UIColor
                            
                            // Check if searchStyle was explicitly set (different from default)
                            // by comparing with the conversationsStyle - if they differ, use the appropriate one
                            if additionalConfiguration.searchStyle.listItemSubTitleFont != CometChatSearch.style.listItemSubTitleFont ||
                               additionalConfiguration.searchStyle.listItemSubTitleTextColor != CometChatSearch.style.listItemSubTitleTextColor {
                                // searchStyle was explicitly set
                                font = additionalConfiguration.searchStyle.listItemSubTitleFont
                                color = additionalConfiguration.searchStyle.listItemSubTitleTextColor
                            } else {
                                // Use conversationsStyle (default behavior)
                                font = additionalConfiguration.conversationsStyle.listItemSubTitleFont
                                color = additionalConfiguration.conversationsStyle.listItemSubTitleTextColor
                            }
                            
                            // Parse markdown with formatting (no newlines around code blocks for single-line display)
                            let parsedText = RichTextFormatterManager.shared.parseMarkdown(
                                textMessage.text,
                                baseFont: font,
                                baseColor: color,
                                addNewlinesAroundCodeBlocks: false
                            )
                            
                            // Flatten to single line: replace newlines with spaces
                            let mutableParsed = NSMutableAttributedString(attributedString: parsedText)
                            let fullRange = NSRange(location: 0, length: mutableParsed.length)
                            mutableParsed.mutableString.replaceOccurrences(of: "\n", with: " ", options: [], range: fullRange)
                            
                            // Apply text formatters (like mentions) on top of the parsed markdown
                            if let textFormatter = textFormatter, !textFormatter.isEmpty {
                                // Create a copy of the message with the original text for mention processing
                                // We use the original textMessage.text because it contains the mention tags <@uid:...>
                                let formattedMessage = TextMessage(
                                    receiverUid: textMessage.receiverUid,
                                    text: textMessage.text,
                                    receiverType: textMessage.receiverType
                                )
                                formattedMessage.sender = textMessage.sender
                                formattedMessage.senderUid = textMessage.senderUid
                                formattedMessage.mentionedUsers = textMessage.mentionedUsers
                                formattedMessage.mentionedMe = textMessage.mentionedMe
                                
                                // Process mentions - this will convert <@uid:...> to @username with proper styling
                                let mentionProcessed = MessageUtils.processTextFormatter(
                                    message: formattedMessage,
                                    textFormatter: textFormatter,
                                    formattingType: .CONVERSATION_LIST
                                )
                                
                                // Now parse the mention-processed text for markdown formatting
                                // This ensures mentions are converted first, then markdown is applied
                                let mentionProcessedText = mentionProcessed.string
                                let finalParsed = RichTextFormatterManager.shared.parseMarkdown(
                                    mentionProcessedText,
                                    baseFont: font,
                                    baseColor: color,
                                    addNewlinesAroundCodeBlocks: false
                                )
                                
                                // Flatten to single line
                                let finalMutable = NSMutableAttributedString(attributedString: finalParsed)
                                let finalRange = NSRange(location: 0, length: finalMutable.length)
                                finalMutable.mutableString.replaceOccurrences(of: "\n", with: " ", options: [], range: finalRange)
                                
                                // Carry the formatters' styling onto the re-parsed
                                // text. parseMarkdown takes a String, so every
                                // attribute the formatters produced was dropped
                                // above; this is what puts them back.
                                //
                                // A mention run keeps the whole-attribute copy it
                                // has always had — font, colour, background and
                                // link — so a subtitle mention renders exactly as
                                // it does today. Every other run is new ground:
                                // nothing was carried for it before, so anything
                                // carried now can only add. A consumer's formatter
                                // owns its own styling and the kit cannot
                                // enumerate it, which is why the carry is keyed on
                                // nothing.
                                //
                                // `.font` is the one attribute an unstyled run may
                                // not bring: markdown owns the rendered font, and
                                // NSAttributedString holds a single font per range,
                                // so carrying one would overwrite bold or code.
                                // A mention run is exempt because overwriting there
                                // is the shipped behaviour.
                                MessageUtils.mergeFormatterAttributes(
                                    from: mentionProcessed,
                                    onto: finalMutable,
                                    skipping: [.font],
                                    carryingEverythingFor: { attributes in
                                        attributes[.link] != nil
                                            || (attributes[.foregroundColor] as? UIColor) == CometChatTheme.primaryColor
                                    }
                                )
                                
                                attributedLastMessage = finalMutable
                            } else {
                                attributedLastMessage = mutableParsed
                            }
                        } else if let textMessage = currentMessage as? TextMessage {
                            // Fallback: strip markdown for plain text display
                            lastMessage = RichTextFormatterManager.shared.stripMarkdown(textMessage.text)
                        }
                    case .image:
                        lastMessage = MessagesDataSource.mediaPreviewText(message: currentMessage, single: ConversationConstants.messageImage)
                        lastMessageImage = "messages-photo"
                    case .video:
                        lastMessage = MessagesDataSource.mediaPreviewText(message: currentMessage, single: ConversationConstants.messageVideo)
                        lastMessageImage = "VideoCall"
                    case .audio:
                        lastMessage = MessagesDataSource.mediaPreviewText(message: currentMessage, single: ConversationConstants.messageAudio)
                        lastMessageImage = "messages-audio-file"
                    case .file:
                        lastMessage = MessagesDataSource.mediaPreviewText(message: currentMessage, single: ConversationConstants.messageFile)
                        lastMessageImage = "message-document"
                    case .custom:
                        if let customMessage = currentMessage as? CustomMessage {
                            if customMessage.type == MessageTypeConstants.location {
                                lastMessage = ConversationConstants.customMessageLocation
                                lastMessageImage = "messages-location"
                            } else if customMessage.type == MessageTypeConstants.document {
                                lastMessage = ConversationConstants.customMessageDocument
                                lastMessageImage = "message-document"
                            }
                        } else {
                            if let pushNotificationTitle = currentMessage.metaData?["pushNotification"] as? String {
                                if !pushNotificationTitle.isEmpty {
                                    lastMessage = pushNotificationTitle
                                }
                            }
                        }
                    case .groupMember:
                        break
                    @unknown default:
                        break
                    }
                    
                case .action:
                    lastMessage = CometChatUIKit.getActionMessage(baseMessage: currentMessage)
                case .interactive:
                    lastMessage = ConversationConstants.notSupportedMessage
                    lastMessageImage = "deleted-message"
                case .custom:
                    if let customMessage = currentMessage as? CustomMessage {
                        if customMessage.type == MessageTypeConstants.location {
                            lastMessage = ConversationConstants.customMessageLocation
                            lastMessageImage = "messages-location"
                        } else if customMessage.type == MessageTypeConstants.document {
                            lastMessage = ConversationConstants.customMessageDocument
                            lastMessageImage = "message-document"
                        } else if customMessage.type == MessageTypeConstants.meeting {
                            lastMessage = ConversationConstants.hasIntiatedGroupAudioCall
                        } else {
                            if let pushNotificationTitle = customMessage.metaData?["pushNotification"] as? String {
                                if !pushNotificationTitle.isEmpty {
                                    lastMessage = pushNotificationTitle
                                } else {
                                    lastMessage = "\(String(describing: customMessage.customData))"
                                }
                            } else {
                                if let data = customMessage.customData{
                                    lastMessage = String(describing: data)
                                }
                            }
                        }
                    }
                case .call:
                    break
                case .card:
                    if let cardMessage = currentMessage as? CometChatSDK.CardMessage {
                        lastMessage = cardMessage.getText() ?? "card_message_fallback".localize()
                    } else {
                        lastMessage = "card_message_fallback".localize()
                    }
                case .agentic:
                    // AI agent response — show truncated text or fallback label
                    if let aiMessage = currentMessage as? AIAssistantMessage, !aiMessage.text.isEmpty {
                        lastMessage = RichTextFormatterManager.shared.stripMarkdown(aiMessage.text)
                    } else {
                        lastMessage = "AGENT_MESSAGE_PREVIEW".localize()
                    }
                @unknown default:
                    break
                }
            }
        } else {
            lastMessage = "TAP_TO_START_CONVERSATION".localize()
        }
        
        var prefixString: NSMutableAttributedString?
        
        //Adding Sender name in front of last Message for Group
        if let currentMessage = conversation.lastMessage,
           currentMessage.receiverType == .group,
           currentMessage.messageCategory != .action, let additionalConfiguration {
            if currentMessage.senderUid == CometChat.getLoggedInUser()?.uid {
                prefixString = NSMutableAttributedString(
                    string: "YOU".localize() + ": ",
                    attributes: [.font: CometChatTypography.Body.bold, .foregroundColor: additionalConfiguration.conversationsStyle.listItemSubTitleTextColor]
                )
            } else {
                prefixString = NSMutableAttributedString(
                    string: (currentMessage.sender?.name ?? "").bidiIsolated + ": ",
                    attributes: [.font: CometChatTypography.Body.bold, .foregroundColor: additionalConfiguration.conversationsStyle.listItemSubTitleTextColor]
                )
            }
        }
        
        if let prefixString = prefixString, let additionalConfiguration {
            let finalAttributedString = NSMutableAttributedString(attributedString: prefixString)
            
            if let lastMessageImage = lastMessageImage, !lastMessageImage.isEmpty, let image = UIImage(named: lastMessageImage, in: CometChatUIKit.bundle, compatibleWith: nil)?.withRenderingMode(.alwaysTemplate).withTintColor(additionalConfiguration.conversationsStyle.messageTypeImageTint) {
                let imageAttachment = NSTextAttachment()
                imageAttachment.image = image
                imageAttachment.bounds = CGRect(x: 0, y: -3.0, width: 16, height: 16)
                
                let imageString = NSAttributedString(attachment: imageAttachment)
                finalAttributedString.append(imageString)
                finalAttributedString.append(NSAttributedString(string: " "))
            }
            
            if !attributedLastMessage.string.isEmpty {
                finalAttributedString.append(attributedLastMessage)
            } else {
                finalAttributedString.append(NSAttributedString(string: lastMessage, attributes: [.font: additionalConfiguration.conversationsStyle.listItemSubTitleFont, .foregroundColor: additionalConfiguration.conversationsStyle.listItemSubTitleTextColor]))
            }
            
            return finalAttributedString
        }
        
        if attributedLastMessage.string.isEmpty {
            if let lastMessageImage = lastMessageImage, !lastMessageImage.isEmpty, let image = UIImage(named: lastMessageImage, in: CometChatUIKit.bundle, compatibleWith: nil)?.withRenderingMode(.alwaysTemplate) , let additionalConfiguration {
                let imageAttachment = NSTextAttachment()
                imageAttachment.image = image.withTintColor(additionalConfiguration.conversationsStyle.messageTypeImageTint)
                imageAttachment.bounds = CGRect(x: 0, y: -3.0, width: 16, height: 16)
                
                let imageString = NSAttributedString(attachment: imageAttachment)
                let finalAttributedString = NSMutableAttributedString()
                finalAttributedString.append(imageString)
                finalAttributedString.append(NSAttributedString(string: " "))
                finalAttributedString.append(NSAttributedString(string: lastMessage, attributes: [.font: additionalConfiguration.conversationsStyle.listItemSubTitleFont, .foregroundColor: additionalConfiguration.conversationsStyle.listItemSubTitleTextColor]))
                
                return finalAttributedString
            } else {
                return NSAttributedString(string: lastMessage)
            }
        } else {
            return attributedLastMessage
        }
    }

    
    public func getAuxiliaryHeaderMenu(user: CometChatSDK.User?, group: CometChatSDK.Group?, controller: UIViewController?, id: [String: Any]?, additionalConfiguration: AdditionalConfiguration) -> UIStackView? {
        return nil
    }
    
    func isMessageCategory(message: CometChatSDK.BaseMessage) -> Bool {
        return message.messageCategory == .message ? true : false
    }
    
    public func getTextFormatters() -> [CometChatTextFormatter] {
        return [CometChatMentionsFormatter()]
    }
    
}


extension CometChatUIKit {
    
    static func getActionMessage(baseMessage: BaseMessage) -> String {
        
        if let actionMessage = baseMessage as? ActionMessage {
            if let action = actionMessage.action {
                switch action {
                case .joined:
                    if let user = (actionMessage.actionBy as? User)?.name {
                        return user.bidiIsolated + " " + "JOINED".localize()
                    }
                case .left:
                    if let user = (actionMessage.actionBy as? User)?.name {
                        return user.bidiIsolated + " " + "LEFT".localize()
                    }
                case .kicked:
                    if let actionBy = (actionMessage.actionBy as? User)?.name,let actionOn = (actionMessage.actionOn as? User)?.name  {
                        return actionBy.bidiIsolated + " " + "KICKED".localize() +  " " + actionOn.bidiIsolated
                    }
                case .banned:
                    if let actionBy = (actionMessage.actionBy as? User)?.name,let actionOn = (actionMessage.actionOn as? User)?.name  {
                        return actionBy.bidiIsolated + " " + "BANNED".localize() +  " " + actionOn.bidiIsolated
                    }
                case .unbanned:
                    if let actionBy = (actionMessage.actionBy as? User)?.name,let actionOn = (actionMessage.actionOn as? User)?.name  {
                        return actionBy.bidiIsolated + " " + "UNBANNED".localize() +  " " + actionOn.bidiIsolated
                    }
                case .scopeChanged:
                    if let actionBy = (actionMessage.actionBy as? User)?.name,let actionOn = (actionMessage.actionOn as? User)?.name{
                        
                        switch actionMessage.newScope {
                            
                        case .admin:
                            let admin = "ADMIN".localize()
                            return actionBy.bidiIsolated + " " + "MADE".localize() + " \(actionOn.bidiIsolated) \(admin)"
                        case .moderator:
                            let moderator = "MODERATOR".localize()
                            return actionBy.bidiIsolated + " " + "MADE".localize() + " \(actionOn.bidiIsolated) \(moderator)"
                        case .participant:
                            let participant = "PARTICIPANT".localize()
                            return actionBy.bidiIsolated + " " + "MADE".localize() + " \(actionOn.bidiIsolated) \(participant)"
                        @unknown default:
                            break
                        }
                        
                    }
                case .messageEdited:
                    return actionMessage.message ?? ""
                case .messageDeleted:
                    return actionMessage.message ?? ""
                case .added:
                    if let actionBy = (actionMessage.actionBy as? User)?.name,
                        let actionOn = (actionMessage.actionOn as? User)?.name {
                        return actionBy.bidiIsolated + " " + "ADDED".localize() +  " " + actionOn.bidiIsolated
                    }
                @unknown default:
                    return "ACTION_MESSAGE".localize()
                }
            }
            
        }
        return ""
    }
}
