//
//  ConversationsUtils.swift
//
//
//  Created by Pushpsen Airekar on 20/12/22.
//

import Foundation
import UIKit
import CometChatSDK

public class ConversationsUtils {
    
    public init() {}
    
    public func configureTailView(
        conversation: Conversation,
        badgeStyle: BadgeStyle,
        dateStyle: DateStyle,
        datePattern: String?,
        dateTimeFormatter: CometChatDateTimeFormatter
    ) -> UIView {
        let tailView = UIView().withoutAutoresizingMaskConstraints()
        
        let dateLabel = CometChatDate().withoutAutoresizingMaskConstraints()
        dateLabel.textAlignment = .natural
        dateLabel.alignedToEnd = true // trailing timestamp: end edge in either direction (ENG-57144)
        dateLabel.dateTimeFormatter = dateTimeFormatter
        if let datePattern = datePattern, !datePattern.isEmpty {
            dateLabel.text = datePattern
        } else {
            dateLabel.set(pattern: .dayDate)
            dateLabel.set(timestamp: Int(conversation.updatedAt))
        }
        dateLabel.style = dateStyle
        tailView.addSubview(dateLabel)
        
        let badgeCount = CometChatBadge().withoutAutoresizingMaskConstraints()
        badgeCount.set(count: conversation.unreadMessageCount)
        badgeCount.style = badgeStyle
        badgeCount.clipsToBounds = true
        tailView.addSubview(badgeCount)
        
        badgeCount.pin(anchors: [.trailing, .bottom], to: tailView)
        badgeCount.topAnchor.pin(equalTo: dateLabel.bottomAnchor, constant: CometChatSpacing.Spacing.s2).isActive = true
        dateLabel.pin(anchors: [.top, .trailing], to: tailView)

        // Pin indicator sits to the leading side of the date, so an unpinned row lays out
        // exactly as before. `pinnedAt` uses a 0 sentinel, so presence is the test.
        if conversation.pinnedAt != 0 {
            let pinIcon = UIImageView().withoutAutoresizingMaskConstraints()
            pinIcon.image = UIImage(systemName: "pin.fill")
            pinIcon.tintColor = dateStyle.textColor
            pinIcon.contentMode = .scaleAspectFit
            pinIcon.isAccessibilityElement = true
            pinIcon.accessibilityLabel = ConversationConstants.pinnedIndicator
            tailView.addSubview(pinIcon)

            // Scales with the timestamp's font so the glyph tracks Dynamic Type instead of
            // shrinking against enlarged text.
            let glyphSize = max(12, dateStyle.textFont.pointSize * 0.9)
            pinIcon.widthAnchor.pin(equalToConstant: glyphSize).isActive = true
            pinIcon.heightAnchor.pin(equalToConstant: glyphSize).isActive = true
            pinIcon.centerYAnchor.pin(equalTo: dateLabel.centerYAnchor).isActive = true
            pinIcon.trailingAnchor.pin(equalTo: dateLabel.leadingAnchor,
                                       constant: -CometChatSpacing.Spacing.s1).isActive = true
            pinIcon.leadingAnchor.pin(greaterThanOrEqualTo: tailView.leadingAnchor).isActive = true
        } else {
            dateLabel.pin(anchors: [.leading], to: tailView)
        }

        return tailView
    }

    
    static public func configureSubtitleView(
        conversation: Conversation,
        isTypingEnabled: Bool,
        receiptStyle: ReceiptStyle,
        disableReceipt: Bool,
        textFormatter: [CometChatTextFormatter],
        typingIndicator: TypingIndicator? = nil,
        typingIndicatorStyle: TypingIndicatorStyle,
        conversationStyle: ConversationsStyle
    ) -> UIView {
                
        let subTitleView = UIStackView()
        subTitleView.alignment = .leading
        subTitleView.distribution = .fillProportionally
        subTitleView.axis = .vertical
        subTitleView.spacing = 1
        
        let typing = UILabel().withoutAutoresizingMaskConstraints()
        typing.font = typingIndicatorStyle.textFont
        typing.adjustsFontForContentSizeCategory = true
        typing.textColor = typingIndicatorStyle.textColor
        if conversation.lastMessage?.receiverType == .user {
            typing.text = ConversationConstants.typingText
        } else {
            typing.text = (typingIndicator?.sender?.name ?? "").bidiIsolated + " " + ConversationConstants.isTyping
        }
        typing.heightAnchor.constraint(equalToConstant: conversationStyle.listItemSubTitleFont.lineHeight).isActive = true
                
        let lastStackView = UIStackView()
        lastStackView.alignment = .center
        lastStackView.distribution = .fill
        lastStackView.axis = .horizontal
        lastStackView.spacing = CometChatSpacing.Spacing.s1
        
        let reciept = CometChatReceipt()
        reciept.style = receiptStyle
        
        let lastMessage = UILabel().withoutAutoresizingMaskConstraints()
        lastMessage.font = conversationStyle.listItemSubTitleFont
        lastMessage.adjustsFontForContentSizeCategory = true
        lastMessage.textColor = conversationStyle.listItemSubTitleTextColor
        lastMessage.numberOfLines = 1
        
        let subTitleImage = UIImageView().withoutAutoresizingMaskConstraints()
        subTitleImage.heightAnchor.constraint(equalToConstant: 16).isActive = true
        subTitleImage.widthAnchor.constraint(equalToConstant: 16).isActive = true
        subTitleImage.tintColor = CometChatTheme.iconColorSecondary
        
        if let lastMessage = conversation.lastMessage, lastMessage.deletedAt == 0 {
            reciept.disable(receipt: disableReceipt)
            if MessageUtils.isMessageModerationDisapproved(message: lastMessage){
                reciept.set(receipt: .failed)
            }else{
                reciept.set(receipt: MessageReceiptUtils.get(receiptStatus: lastMessage))
            }
            reciept.style = receiptStyle
        }
        
        let additionalConfiguration = AdditionalConfiguration()
        additionalConfiguration.conversationsStyle = conversationStyle
        additionalConfiguration.textFormatter = textFormatter
        lastMessage.attributedText = ChatConfigurator.getDataSource().getLastConversationMessage(conversation: conversation, additionalConfiguration: additionalConfiguration)
        markFlaggedAttachments(of: lastMessage.attributedText, on: lastMessage)
        
        if let lastMessage = conversation.lastMessage, lastMessage.parentMessageId != 0 {
            subTitleImage.image = UIImage(
                named: "messages-thread",
                in: CometChatUIKit.bundle,
                compatibleWith: nil
            )?.withRenderingMode(
                .alwaysTemplate
            )
            subTitleImage.tintColor = conversationStyle.messageTypeImageTint
            lastStackView.addArrangedSubview(subTitleImage)
        } else {
            if !disableReceipt {
                if LoggedInUserInformation.isLoggedInUser(uid: conversation.lastMessage?.sender?.uid) &&
                    conversation.lastMessage?.messageCategory != .action
                {
                    lastStackView.addArrangedSubview(reciept)
                }
            }
        }
        
        lastStackView.addArrangedSubview(lastMessage)
        
        if isTypingEnabled {
            subTitleView.addArrangedSubview(typing)
        } else {
            subTitleView.addArrangedSubview(lastStackView)
        }
        
        return subTitleView
    }
    
}
