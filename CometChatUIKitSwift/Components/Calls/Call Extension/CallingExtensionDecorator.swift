//
//  File.swift
//  
//
//  Created by Pushpsen Airekar on 14/03/23.
//
import CometChatSDK
import UIKit
import Foundation


#if canImport(CometChatCallsSDK)

class CallingExtensionDecorator: DataSourceDecorator {
    
    var callCategoryConstant = "call"
    var audioCallTypeConstant = "audio"
    var videoCallTypeConstant = "video"
    var conferenceCallTypeConstant = "meeting"
    var callingConfiguration: CallingConfiguration?
    var anInterface : DataSource?
    var spacer: String = "       "
    private var call: Call?
    
    private override init(dataSource: DataSource) {
        super.init(dataSource: dataSource)
        self.anInterface = dataSource
    }
    
    public convenience init(dataSource: DataSource, configuration: CallingConfiguration?) {
        self.init(dataSource: dataSource)
        if let uiKitSettings = CometChatUIKit.uiKitSettings {
            CometChatUIKit.callsSDKInitStarted()
            let onInitSuccess: (String) -> Void = { _ in CometChatUIKit.callsSDKInitFinished(success: true) }
            let onInitError: (CometChatCallException?) -> Void = { error in
                CometChatLogger.error("CometChatCalls initialization failed: \(error?.errorDescription ?? "unknown error")")
                CometChatUIKit.callsSDKInitFinished(success: false)
            }
            if CometChatUIKit.isInitializedFromSettings {
                // AI agent skills path: telemetry-aware init reads cometchat-settings.json
                // and reports integrationSource = "ai-agent" to Calls telemetry.
                CometChatCalls.initFromSettings(onSuccess: onInitSuccess, onError: onInitError)
            } else {
                let callAppSettings = CallAppSettingsBuilder()
                    .setAppId(uiKitSettings.appID)
                    .setRegion(uiKitSettings.region)
                    .build()

                CometChatCalls.init(callsAppSettings: callAppSettings, onSuccess: onInitSuccess, onError: onInitError)
            }
        }
        self.callingConfiguration = configuration
        disconnect()
        connect()
    }
    
    @discardableResult
    public func connect() -> Self {
        CometChat.addCallListener("call-decorator-call-listener", self)
        return self
    }
    
    @discardableResult
    public func disconnect() -> Self {
        CometChat.removeCallListener("call-decorator-call-listener")
        return self
    }
    
    override func getAllMessageTypes() -> [String]? {
        var messageTypes = super.getAllMessageTypes()
        messageTypes?.append(audioCallTypeConstant)
        messageTypes?.append(videoCallTypeConstant)
        messageTypes?.append(conferenceCallTypeConstant)
        return messageTypes
    }
    
    override func getAllMessageCategories() -> [String]? {
        var messageCategories = super.getAllMessageCategories() ?? []
        if !messageCategories.contains(obj: callCategoryConstant) {
            messageCategories.append(callCategoryConstant)
        }
        return messageCategories
    }
    
    override func getAllMessageTemplates(additionalConfiguration: AdditionalConfiguration?) -> [CometChatMessageTemplate] {
        var templates = super.getAllMessageTemplates(additionalConfiguration: additionalConfiguration)
        templates.append(getAudioCallTemplate(additionalConfiguration: additionalConfiguration))
        templates.append(getVideoCallTemplate(additionalConfiguration: additionalConfiguration))
        templates.append(getConferenceCallTemplate(additionalConfiguration: additionalConfiguration ?? AdditionalConfiguration()))
        return templates
    }

    public func getAudioCallTemplate(additionalConfiguration: AdditionalConfiguration?) -> CometChatMessageTemplate {
        return CometChatMessageTemplate(category: MessageCategoryConstants.call, type: audioCallTypeConstant, contentView: { [weak self] message, alignment, controller in
            guard let this = self else { return UIView() }
            guard let message = message as? Call else { return UIView() }
            return this.getCallActionBubble(call: message, additionalConfiguration: additionalConfiguration ?? AdditionalConfiguration())
        }, bubbleView: nil, headerView: nil, footerView: nil, bottomView: nil, options: nil)
    }
    
    public func getVideoCallTemplate(additionalConfiguration: AdditionalConfiguration?) -> CometChatMessageTemplate {
        return CometChatMessageTemplate(category: MessageCategoryConstants.call, type: videoCallTypeConstant, contentView: { [weak self] message, alignment, controller in
            guard let this = self else { return UIView() }
            guard let message = message as? Call else { return UIView() }
            return this.getCallActionBubble(call: message, additionalConfiguration: additionalConfiguration ?? AdditionalConfiguration())
        }, bubbleView: nil, headerView: nil, footerView: nil, bottomView: nil, options: nil)
    }
    
    public func getCallActionBubble(call: Call, additionalConfiguration: AdditionalConfiguration) -> UIView {
        let view = UIView().withoutAutoresizingMaskConstraints()

        self.call = call
        let isLoggedInUser: Bool = (call.callInitiator as? User)?.uid == LoggedInUserInformation.getUID()
        
        let callType = call.callType
        var icon : String = ""
        var callStatusText = ""
        var textColor: UIColor = additionalConfiguration.callActionBubbleStyle.callTextColor
        var textFont: UIFont = additionalConfiguration.callActionBubbleStyle.callTextFont
        var iconTintColor: UIColor = additionalConfiguration.callActionBubbleStyle.callImageTintColor
        
        switch call.callStatus {
        case .initiated:
            callStatusText = isLoggedInUser ? "OUTGOING_CALL".localize() : "INCOMING_CALL".localize()
            if !isLoggedInUser{
                icon = callType == .audio ? "phone.arrow.down.left" : "arrow.down.left.video"
            }else{
                icon = callType == .audio ? "phone.arrow.up.right" : "arrow.up.right.video"
            }

        case .unanswered:
            callStatusText = "MISSED_CALL".localize()
            icon = callType == .audio ? "phone.arrow.down.left" : "arrow.down.left.video"
            textColor = additionalConfiguration.callActionBubbleStyle.missedCallTextColor
            textFont = additionalConfiguration.callActionBubbleStyle.missedCallTextFont
            iconTintColor = additionalConfiguration.callActionBubbleStyle.missedCallImageTintColor

        case .rejected:
            callStatusText = "CALL_REJECTED".localize()
            icon = callType == .audio ? "phone" : "video"

        case .cancelled:
            callStatusText = "CALL_CANCELLED".localize()
            icon = callType == .audio ? "phone" : "video"

        case .busy:
            callStatusText = "CALL_BUSY".localize()
            icon = callType == .audio ? "phone.arrow.down.left" : "arrow.down.left.video"
            textColor = additionalConfiguration.callActionBubbleStyle.callTextColor
            iconTintColor = additionalConfiguration.callActionBubbleStyle.callImageTintColor

        case .ended:
            callStatusText = "CALL_ENDED".localize()
            icon = callType == .audio ? "phone" : "video"

        case .ongoing:
            callStatusText = "CALL_ACCEPTED".localize()
            icon = callType == .audio ? "phone" : "video"
        @unknown default:
            callStatusText = "CALL_CANCELLED".localize()
        }

        let callStatusItem = createCallStatusItem(iconName: icon, image: additionalConfiguration.callActionBubbleStyle.callImage, title: callStatusText, textColor: textColor, textFont: textFont, imageTintColor: iconTintColor)
        view.addSubview(callStatusItem)
        
        callStatusItem.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: CometChatSpacing.Padding.p2).isActive = true
        callStatusItem.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -CometChatSpacing.Padding.p2).isActive = true
        callStatusItem.heightAnchor.constraint(equalToConstant: 32).isActive = true
        callStatusItem.centerYAnchor.constraint(equalTo: view.centerYAnchor).isActive = true
        view.heightAnchor.constraint(equalToConstant: 32).isActive = true
        return view
    }

    private func createCallStatusItem(iconName: String, image: UIImage? = nil, title: String, textColor: UIColor, textFont: UIFont, imageTintColor: UIColor) -> UIStackView {
        let itemStackView = UIStackView().withoutAutoresizingMaskConstraints()
        itemStackView.axis = .horizontal
        itemStackView.alignment = .center
        itemStackView.distribution = .fill
        itemStackView.spacing = CometChatSpacing.Padding.p1

        let iconImageView = UIImageView()
        // A style-supplied call image replaces the per-status glyph.
        // Every call glyph that carries a direction arrow (phone.arrow.*, arrow.*.video) is flagged so it follows the
        // kit's direction and the incoming/outgoing arrow mirrors for voice and video alike. A style-supplied image and
        // the arrowless glyphs (phone, video) are not touched, so they stay as drawn.
        let systemImage = UIImage(systemName: iconName)
        let hasDirectionArrow = iconName.hasPrefix("phone.arrow.") || (iconName.hasPrefix("arrow.") && iconName.hasSuffix(".video"))
        iconImageView.image = image ?? (hasDirectionArrow ? systemImage?.imageFlippedForRightToLeftLayoutDirection() : systemImage)
        iconImageView.tintColor = imageTintColor
        iconImageView.contentMode = .scaleAspectFit

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.textColor = textColor
        titleLabel.font = textFont
        titleLabel.adjustsFontForContentSizeCategory = true

        itemStackView.addArrangedSubview(iconImageView)
        itemStackView.addArrangedSubview(titleLabel)
        iconImageView.pin(anchors: [.height, .width], to: 20)

        return itemStackView
    }

    
    public func getConferenceCallTemplate(additionalConfiguration: AdditionalConfiguration) -> CometChatMessageTemplate {
        return CometChatMessageTemplate(category: MessageCategoryConstants.custom, type: conferenceCallTypeConstant, contentView: { [weak self] message, alignment, controller in
            
            guard let this = self else { return UIView() }
            guard let call = message as? CustomMessage else { return UIView() }
            if (call.deletedAt != 0.0) {
                if let deletedBubble = this.getDeleteMessageBubble(messageObject: call, additionalConfiguration: additionalConfiguration) {
                    return deletedBubble
                }
            }
            
            let callBubble = CometChatCallBubble()
            callBubble.callType = ((((message as? CustomMessage)?.customData?["callType"] as? String) ?? "") == "audio") ? .audio : .video
            callBubble.widthAnchor.constraint(equalToConstant: 240).isActive = true
            callBubble.dateLabel.text = this.formatDate(from: Double(call.sentAt))
            
            if message?.sender?.uid == CometChat.getLoggedInUser()?.uid{
                callBubble.style = additionalConfiguration.messageBubbleStyle.outgoing.callBubbleStyle
            }else{
                callBubble.style = additionalConfiguration.messageBubbleStyle.incoming.callBubbleStyle
            }
            
            callBubble.setOnClick { [weak self, weak controller, weak callBubble] callType in
                guard let this = self else { return }
                
                if let customCallback = this.callingConfiguration?.callBubbleConfiguration?.onClick {
                    customCallback()
                    return
                }
                
                if let customData = call.customData, let sessionID = customData["sessionID"] as? String {
                    DispatchQueue.main.async {
                        let ongoingCall = CometChatOngoingCall()
                        ongoingCall.set(sessionId: sessionID)
                        let group = message?.receiver as? Group
                        var user: User?
                        if group == nil {
                            if (message?.receiver as? User)?.uid == CometChat.getLoggedInUser()?.uid {
                                user = message?.sender as? User
                            } else {
                                user = message?.receiver as? User
                            }
                        }
                        if let callSettingsBuilder = this.callingConfiguration?.groupCallSettingsBuilder?(user, group, false) {
                            ongoingCall.set(callSettingsBuilder: callSettingsBuilder)
                        } else {
                            var callSettingsBuilder = CallingDefaultBuilder.callSettingsBuilder as? CometChatCallsSDK.CallSettingsBuilder
                            callSettingsBuilder = callSettingsBuilder?.setIsAudioOnly(callType == .audio ? true : false)
                            if callType == .video {
                                callSettingsBuilder = callSettingsBuilder?.setDefaultAudioMode("SPEAKER")
                            }
                            ongoingCall.set(callSettingsBuilder: callSettingsBuilder)
                        }
                        ongoingCall.set(callWorkFlow: .directCalling)
                        ongoingCall.modalPresentationStyle = .fullScreen
                        // Opens in the direction of the list the bubble sits in, not the app's.
                        if let host = callBubble?.kitEnclosingHost {
                            host.kitPresent(ongoingCall, from: controller, animated: true)
                        } else {
                            controller?.present(ongoingCall, animated: true)
                        }
                    }
                }
            }
            return callBubble
            
        }, bubbleView: nil, headerView: nil, footerView: nil) { message, alignment, controller in
            guard let message = message else { return nil }
            return ChatConfigurator.getDataSource().getBottomView(message: message, controller: controller, alignment: alignment, additionalConfiguration: additionalConfiguration)
        } options: { message, group, controller in
            guard let message = message, let user = LoggedInUserInformation.getUser() else { return [] }
            return ChatConfigurator.getDataSource().getCommonOptions(loggedInUser: user, messageObject: message, controller: controller, group: group, additionalConfiguration: additionalConfiguration)
        }
        
    }
    
    func formatDate(from timestamp: Double) -> String {
        let date = Date(timeIntervalSince1970: timestamp)
        let dateFormatter = DateFormatter()
        dateFormatter.locale = CometChatLocalize.formattingLocale
        dateFormatter.dateFormat = "dd MMM, hh:mm a"
        return dateFormatter.string(from: date)
    }
    
    override func getId() -> String {
        return "Call"
    }
    
    override func getLastConversationMessage(conversation: Conversation, additionalConfiguration: AdditionalConfiguration?) -> NSAttributedString? {
        
        if let lastMessage = conversation.lastMessage as? CustomMessage, lastMessage.type == conferenceCallTypeConstant, let additionalConfiguration {
            if lastMessage.sender?.uid == LoggedInUserInformation.getUID() {
                if (lastMessage.customData?["callType"] as? String ?? "") == "video" {
                    return addImageToText(text: ConversationConstants.youInitiatedGroupCall, image: "initiated_video_call", flipsForRightToLeft: true, additionalConfiguration: additionalConfiguration)
                } else {
                    return addImageToText(text: ConversationConstants.youInitiatedGroupAudioCall, image: "initiated_voice_call", flipsForRightToLeft: true, additionalConfiguration: additionalConfiguration)
                }
                
            } else {
                if let sender = lastMessage.sender?.name {
                    if (lastMessage.customData?["callType"] as? String ?? "") == "video" {
                        return addImageToText(text: sender + " " + ConversationConstants.hasIntiatedGroupCall, image: "received_video_call", flipsForRightToLeft: true, additionalConfiguration: additionalConfiguration)
                    } else {
                        return addImageToText(text: sender + " " + ConversationConstants.hasIntiatedGroupAudioCall, image: "received_voice_call", flipsForRightToLeft: true, additionalConfiguration: additionalConfiguration)
                    }
                }
            }
        } else if let call = conversation.lastMessage as? Call {
            let isLoggedInUser: Bool = (call.callInitiator as? User)?.uid == LoggedInUserInformation.getUID()
            switch call.callStatus {
            case .initiated:
                return NSAttributedString(string: isLoggedInUser ? "OUTGOING_CALL".localize() : "INCOMING_CALL".localize())
            case .unanswered:
                return NSAttributedString(string: isLoggedInUser ? "CALL_UNANSWERED".localize() :  "MISSED_CALL".localize())
            case .rejected:
                return NSAttributedString(string: isLoggedInUser ? "CALL_REJECTED".localize() : "MISSED_CALL".localize())
            case .cancelled:
                return NSAttributedString(string: isLoggedInUser ? "CALL_CANCELLED".localize() : "MISSED_CALL".localize())
            case .busy:
                return NSAttributedString(string: isLoggedInUser ? "CALL_REJECTED".localize() : "CALL_BUSY".localize())
            case .ended:
                return NSAttributedString(string: "CALL_ENDED".localize())
            case .ongoing:
                return NSAttributedString(string: "CALL_ACCEPTED".localize())
            @unknown default: break
            }
        }

        return super.getLastConversationMessage(conversation: conversation, additionalConfiguration: additionalConfiguration)
    }
    
    override func getAuxiliaryHeaderMenu(user: User?, group: Group?, controller: UIViewController?, id: [String: Any]?, additionalConfiguration: AdditionalConfiguration) -> UIStackView? {
        if let user = user, user.blockedByMe != true {
            let callButton = CometChatCallButtons(width: 24, height: 24)
            callButton.set(controller: controller)
            callButton.set(user: user)
            setupConfigurationFor(callButton: callButton, additionalConfiguration: additionalConfiguration)
            return callButton
        }
        if let group = group {
            let callButton = CometChatCallButtons(width: 24, height: 24)
            callButton.set(controller: controller)
            callButton.set(group: group)
            setupConfigurationFor(callButton: callButton, additionalConfiguration: additionalConfiguration)
            return callButton
        }
        return nil
    }
    
    private func setupConfigurationFor(callButton: CometChatCallButtons, additionalConfiguration: AdditionalConfiguration) {
        if let outgoingCallConfiguration = self.callingConfiguration?.outgoingCallConfiguration {
            callButton.set(outgoingCallConfiguration: outgoingCallConfiguration)
        }
        
        if let callButtonConfiguration = callingConfiguration?.callButtonConfiguration {

            if let hideVoiceCall = callButtonConfiguration.hideVoiceCall {
                callButton.voiceCallButton?.isHidden = hideVoiceCall
                callButton.hideVoiceCallButton = hideVoiceCall
            }
            
            if let hideVideoCall = callButtonConfiguration.hideVideoCall {
                callButton.videoCallButton?.isHidden = hideVideoCall
                callButton.hideVideoCallButton = hideVideoCall
            }
            
            if let onError = callButtonConfiguration.onError {
                callButton.set(onError: onError)
            }
            
            if let callSettingsBuilder = callButtonConfiguration.callSettingsBuilder {
                callButton.set(callSettingsBuilder: callSettingsBuilder)
            }
            
            if let outgoingCallConfiguration = callButtonConfiguration.outgoingCallConfiguration {
                callButton.set(outgoingCallConfiguration: outgoingCallConfiguration)
            }
            
        }
        
        if additionalConfiguration.hideVoiceCallButton{
            callButton.voiceCallButton?.isHidden = true
            callButton.hideVoiceCallButton = true
        }
        
        if additionalConfiguration.hideVideoCallButton{
            callButton.videoCallButton?.isHidden = true
            callButton.hideVideoCallButton = true
        }
    }
    
}

extension CallingExtensionDecorator: CometChatCallDelegate {
    
    func onIncomingCallReceived(incomingCall: CometChatSDK.Call?, error: CometChatSDK.CometChatException?) {
        
        if CometChatUIKit.uiKitSettings?.enableIncomingCall == false { return }
        if (incomingCall?.callInitiator as? User)?.uid == CometChat.getLoggedInUser()?.uid { return }
        
        DispatchQueue.main.async {
            if let call = incomingCall {
                let incomingCall = CometChatIncomingCall().set(call: call)
                if let incomingCallConfiguration = self.callingConfiguration?.incomingCallConfiguration {
                    if let disableSoundForCalls = incomingCallConfiguration.disableSoundForCalls {
                        incomingCall.disable(soundForCalls: disableSoundForCalls)
                    }
                    if let customSoundForCalls = incomingCallConfiguration.customSoundForCalls {
                        incomingCall.set(customSoundForCalls: customSoundForCalls)
                    }
                    if let callSettingsBuilder = incomingCallConfiguration.callSettingsBuilder {
                        incomingCall.set(callSettingsBuilder: callSettingsBuilder)
                    }
                    if let onCancelClick = incomingCallConfiguration.onCancelClick{
                        incomingCall.set(onCancelClick: onCancelClick)
                    }
                    if let onAcceptClick = incomingCallConfiguration.onAcceptClick{
                        incomingCall.set(onAcceptClick: onAcceptClick)
                    }
                    
                    if let titleView = incomingCallConfiguration.titleView{
                        incomingCall.set(titleView: titleView)
                    }
                    if let subtitleView = incomingCallConfiguration.subtitleView{
                        incomingCall.set(subtitleView: subtitleView)
                    }
                    if let trailView = incomingCallConfiguration.trailView{
                        incomingCall.set(trailView: trailView)
                    }
                    if let leadingView = incomingCallConfiguration.leadingView{
                        incomingCall.set(leadingView: leadingView)
                    }
                    if let listItemView = incomingCallConfiguration.listItemView{
                        incomingCall.set(listItemView: listItemView)
                    }
                }
                
                incomingCall.modalPresentationStyle = .overCurrentContext
                if let window = UIApplication.shared.windows.first , let rootViewController = window.rootViewController {
                    rootViewController.present(incomingCall, animated: true, completion: nil)
                }
            }
        }
    }
    
    func onOutgoingCallAccepted(acceptedCall: CometChatSDK.Call?, error: CometChatSDK.CometChatException?) {}
    
    func onOutgoingCallRejected(rejectedCall: CometChatSDK.Call?, error: CometChatSDK.CometChatException?) {}
    
    func onIncomingCallCancelled(canceledCall: CometChatSDK.Call?, error: CometChatSDK.CometChatException?) {}
}
#endif
