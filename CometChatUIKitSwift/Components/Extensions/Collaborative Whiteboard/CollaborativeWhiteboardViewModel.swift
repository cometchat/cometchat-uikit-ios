//
//  CollaborativeDocumentViewModel.swift
//  
//
//  Created by Pushpsen Airekar on 18/02/23.
//

import Foundation
import CometChatSDK

public class CollaborativeWhiteboardViewModel : DataSourceDecorator, CometChatMessageEventListener {
    
    var collaborativeWhiteboardExtensionTypeConstant = ExtensionType.whiteboard
    var configuration: CollaborativeWhiteboardBubbleConfiguration?
    var loggedInUser = CometChat.getLoggedInUser()
    
    var eventID = Date().timeIntervalSince1970
    var quotedMessageId: Int?
    var quotedMessage: BaseMessage?
    
    public override init(dataSource: DataSource) {
        super.init(dataSource: dataSource)
        CometChatMessageEvents.addListener("collaborative-whiteboard-listener-\(eventID)", self)
    }
    
    deinit {
        CometChatMessageEvents.removeListener("collaborative-whiteboard-listener-\(eventID)")
    }
    
    public override func getId() -> String {
        return "whiteboard"
    }
    
    public override func getAllMessageTypes() -> [String]? {
        var messageTypes = super.getAllMessageTypes()
        messageTypes?.append(collaborativeWhiteboardExtensionTypeConstant)
        return messageTypes
    }
    
    public override func getAllMessageCategories() -> [String]? {
        var messageCategories = super.getAllMessageCategories()
        messageCategories?.append(MessageCategoryConstants.custom)
        return messageCategories
    }
    
    public override func getAllMessageTemplates(additionalConfiguration: AdditionalConfiguration?) -> [CometChatMessageTemplate] {
        var templates = super.getAllMessageTemplates(additionalConfiguration: additionalConfiguration)
        templates.append(getTemplate(additionalConfiguration: additionalConfiguration))
        return templates
    }
    
    public override func getAttachmentOptions(controller: UIViewController, user: User?, group: Group?, id: [String: Any]?, additionalConfiguration: AdditionalConfiguration) -> [CometChatMessageComposerAction]? {
        var actions = super.getAttachmentOptions(controller: controller, user: user, group: group, id: id, additionalConfiguration: additionalConfiguration)
        if id?[MessagesConstants.parentMessageId] == nil {
            if let option = getAttachmentOption(controller: controller, user: user, group: group) {
                if !additionalConfiguration.hideCollaborativeWhiteboardOption{
                    actions?.append(option)
                }
            }
        }
        return actions
    }
    
    public override func getLastConversationMessage(conversation: Conversation, additionalConfiguration: AdditionalConfiguration?) -> NSAttributedString? {
        if let customMessage = conversation.lastMessage as? CustomMessage, let additionalConfiguration {
            if customMessage.type == MessageTypeConstants.whiteboard && customMessage.deletedAt == 0.0 {
                return addImageToText(text: ConversationConstants.customMessageWhiteboard, image: "collaborative-message-icon", additionalConfiguration: additionalConfiguration)
            }else if customMessage.deletedAt > 0.0{
                return addImageToText(text: ConversationConstants.thisMessageDeleted, image: "deleted-message", additionalConfiguration: additionalConfiguration)
            }
        }
        return super.getLastConversationMessage(conversation: conversation, additionalConfiguration: additionalConfiguration)
    }
    
    public func getTemplate(additionalConfiguration: AdditionalConfiguration?) -> CometChatMessageTemplate {
        return CometChatMessageTemplate(category: MessageCategoryConstants.custom, type: collaborativeWhiteboardExtensionTypeConstant, contentView: { message, alignment, controller in
            // Captured strongly, as the other extension templates do: the template's other
            // closures call the chain head and no longer keep this decorator alive.
            guard let message = message as? CustomMessage else { return UIView() }
            if (message.deletedAt != 0.0) {
                if let deletedBubble = self.getDeleteMessageBubble(messageObject: message, additionalConfiguration: additionalConfiguration) {
                    return deletedBubble
                }
            }
            let documentBubble = self.getContentView(_customMessage: message, controller: controller, additionalConfiguration: additionalConfiguration)
            return documentBubble
            
        }, bubbleView: nil, headerView: nil, footerView: nil) { message, alignment, controller in
            guard let message = message else { return nil }
            return ChatConfigurator.getDataSource().getBottomView(message: message, controller: controller, alignment: alignment, additionalConfiguration: additionalConfiguration)
        } options: { message, group, controller in
            guard let message = message, let user = LoggedInUserInformation.getUser() else { return [] }
            return ChatConfigurator.getDataSource().getCommonOptions(loggedInUser: user, messageObject: message, controller: controller, group: group, additionalConfiguration: additionalConfiguration ?? AdditionalConfiguration())
        }

    }
    
    public override func getMessageTemplate(messageType: String, messageCategory: String, additionalConfiguration: AdditionalConfiguration?) -> CometChatMessageTemplate? {
        if messageCategory == MessageCategoryConstants.custom && messageType == collaborativeWhiteboardExtensionTypeConstant {
            return getTemplate(additionalConfiguration: additionalConfiguration)
        }
        return super.getMessageTemplate(messageType: messageType, messageCategory: messageCategory, additionalConfiguration: additionalConfiguration)
    }

    public func getContentView(_customMessage: CustomMessage, controller: UIViewController?, additionalConfiguration: AdditionalConfiguration?) -> UIView? {
        
        let whiteboardBubble = CometChatCollaborativeBubble(frame: .null, message: _customMessage)
            .set(title: "COLLABORATIVE_WHITEBOARD".localize())
            .set(subTitle: "OPEN_WHITEBOARD_TO_DRAW_TOGETHER".localize())
            .set(buttonText: "OPEN_WHITEBOARD".localize())
            .set(onOpenButtonClicked: { [weak _customMessage, weak controller] in
                if let controller = controller , let customMessage = _customMessage {
                    controller.navigationController?.navigationBar.isHidden = false
                    if let metaData = customMessage.metaData , let injected = metaData["@injected"] as? [String : Any], let cometChatExtension =  injected[ExtensionConstants.extensions] as? [String : Any], let collaborativeDictionary = cometChatExtension[ExtensionConstants.whiteboard] as? [String : Any], let collaborativeURL =  collaborativeDictionary["board_url"] as? String {
                        
                        let cometChatWebView = CometChatWebView()
                        cometChatWebView.set(webViewType: .whiteboard)
                        cometChatWebView.set(url: collaborativeURL)
                        controller.navigationController?.pushViewController(cometChatWebView, animated: true)
                    }
                }
            })
        
        whiteboardBubble.topImage = UIImage(named: "collaborative-white-board-image", in: CometChatUIKit.bundle, with: nil)?.withRenderingMode(.alwaysOriginal)

        
        let isLoggedInUser = LoggedInUserInformation.isLoggedInUser(uid: _customMessage.senderUid)
        if let style = additionalConfiguration?.collaborativeWhiteboardBubbleStyle(isLoggedInUser) {
            whiteboardBubble.style = style
        }

        whiteboardBubble.pin(anchors: [.width], to: 228)
        whiteboardBubble.pin(anchors: [.height], to: 145)
        
        return whiteboardBubble
    }
    
    public func getAttachmentOption(controller: UIViewController?, user: User?, group: Group?) -> CometChatMessageComposerAction? {

        return CometChatMessageComposerAction(id: ExtensionConstants.whiteboard, text: "COLLABORATIVE_WHITEBOARD".localize(), startIcon: UIImage(named: "collaborative-whiteboard.png", in: CometChatUIKit.bundle, compatibleWith: nil) ?? UIImage(), endIcon: nil, startIconTint: nil, endIconTint: nil, textColor: nil, textFont: nil) { [weak self, weak controller] in
            guard let this = self else { return }
            this.sentWhiteboard(user: user, group: group, controller: controller)
        }
    }
    
    private func sentWhiteboard(user: User?, group: Group?, controller: UIViewController?) {
        // The composer's attachment action runs in its overlay scope; keep its direction for
        // the error dialog, which opens later from a network callback (ENG-41328).
        let overlay = CometChatLayoutDirectionStore.overlay
        
        var body = [String: Any]()
        
        if let quotedMessage = quotedMessage {
            body.append(with: ["quotedMessage": quotedMessage.rawMessage ?? [:]])
        }
        if let id = quotedMessageId {
            body.append(with: ["quotedMessageId": id])
        }
        
        if let group = group {
            body.append(with: ["receiver":group.guid,"receiverType":"group"])
            CometChat.callExtension(slug: ExtensionConstants.whiteboard, type: .post, endPoint: ExtensionUrls.whiteboard, body: body, onSuccess: { (response) in
                if let mssg = self.quotedMessage {
                    CometChatMessageEvents.ccReplyToMessage(message: mssg, status: .success)
                }
                self.quotedMessage = nil
                self.quotedMessageId = nil
            }) { (error) in
                if let error = error {
                    DispatchQueue.main.async {
                        let confirmDialog = CometChatDialog()
                        confirmDialog.set(overlayDirection: overlay)
                        confirmDialog.set(confirmButtonText: "OK".localize())
                        confirmDialog.set(cancelButtonText: "CANCEL".localize())
                        confirmDialog.set(error: CometChatServerError.get(error: error))
                        confirmDialog.open(onConfirm: {
                        })
                    }
                }
            }
        } else if let user = user {
            body.append(with: ["receiver":user.uid ?? "","receiverType":"user"])
            CometChat.callExtension(slug: ExtensionConstants.whiteboard, type: .post, endPoint:  ExtensionUrls.whiteboard, body: body, onSuccess: { (response) in
                if let mssg = self.quotedMessage {
                    CometChatMessageEvents.ccReplyToMessage(message: mssg, status: .success)
                }
                self.quotedMessage = nil
                self.quotedMessageId = nil
            }) { (error) in
                if let error = error {
                    DispatchQueue.main.async {
                        let confirmDialog = CometChatDialog()
                        confirmDialog.set(overlayDirection: overlay)
                        confirmDialog.set(confirmButtonText: "OK".localize())
                        confirmDialog.set(cancelButtonText: "CANCEL".localize())
                        confirmDialog.set(error: CometChatServerError.get(error: error))
                        confirmDialog.open(onConfirm: {
                        })
                    }
                }
            }
        }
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
