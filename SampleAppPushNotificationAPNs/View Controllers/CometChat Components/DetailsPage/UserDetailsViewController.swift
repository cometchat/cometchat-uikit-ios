//
//  DeatilsViewController.swift
//  Sample App
//
//  Created by Suryansh on 22/07/24.
//

import UIKit
import CometChatSDK
import CometChatUIKitSwift

class UserDetailsViewController: UIViewController, CometChatConversationEventListener {

    // MARK: - UI Components
    public var user: User?
    public let scrollView = UIScrollView()
    public let contentView = UIView()
    
    public lazy var userImageView: CometChatAvatar = {
        let imageView = CometChatAvatar(frame: .null)
        imageView.translatesAutoresizingMaskIntoConstraints = false
        imageView.setAvatar(avatarUrl: user?.avatar ?? "", with: user?.name ?? "")
        imageView.heightAnchor.constraint(equalToConstant: 120).isActive = true
        imageView.widthAnchor.constraint(equalToConstant: 120).isActive = true
        imageView.layer.cornerRadius = 60
        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.style.textFont = CometChatTypography.Title.bold
        return imageView
    }()
    
    public lazy var userNameLabel: UILabel = {
        let label = UILabel()
        label.text = user?.name ?? ""
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = CometChatTypography.Heading2.medium
        label.textColor = CometChatTheme.textColorPrimary
        label.textAlignment = .center
        return label
    }()
    
    public lazy var statusLabel: UILabel = {
        let label = UILabel()
        if user?.blockedByMe == true { label.isHidden = true }
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = CometChatTypography.Caption1.regular
        label.textColor = CometChatTheme.textColorSecondary
        label.textAlignment = .center
        return label
    }()
    
    public lazy var buttonContainerStackView : UIStackView = {
        let stackView = UIStackView()
        stackView.translatesAutoresizingMaskIntoConstraints = false
        stackView.axis = .horizontal
        stackView.distribution = .fillEqually
        stackView.spacing = CometChatSpacing.Padding.p2
        stackView.heightAnchor.constraint(equalToConstant: 75).isActive = true
        return stackView
    }()
    
    public lazy var separatorView : UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.backgroundColor = CometChatTheme.borderColorLight
        view.translatesAutoresizingMaskIntoConstraints = false
        view.heightAnchor.constraint(equalToConstant: 2).isActive = true
        return view
    }()
    
    #if canImport(CometChatCallsSDK)
    public lazy var audioCallButton: CometChatCallButtons = {
        let callButton = CometChatCallButtons(width: 40, height: 75)
        callButton.set(controller: self)
        callButton.style.audioCallIconTint = CometChatTheme.primaryColor
        callButton.style.audioCallIconTint = CometChatTheme.primaryColor
        callButton.style.audioCallTextFont = CometChatTypography.Body.regular
        callButton.style.audioCallTextColor = CometChatTheme.textColorSecondary
        callButton.translatesAutoresizingMaskIntoConstraints = false
        callButton.hideVideoCallButton = true
        callButton.voiceCallIconText = "VOICE".localize()
        if let user = user { callButton.set(user: user) }
        callButton.layer.borderWidth = 1
        callButton.layer.borderColor = CometChatTheme.borderColorDefault.cgColor
        callButton.layer.cornerRadius = 8
        if let user = user { callButton.set(user: user) }
        return callButton
    }()
    
    public lazy var videoCallButton: CometChatCallButtons = {
        let callButton = CometChatCallButtons(width: 40, height: 75)
        callButton.set(controller: self)
        callButton.style.videoCallIconTint = CometChatTheme.primaryColor
        callButton.style.videoCallTextFont = CometChatTypography.Body.regular
        callButton.style.videoCallTextColor = CometChatTheme.textColorSecondary
        callButton.translatesAutoresizingMaskIntoConstraints = false
        callButton.hideVoiceCallButton = true
        callButton.videoCallIconText = "MESSAGE_VIDEO".localize()
        if let user = user { callButton.set(user: user) }
        callButton.layer.borderWidth = 1
        callButton.layer.borderColor = CometChatTheme.borderColorDefault.cgColor
        callButton.layer.cornerRadius = 8
        if let user = user { callButton.set(user: user) }
        return callButton
    }()
    #endif
    
    public var listenerRandomID = Date().timeIntervalSince1970
    
    public lazy var pinnedMessagesButton: UIButton = {
        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setTitle("PINNED_MESSAGES_LABEL".localize(), for: .normal)
        button.setTitleColor(CometChatTheme.textColorPrimary, for: .normal)
        button.setImage(UIImage(systemName: "pin"), for: .normal)
        button.tintColor = CometChatTheme.iconColorPrimary
        button.addTarget(self, action: #selector(openPinnedMessages), for: .primaryActionTriggered)

        let spacing: CGFloat = 8.0
        button.imageView?.contentMode = .scaleAspectFit
        button.titleEdgeInsets = UIEdgeInsets(top: 0, left: spacing, bottom: 0, right: -spacing)
        button.imageEdgeInsets = UIEdgeInsets(top: 0, left: -spacing, bottom: 0, right: 0)
        button.heightAnchor.constraint(equalToConstant: 24).isActive = true
        button.titleLabel?.font = CometChatTypography.Body.regular

        return button
    }()

    public lazy var blockButton: UIButton = {
        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setImage(UIImage(named: "block_image"), for: .normal)
        
        if user?.blockedByMe == false {
            button.tag = 0 // tag = 0 is blocked, tag = 1 is unblocked
            button.setTitle("BLOCK".localize(), for: .normal)
            button.setTitleColor(CometChatTheme.errorColor, for: .normal)
            button.tintColor = CometChatTheme.errorColor
        } else {
            button.tag = 1
            button.setTitle("UNBLOCK".localize(), for: .normal)
            button.tintColor = CometChatTheme.successColor
            button.setTitleColor(CometChatTheme.successColor, for: .normal)
        }
        
        // Set spacing between the image and title
        let spacing: CGFloat = 8.0
        button.imageView?.contentMode = .scaleAspectFit
        
        button.titleEdgeInsets = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: -spacing)
        button.imageEdgeInsets = UIEdgeInsets(top: 0, left: -spacing, bottom: 0, right: 0)
        button.heightAnchor.constraint(equalToConstant: 24).isActive = true
        
        // Ensure content is centered
        button.addTarget(self, action: #selector(showBlockAlert), for: .primaryActionTriggered)
        button.contentHorizontalAlignment = .center
        button.contentVerticalAlignment = .center
        button.titleLabel?.font = CometChatTypography.Body.regular
        return button
    }()
    
    public lazy var deleteChatButton: UIButton = {
        let button = UIButton()
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setTitle("DELETE_CHAT".localize(), for: .normal)
        button.setTitleColor(CometChatTheme.errorColor, for: .normal)
        button.setImage(UIImage(systemName: "trash"), for: .normal)
        button.tintColor = CometChatTheme.errorColor
        button.addTarget(self, action: #selector(showDeleteAlert), for: .primaryActionTriggered)
        
        let spacing: CGFloat = 8.0
        button.imageView?.contentMode = .scaleAspectFit
        button.titleEdgeInsets = UIEdgeInsets(top: 0, left: spacing, bottom: 0, right: -spacing)
        button.imageEdgeInsets = UIEdgeInsets(top: 0, left: -spacing, bottom: 0, right: 0)
        button.heightAnchor.constraint(equalToConstant: 24).isActive = true
        button.titleLabel?.font = CometChatTypography.Body.regular
        
        return button
    }()

    public var dateTimeFormatter: CometChatDateTimeFormatter?
    var conversation: Conversation? = nil
    
    // MARK: - Lifecycle Methods
    override public func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = CometChatTheme.backgroundColor01
        setupScrollView()
        setupLayout()
    }
    
    public init() {
        super.init(nibName: nil, bundle: nil)
        connect()
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override public func viewWillAppear(_ animated: Bool) {
        setupNavigationBar()
        if let user = user{
            updateUserStatus(user: user)
        }
    }
    
    deinit {
        disconnect()
    }
    
    // MARK: - Setup Navigation Bar
    public func setupNavigationBar() {
        navigationItem.title = "USER_INFO".localize()
        navigationController?.navigationBar.prefersLargeTitles = true
        navigationController?.navigationBar.tintColor = CometChatTheme.iconColorPrimary
    }
    
    // MARK: - Setup ScrollView and ContentView
    public func setupScrollView() {
        view.addSubview(scrollView)
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.topAnchor.constraint(equalTo: view.topAnchor).isActive = true
        scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor).isActive = true
        scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor).isActive = true
        scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor).isActive = true
        
        scrollView.addSubview(contentView)
        contentView.translatesAutoresizingMaskIntoConstraints = false
        contentView.topAnchor.constraint(equalTo: scrollView.topAnchor).isActive = true
        contentView.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor).isActive = true
        contentView.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor).isActive = true
        contentView.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor).isActive = true
        contentView.widthAnchor.constraint(equalTo: scrollView.widthAnchor).isActive = true
    }
    
    // MARK: - Setup Layout
    public func setupLayout() {
        
        var constantsToActive = [NSLayoutConstraint]()
        
        contentView.addSubview(userImageView)
        constantsToActive += [
            userImageView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 25),
            userImageView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor, constant: 0)
        ]
        
        contentView.addSubview(userNameLabel)
        constantsToActive += [
            userNameLabel.topAnchor.constraint(equalTo: userImageView.bottomAnchor, constant: CometChatSpacing.Padding.p3),
            userNameLabel.centerXAnchor.constraint(equalTo: userImageView.centerXAnchor, constant: 0)
        ]
        
        contentView.addSubview(statusLabel)
        constantsToActive += [
            statusLabel.topAnchor.constraint(equalTo: userNameLabel.bottomAnchor, constant: 3),
            statusLabel.centerXAnchor.constraint(equalTo: userNameLabel.centerXAnchor, constant: 0)
        ]
        
        contentView.addSubview(buttonContainerStackView)
        #if canImport(CometChatCallsSDK)
        buttonContainerStackView.addArrangedSubview(audioCallButton)
        buttonContainerStackView.addArrangedSubview(videoCallButton)
        #endif
        constantsToActive += [
            buttonContainerStackView.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: CometChatSpacing.Padding.p5),
            buttonContainerStackView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 60),
            buttonContainerStackView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -60)
        ]
        
        contentView.addSubview(separatorView)
        constantsToActive += [
            separatorView.topAnchor.constraint(equalTo: buttonContainerStackView.bottomAnchor, constant: CometChatSpacing.Padding.p5),
            separatorView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            separatorView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor)
        ]
        
        // Pinning can be off for the app, in which case the row is dropped entirely and
        // Block anchors straight to the separator.
        let showPinnedMessages = CometChat.isPinMessageEnabled()
        if showPinnedMessages {
            contentView.addSubview(pinnedMessagesButton)
            constantsToActive += [
                pinnedMessagesButton.topAnchor.constraint(equalTo: separatorView.bottomAnchor, constant: CometChatSpacing.Padding.p5),
                pinnedMessagesButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: CometChatSpacing.Padding.p5),
            ]
        }

        contentView.addSubview(blockButton)
        constantsToActive += [
            blockButton.topAnchor.constraint(equalTo: showPinnedMessages ? pinnedMessagesButton.bottomAnchor : separatorView.bottomAnchor, constant: CometChatSpacing.Padding.p5),
            blockButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: CometChatSpacing.Padding.p5),
        ]
        
        contentView.addSubview(deleteChatButton)
        constantsToActive += [
            deleteChatButton.topAnchor.constraint(equalTo: blockButton.bottomAnchor, constant: CometChatSpacing.Padding.p5),
            deleteChatButton.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: CometChatSpacing.Padding.p5),
            deleteChatButton.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -20)
        ]
        
        NSLayoutConstraint.activate(constantsToActive)
    }
    
    @objc func openPinnedMessages(){
        guard let user = user else { return }

        let pinnedVC = CometChatPinnedMessages(user: user)
        // User Info sits on top of the conversation, so returning to the message needs
        // both this screen and the pinned list off the stack.
        pinnedVC.set(onMessageClicked: { [weak self] message in
            guard let navigationController = self?.navigationController,
                  let messagesVC = navigationController.viewControllers
                      .last(where: { $0 is MessagesVC }) as? MessagesVC else { return }

            navigationController.popToViewController(messagesVC, animated: true)
            messagesVC.messageListView.goToMessage(withId: message.id)
        })

        navigationController?.pushViewController(pinnedVC, animated: true)
    }

    @objc func showBlockAlert(){
        if blockButton.tag == 0 {
            self.showAlert("\("BLOCK".localize()) \(user?.name ?? "")", "\("BLOCKED_USER_ERROR".localize()) \(user?.name ?? "").", "\("CANCEL".localize())", "\("BLOCK".localize())", onActionsTriggered: { [weak self] in
                if let user = self?.user {
                    CometChat.blockUsers([user.uid ?? ""]) { success in
                        DispatchQueue.main.async {
                            user.blockedByMe = true
                            CometChatUserEvents.ccUserBlocked(user: user)
                            self?.blockButton.tag = 1
                            self?.blockButton.setTitle("UNBLOCK".localize(), for: .normal)
                            self?.blockButton.tintColor = CometChatTheme.successColor
                            self?.blockButton.setTitleColor(CometChatTheme.successColor, for: .normal)
                        }
                    } onError: { error in
                        //TODO: ERROR
                    }
                }
            })
        } else {
            self.showAlert("\("UNBLOCK".localize()) \(user?.name ?? "")", "\("BLOCKED_USER_ERROR".localize()) \(user?.name ?? "").", "\("CANCEL".localize())", "UNBLOCK".localize(), onActionsTriggered: { [weak self] in
                if let user = self?.user {
                    CometChat.unblockUsers([user.uid ?? ""]) { success in
                        DispatchQueue.main.async {
                            user.blockedByMe = false
                            CometChatUserEvents.ccUserUnblocked(user: user)
                            self?.blockButton.tag = 0
                            self?.blockButton.setTitle("BLOCK".localize(), for: .normal)
                            self?.blockButton.tintColor = CometChatTheme.errorColor
                            self?.blockButton.setTitleColor(CometChatTheme.errorColor, for: .normal)
                        }
                    } onError: { error in
                        //TODO: ERROR
                    }
                }
            })
        }
    }
    
    @objc func showDeleteAlert(){
        self.showAlert("DELETE_CHAT".localize(), "DELETE_CHAT_CONFIRMATION".localize(), "CANCEL".localize(), "DELETE".localize(), onActionsTriggered: { [weak self] in
            if let user = self?.user {
                self?.getConversation { deletedConversation in
                    CometChat.deleteConversation(conversationWith: user.uid ?? "", conversationType: .user) { [weak self] message in
                        DispatchQueue.main.async {
                            CometChatConversationEvents.ccConversationDeleted(conversation: deletedConversation)
                            self?.navigationController?.popToViewController(ofClass: HomeScreenViewController.self, animated: true)
                        }
                    } onError: { error in
                        //TODO: ERROR
                    }
                }
            }
        })
    }
    
    func getConversation(completion: @escaping((Conversation) -> ())){
        CometChat.getConversation(conversationWith: user?.uid ?? "", conversationType: .user, onSuccess: { conversation in
            if let convo = conversation{
                completion(convo)
            }
        }, onError: { error in
            print("error: \(error?.errorDescription ?? "Unknown error")")
        })
    }
    
    func connect() {
        CometChat.addUserListener("user-info-user-event-listner-\(listenerRandomID)", self)
        CometChatUserEvents.addListener("user-info-user-event-listner-\(listenerRandomID)", self)
        CometChat.addUserListener("group-info-groups-event-listner-\(listenerRandomID)", self)
        CometChatUserEvents.addListener("group-info-groups-event-listner-\(listenerRandomID)", self)
        CometChatConversationEvents.addListener("user-details-conversations-event-listener-\(listenerRandomID)", self)
    }
    
    func disconnect() {
        CometChat.removeUserListener("user-info-user-event-listner-\(listenerRandomID)")
        CometChatUserEvents.removeListener("user-info-user-event-listner-\(listenerRandomID)")
        CometChat.removeUserListener("group-info-groups-event-listner-\(listenerRandomID)")
        CometChatUserEvents.removeListener("group-info-groups-event-listner-\(listenerRandomID)")
        CometChatConversationEvents.removeListener("user-details-conversations-event-listener-\(listenerRandomID)")
    }
}

extension UserDetailsViewController: CometChatUserEventListener, CometChatUserDelegate {
    
    func onUserOnline(user: User) {
        updateUserStatus(user: user)
    }
    
    func onUserOffline(user: User) {
        updateUserStatus(user: user)
    }
    
    func ccUserBlocked(user: User) {
        statusLabel.isHidden = true
    }
    
    func ccUserUnblocked(user: User) {
        statusLabel.isHidden = false
        updateUserStatus(user: user)
    }
    
    func updateUserStatus(user:User){
        if user.status == .online {
            statusLabel.text = "ONLINE".localize()
        }else if user.lastActiveAt == 0 {
            statusLabel.text = "OFFLINE".localize()
        }else{
            let currentTime = Date()
            let dateTimeFormatterUtils = DateTimeFormatterUtils()
            
            // Safely unwrap 'lastActiveAt' to ensure it's not nil
            let lastSeenTime = Date(timeIntervalSince1970: user.lastActiveAt)
            let timeDifference = currentTime.timeIntervalSince(lastSeenTime)

            let timestamp = Int(user.lastActiveAt)
            if let formatter = dateTimeFormatterUtils.getFormattedDateFromClosures(timeStamp: timestamp, dateTimeFormatter: dateTimeFormatter){
                statusLabel.text = "\("LAST_SEEN".localize()) \(formatter)"
            }else{
                if timeDifference < 3600 {
                    let minutesAgo = Int(timeDifference / 60)
                    if minutesAgo <= 1{
                        statusLabel.text = "LAST_SEEN_A_MINUTE_AGO".localize()
                    }else{
                        statusLabel.text = "\("LAST_SEEN".localize()) \(minutesAgo) \("MINUTES_AGO".localize())"
                    }
                }
                else {
                    let dateFormatter = DateFormatter()
                    dateFormatter.locale = Locale(identifier: CometChatLocalize.getLocale())
                    // A template, not a fixed format: the locale picks the order, separators and
                    // digits, so Arabic gets no English "at" and no Western digits.
                    dateFormatter.setLocalizedDateFormatFromTemplate("dMMMjmm")
                    statusLabel.text = "\("LAST_SEEN".localize()) \(dateFormatter.string(from: lastSeenTime))"
                }
            }
        }
    }
    
}

extension UINavigationController {
  func popToViewController(ofClass: AnyClass, animated: Bool = true) {
    if let vc = viewControllers.last(where: { $0.isKind(of: ofClass) }) {
      popToViewController(vc, animated: animated)
    }
  }
}
