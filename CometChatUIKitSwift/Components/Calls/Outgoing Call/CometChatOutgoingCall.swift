//
//  CometChatOutgoingCall.swift
//  
//
//  Created by Pushpsen Airekar on 08/03/23.
//

import UIKit
import CometChatSDK

#if canImport(CometChatCallsSDK)

open class CometChatOutgoingCall: UIViewController {
    /// Layout direction state (ENG-41328); the global is captured when the object is created.
    let kitDirection = CometChatLayoutDirectionState()

    /// Keeps the layout direction pushed to views added since the last pass (ENG-41328).
    open override func viewDidLayoutSubviews() {
        kitApplyLayoutDirection()
        super.viewDidLayoutSubviews()
    }

    
    public lazy var avatarTopView: UIView = {
        let avatarView = UIView().withoutAutoresizingMaskConstraints()
        avatarView.pin(anchors: [.height, .width], to: 150)
        avatarView.backgroundColor = .clear
        return avatarView
    }()

    public lazy var avatar: CometChatAvatar = {
        let avatarView = CometChatAvatar(frame: .zero).withoutAutoresizingMaskConstraints()
        avatarView.pin(anchors: [.height, .width], to: 120)
        avatarView.setAvatar(avatarUrl: (call?.receiver as? User)?.avatar, with: (call?.receiver as? User)?.name)
        return avatarView
    }()
    
    public lazy var titleContainerView: UIView = {
        let view = UIView().withoutAutoresizingMaskConstraints()
        view.backgroundColor = .clear
        return view
    }()
    
    public lazy var subtitleContainerView: UIView = {
        let view = UIView().withoutAutoresizingMaskConstraints()
        view.backgroundColor = .clear
        return view
    }()
    
    public lazy var nameLabel: UILabel = {
        let nameLabel = UILabel().withoutAutoresizingMaskConstraints()
        nameLabel.textAlignment = .center
        // A user set on the screen wins; otherwise the call's receiver, user or group.
        nameLabel.text = user?.name ?? (call?.receiver as? User)?.name ?? (call?.receiver as? Group)?.name ?? ""
        return nameLabel
    }()
    
    public lazy var callingLabel: UILabel = {
        let callingLabel = UILabel().withoutAutoresizingMaskConstraints()
        callingLabel.textAlignment = .center
        callingLabel.text = "CALLING".localize()
        return callingLabel
    }()
    
    public lazy var declineButtonView: UIView = {
        let view = UIButton().withoutAutoresizingMaskConstraints()
        view.pin(anchors: [.height, .width], to: 100)
        view.backgroundColor = .clear
        return view
    }()
    
    public lazy var declineButton: UIButton = {
        let declineButton = UIButton().withoutAutoresizingMaskConstraints()
        declineButton.pin(anchors: [.height, .width], to: 54)
        declineButton.roundViewCorners(corner: .init(cornerRadius: 27))
        declineButton.addTarget(self, action: #selector(onDeclineButtonTapped), for: .primaryActionTriggered)
        return declineButton
    }()
    
    public lazy var containerView: UIView = {
        let containerView = UIView().withoutAutoresizingMaskConstraints()
        return containerView
    }()
    
    public static var style = OutgoingCallStyle()
    public static var avatarStyle = CometChatAvatar.style
    public var avatarStyle = CometChatOutgoingCall.avatarStyle
    public var style = CometChatOutgoingCall.style
    var onError: ((_ error: CometChatException) -> Void)?
    var titleView: ((_ call: Call) -> UIView)?
    var subtitleView: ((_ call: Call) -> UIView)?
    var cancelView: ((_ call: Call) -> UIView)?
    var avatarView: ((_ call: Call) -> UIView)?
        
    public var call: Call?
    public var user: User?
    public var declineButtonText: String = "CANCEL".localize()
    public var declineButtonIcon: UIImage = UIImage(systemName: "xmark") ?? UIImage()
    public var disableSoundForCalls: Bool = false
    public var customSoundForCalls: URL?
    public var fullscreenView: UIView?
    public var buttonStyle = ButtonStyle()
    public var outgoingCallStyle = OutgoingCallStyle()
    var onCancelClick: ((_ call: Call?, _ controller: UIViewController?) -> Void)?
    var viewModel =  OutgoingCallViewModel()
    var callSettingsBuilder: CallSettingsBuilder?
    
    private var declineButtonBottomConstraint: NSLayoutConstraint?
    
    open override func viewDidLoad() {
        super.viewDidLoad()

        if !disableSoundForCalls {
            CometChatSoundManager().play(sound: .outgoingCall, customSound: customSoundForCalls)
        }
         
        // Weak self everywhere: the view model is owned by this screen, so a strong capture
        // keeps the screen (and the ongoing call screen it presents) alive after dismissal.
        viewModel.onOutgoingCallAccepted = { [weak self] call in
            DispatchQueue.main.async {
                guard let this = self else { return }
                let ongoingCall = CometChatOngoingCall()
                let callSettingsBuilder = this.callSettingsBuilder ?? CometChatCallsSDK.CallSettingsBuilder()
                    .setDefaultAudioMode(this.call?.callType == .audio ? "EARPIECE" : "SPEAKER")
                    .setIsAudioOnly(this.call?.callType == .audio)
                ongoingCall.set(callSettingsBuilder: callSettingsBuilder)
                ongoingCall.modalPresentationStyle = .fullScreen
                ongoingCall.set(sessionId: call.sessionID ?? "")
                ongoingCall.set(call: call)
                ongoingCall.set(callWorkFlow: .defaultCalling)
                CometChatSoundManager().pause()
                weak var pvc = this.presentingViewController
                this.dismiss(animated: false, completion: {
                    this.kitPresent(ongoingCall, from: pvc, animated: false)
                })
            }
        }
        
        viewModel.onError = { [weak self] _ in
            DispatchQueue.main.async {
                CometChatSoundManager().pause()
                self?.dismiss(animated: true)
            }
        }
        
        viewModel.onOutgoingCallRejected = { [weak self] call in
            DispatchQueue.main.async {
                CometChatSoundManager().pause()
                self?.dismiss(animated: true)
            }
        }
        
        buildUI()
        setupStyle()
        addCustomViews()
    }
    
    open override func viewWillAppear(_ animated: Bool) {
        viewModel.connect()
    }
    
    open override func viewWillDisappear(_ animated: Bool) {
        viewModel.disconnect()
    }
    
    open func buildUI() {
        
        var constraintsToActive = [NSLayoutConstraint]()
        
        view.addSubview(titleContainerView)
        
        titleContainerView.embed(nameLabel)
        constraintsToActive += [
            titleContainerView.centerXAnchor.pin(equalTo: view.centerXAnchor),
            titleContainerView.topAnchor.pin(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 80)
        ]
        
        view.addSubview(subtitleContainerView)
        subtitleContainerView.embed(callingLabel)
        
        constraintsToActive += [
            subtitleContainerView.centerXAnchor.pin(equalTo: titleContainerView.centerXAnchor),
            subtitleContainerView.topAnchor.pin(equalTo: titleContainerView.bottomAnchor, constant: 5)
        ]
        
        view.addSubview(avatarTopView)
        constraintsToActive += [
            avatarTopView.topAnchor.pin(equalTo: subtitleContainerView.bottomAnchor, constant: CometChatSpacing.Margin.m10),
            avatarTopView.centerXAnchor.pin(equalTo: titleContainerView.centerXAnchor)
        ]
        
        avatarTopView.addSubview(avatar)
        avatar.pin(anchors: [.centerX, .centerY], to: avatarTopView)
        
        
        view.addSubview(declineButtonView)
        constraintsToActive += [
            declineButtonView.centerXAnchor.pin(equalTo: view.centerXAnchor),
        ]
        
        let bottom = declineButtonView.bottomAnchor.pin(equalTo: view.bottomAnchor, constant: -80)
        declineButtonBottomConstraint = bottom
        constraintsToActive.append(bottom)
        
        declineButtonView.addSubview(declineButton)
        declineButton.pin(anchors: [.centerX, .centerY], to: declineButtonView)
        
        NSLayoutConstraint.activate(constraintsToActive)
        
        updateDeclineButtonBottomConstraint()
    }
    
    private func updateDeclineButtonBottomConstraint() {
        // Example: smaller bottom padding in landscape compact height
        let isCompactHeight = traitCollection.verticalSizeClass == .compact
        let constant: CGFloat = isCompactHeight ? -10 : -80
        declineButtonBottomConstraint?.constant = constant
        view.layoutIfNeeded()
    }
    
    open override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        updateDeclineButtonBottomConstraint()
    }
    
    func addCustomViews(){
        if let fullscreenView = fullscreenView {
            // The full-screen view replaces the whole default layout.
            view.subviews.forEach({$0.removeFromSuperview()})
            view.embed(fullscreenView)
            return
        }

        if let call = call, let titleView = titleView?(call){
            self.titleContainerView.subviews.forEach({$0.removeFromSuperview()})
            self.titleContainerView.embed(titleView)
        }
        
        if let call = call, let subtitleView = subtitleView?(call){
            self.subtitleContainerView.subviews.forEach({$0.removeFromSuperview()})
            self.subtitleContainerView.embed(subtitleView)
        }
        
        if let call = call, let avatarView = avatarView?(call){
            self.avatarTopView.subviews.forEach({$0.removeFromSuperview()})
            self.avatarTopView.embed(avatarView)
        }
        
        if let call = call, let cancelView = cancelView?(call){
            self.declineButtonView.subviews.forEach({$0.removeFromSuperview()})
            self.declineButtonView.embed(cancelView)
        }
    }
    
    open func setupStyle() {
        view.backgroundColor = style.backgroundColor
        view.roundViewCorners(corner: style.cornerRadius)
        view.borderWith(width: style.borderWidth)
        view.borderColor(color: style.borderColor)
        nameLabel.textColor = style.nameTextColor
        nameLabel.font = style.nameTextFont
        nameLabel.adjustsFontForContentSizeCategory = true
        callingLabel.textColor = style.callTextColor
        callingLabel.font = style.callTextFont
        callingLabel.adjustsFontForContentSizeCategory = true
        declineButton.setImage(style.declineButtonIcon, for: .normal)
        declineButton.accessibilityLabel = "a11y_decline_call".localize()
        declineButton.backgroundColor = style.declineButtonBackgroundColor
        declineButton.tintColor = style.declineButtonIconTint
        if let radius = style.declineButtonCornerRadius{
            declineButton.roundViewCorners(corner: radius)
        }
        declineButton.borderWith(width: style.declineButtonBorderWidth)
        declineButton.borderColor(color: style.declineButtonBorderColor)
        avatar.style = avatarStyle
    }
    
    @objc open func onDeclineButtonTapped() {
        self.dismiss(animated: true)
        if !disableSoundForCalls {
            CometChatSoundManager().pause()
        }
        if let onCancelClick = onCancelClick?(call, self){
            onCancelClick
        }else{
            if let sessionID = call?.sessionID {
                CometChat.rejectCall(sessionID: sessionID, status: .cancelled) { call in
                    guard let call = call else { return }
                    CometChatCallEvents.ccCallRejected(call: call)
                    CometChat.clearActiveCall()
                    DispatchQueue.main.async {[weak self] in
                        self?.dismiss(animated: true)
                    }
                    CometChatLogger.debug("Call Cancelled Success")
                } onError: { error in
                    CometChatLogger.error("Call Cancelled Error: \(String(describing: error?.errorDescription))")
                    DispatchQueue.main.async {[weak self] in
                        self?.dismiss(animated: true)
                    }
                }

            }
        }
    }
}
#endif
