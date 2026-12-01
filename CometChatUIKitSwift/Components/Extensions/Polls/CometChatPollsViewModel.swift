//
//  CollaborativeDocumentViewModel.swift
//
//
//  Created by Pushpsen Airekar on 18/02/23.
//

import Foundation
import CometChatSDK

public class CometChatPollsViewModel : DataSourceDecorator, CometChatMessageEventListener {
    
    var pollsExtensionTypeConstant = ExtensionType.extensionPoll
    var configuration: PollBubbleConfiguration?
    var loggedInUser = CometChat.getLoggedInUser()
    
    var eventID = Date().timeIntervalSince1970
    var quotedMessageId: Int?
    var quotedMessage: BaseMessage?
    
    public override init(dataSource: DataSource) {
        super.init(dataSource: dataSource)
        CometChatMessageEvents.addListener("polls-reply-listener-\(eventID)", self)
    }
    
    deinit {
        CometChatMessageEvents.removeListener("polls-reply-listener-\(eventID)")
    }
    
    public override func getId() -> String {
        return "polls"
    }
    
    public override func getAllMessageTypes() -> [String]? {
        var messageTypes = super.getAllMessageTypes()
        messageTypes?.append(pollsExtensionTypeConstant)
        return messageTypes
    }
    
    public override func getAllMessageCategories() -> [String]? {
        var messageCategories = super.getAllMessageCategories()
        messageCategories?.append(MessageCategoryConstants.custom)
        return messageCategories
    }
    
    public override func getLastConversationMessage(conversation: Conversation, additionalConfiguration: AdditionalConfiguration?) -> NSAttributedString? {
        if let customMessage = conversation.lastMessage as? CustomMessage, let additionalConfiguration {
            if customMessage.type == MessageTypeConstants.poll && customMessage.deletedAt == 0.0 {
                return addImageToText(text: ConversationConstants.customMessagePoll, image: "messages-poll", additionalConfiguration: additionalConfiguration)
            }
        }
        return super.getLastConversationMessage(conversation: conversation, additionalConfiguration: additionalConfiguration)
    }
    
    public override func getAllMessageTemplates(additionalConfiguration: AdditionalConfiguration?) -> [CometChatMessageTemplate] {
        var templates = super.getAllMessageTemplates(additionalConfiguration: additionalConfiguration)
        templates.append(getTemplate(additionalConfiguration: additionalConfiguration))
        return templates
    }
    
    public override func getAttachmentOptions(controller: UIViewController, user: User?, group: Group?, id: [String: Any]?, additionalConfiguration: AdditionalConfiguration = AdditionalConfiguration()) -> [CometChatMessageComposerAction]? {
        var actions = super.getAttachmentOptions(controller: controller, user: user, group: group, id: id, additionalConfiguration: additionalConfiguration)
        if id?[MessagesConstants.parentMessageId] == nil {
            if let option = getAttachmentOption(controller: controller, user: user, group: group) {
                if !additionalConfiguration.hidePollsOption{
                    actions?.append(option)
                }
            }
        }
        return actions
    }
    
    public override func getMessageTemplate(messageType: String, messageCategory: String, additionalConfiguration: AdditionalConfiguration?) -> CometChatMessageTemplate? {
        if messageCategory == MessageCategoryConstants.custom && messageType == pollsExtensionTypeConstant {
            return getTemplate(additionalConfiguration: additionalConfiguration)
        }
        return super.getMessageTemplate(messageType: messageType, messageCategory: messageCategory, additionalConfiguration: additionalConfiguration)
    }
    
    public func getTemplate(additionalConfiguration: AdditionalConfiguration?) -> CometChatMessageTemplate {
        return CometChatMessageTemplate(category: MessageCategoryConstants.custom, type: pollsExtensionTypeConstant, contentView: { message, alignment, controller in
            guard let message = message as? CustomMessage else { return UIView() }
            if (message.deletedAt != 0.0) {
                if let deletedBubble = self.getDeleteMessageBubble(messageObject: message, additionalConfiguration: additionalConfiguration) {
                    return deletedBubble
                }
            }
            let pollsBubble = self.getContentView(_customMessage: message, controller: controller, additionalConfiguration: additionalConfiguration)
            return pollsBubble
            
        }, bubbleView: nil, headerView: nil, footerView: nil) { message, alignment, controller in
            guard let message = message else { return nil }
            return ChatConfigurator.getDataSource().getBottomView(message: message, controller: controller, alignment: alignment, additionalConfiguration: additionalConfiguration)
        } options: { message, group, controller in
            guard let message = message, let user = LoggedInUserInformation.getUser() else { return [] }
            return ChatConfigurator.getDataSource().getCommonOptions(loggedInUser: user, messageObject: message, controller: controller, group: group, additionalConfiguration: additionalConfiguration ?? AdditionalConfiguration())
        }

    }

    public func getContentView(_customMessage: CustomMessage, controller: UIViewController?, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        let pollsBubble = CometChatPollsBubble()
        pollsBubble.pin(anchors: [.width], to: 240)
        
        let isLoggedInUser = LoggedInUserInformation.isLoggedInUser(uid: _customMessage.senderUid)
        if let style = additionalConfiguration?.pollBubbleStyle(isLoggedInUser) {
            pollsBubble.style = style
        }
        
        pollsBubble.set(pollMessage: _customMessage)
        if let controller = controller {
            pollsBubble.set(controller: controller)
        }
        return pollsBubble
    }
    
    public func getAttachmentOption(controller: UIViewController?, user: User?, group: Group?) -> CometChatMessageComposerAction? {

        return CometChatMessageComposerAction(id: ExtensionConstants.polls, text: "CUSTOM_MESSAGE_POLL".localize(), startIcon: UIImage(named: "polls.png", in: CometChatUIKit.bundle, compatibleWith: nil) ?? UIImage(), endIcon: nil, startIconTint: nil, endIconTint: nil, textColor: nil, textFont: nil)
        { [weak self, weak controller] in
            guard let this = self else { return }
            this.presentCreatePoll(user: user, group: group, controller: controller)
        }
    }
    
    private func presentCreatePoll(user: User?, group: Group?, controller: UIViewController?) {
        let createPoll = CometChatCreatePoll()

        if let user = user {
            createPoll.set(user: user)
        }
        if let group = group {
            createPoll.set(group: group)
        }
        // Opened from a composer's attachment sheet: take that composer's direction.
        if let overlay = CometChatLayoutDirectionStore.overlay {
            createPoll.kitAdopt(overlay)
        }
        createPoll.quotedMessage = self.quotedMessage
        createPoll.quotedMessageId = self.quotedMessageId
        let navigationController = UINavigationController(rootViewController: createPoll)
        CometChatLayoutDirectionStore.inherit(CometChatLayoutDirectionStore.overlay, into: navigationController)
        controller?.present(navigationController, animated: true, completion: nil)
    }
    
    public func ccReplyToMessage(message: BaseMessage, status: MessageStatus) {
        if message.deletedAt <= 0 {
            switch status {
            case .inProgress:
                quotedMessageId = message.id
                quotedMessage = message
            case .success, .error:
                quotedMessageId = nil
                quotedMessage = nil
            }
        }
    }
}
