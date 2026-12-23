//
//  File.swift
//  
//
//  Created by Pushpsen Airekar on 07/03/23.
//

#if canImport(CometChatCallsSDK)

import Foundation
import CometChatSDK

protocol OngoingCallViewModelProtocol {
    
    var onUserJoined: ((CometChatSDK.User) -> Void)? { get }
    var onUserLeft: ((CometChatSDK.User) -> Void)? { get }
    var onUserListUpdated: (([CometChatSDK.User]) -> Void)? { get }
    var onAudioModesUpdated: (([OngoingCallViewModel.AudioDevice]) -> Void)? { get }
    var onCallSwitchedToVideo: (([String : Any]?) -> Void)? { get }
    var onRecordingStarted: ((CometChatSDK.User?) -> Void)? { get }
    var onRecordingStopped: ((CometChatSDK.User?) -> Void)? { get }
    var onCallEnded: (() -> Void)? { get }
    var onUserMuted: (([String : CometChatSDK.User]?) -> Void)? { get }
    var onError: ((CometChatCallException?) -> Void)? { get }
    
    func startCall()
}

/// The Calls SDK session operations `OngoingCallViewModel` depends on, so tests can
/// drive the session lifecycle without an authenticated account.
protocol OngoingCallSessionService {
    func userAuthToken() -> NSString?
    func generateToken(authToken: NSString?, sessionID: NSString?, onSuccess: @escaping (_ token: String?) -> Void, onError: @escaping (CometChatCallException?) -> Void)
    func startSession(callToken: String, callSetting: CometChatCallsSDK.CallSettings, view: UIView, onError: @escaping (CometChatCallException?) -> Void)
    func endSession()
}

/// The live implementation, backed by `CometChat` and `CometChatCalls`.
struct LiveOngoingCallSessionService: OngoingCallSessionService {
    func userAuthToken() -> NSString? {
        CometChat.getUserAuthToken() as? NSString
    }

    func generateToken(authToken: NSString?, sessionID: NSString?, onSuccess: @escaping (_ token: String?) -> Void, onError: @escaping (CometChatCallException?) -> Void) {
        CometChatCalls.generateToken(authToken: authToken, sessionID: sessionID, onSuccess: onSuccess, onError: onError)
    }

    func startSession(callToken: String, callSetting: CometChatCallsSDK.CallSettings, view: UIView, onError: @escaping (CometChatCallException?) -> Void) {
        CometChatCalls.startSession(callToken: callToken, callSetting: callSetting, view: view, onSuccess: { _ in }, onError: onError)
    }

    func endSession() {
        CometChatCalls.endSession()
    }
}

class OngoingCallViewModel:  OngoingCallViewModelProtocol {
    
    var onUserJoined: ((CometChatSDK.User) -> Void)?
    var onUserLeft: ((CometChatSDK.User) -> Void)?
    var onUserMuted: (([String : CometChatSDK.User]?) -> Void)?
    var onUserListUpdated: (([CometChatSDK.User]) -> Void)?
    var onAudioModesUpdated: (([AudioDevice]) -> Void)?
    var onRecordingStarted: ((CometChatSDK.User?) -> Void)?
    var onRecordingStopped: ((CometChatSDK.User?) -> Void)?
    var onCallEnded: (() -> Void)?
    var onCallSwitchedToVideo: (([String : Any]?) -> Void)?
    var onError: ((CometChatCallException?) -> Void)?
    
    var callEvents = CallingEvents()
    var isMe: Bool?
    private var callView: UIView?
    private var sessionId: NSString?
    private var callSettings: CometChatCallsSDK.CallSettings?
    private var callWorkFlow: CallWorkFlow?
    private var user: User?
    var arrUser = [User]()
    let sessionService: OngoingCallSessionService
    
    init(callView: UIView, sessionId: String, sessionService: OngoingCallSessionService = LiveOngoingCallSessionService()) {
        self.sessionService = sessionService
        self.callView = callView
        self.sessionId = sessionId as NSString
        callEvents.parent = self
    }
    
    func startCall() {
        if let authToken = sessionService.userAuthToken(), let sessionId = sessionId {
            sessionService.generateToken(authToken: authToken, sessionID: sessionId, onSuccess: {
                token in
                if let callView = self.callView, let callSettings = self.callSettings {
                    self.sessionService.startSession(callToken: token ?? "", callSetting: callSettings, view: callView, onError: {error in
                        self.onError?(error)
                    })
                }
            }) {error in
                self.onError?(error)
            }
        }
    }
    
    func set(callSettingsBuilder: CometChatCallsSDK.CallSettingsBuilder) {
        self.callSettings = callSettingsBuilder.setDelegate(self.callEvents).build()
    }
    
    func set(callWorkFlow: CallWorkFlow) {
        self.callWorkFlow = callWorkFlow
    }
}

extension OngoingCallViewModel {
    class CallingEvents : CallsEventsDelegate {
        /// Weak, and every handler below returns when it is nil: the Calls SDK keeps each delegate in a static
        /// map and never removes it, so the delegate of a finished call must do nothing on later calls' events.
        weak var parent: OngoingCallViewModel? = nil
        
        func onCallEnded() {
            guard let parent = parent else { return }
            if parent.callWorkFlow != .directCalling {
                parent.sessionService.endSession()
                CometChat.clearActiveCall()
                parent.onCallEnded?()
            }
        }
        
        func onCallEndButtonPressed() {
            guard let parent = parent else { return }
            if parent.callWorkFlow != .directCalling {
                endCall()
            } else {
                parent.sessionService.endSession()
                parent.onCallEnded?()
            }
        }
        
        func onUserJoined(user: NSDictionary) {
            guard let parent = parent else { return }
            if let user_ = OngoingCallViewModel.userFromDictionary(userData: user) {
                parent.onUserJoined?(user_)
            }
        }
        
        func onUserLeft(user: NSDictionary) {
            guard let parent = parent else { return }
            if let user_ = OngoingCallViewModel.userFromDictionary(userData: user) {
                parent.onUserLeft?(user_)
            }
        }
        
        func onUserListChanged(userList: NSArray) {
            guard let parent = parent else { return }
            parent.arrUser.removeAll()
            for userDict in userList {
                if let userDict_ = userDict as? [String:Any], let user = OngoingCallViewModel.userFromDictionary(userData: userDict_ as NSDictionary) {
                    parent.arrUser.append(user)
                }
            }
            parent.onUserListUpdated?(parent.arrUser)
        }
        
        func onAudioModeChanged(audioModeList: NSArray) {
            guard let parent = parent else { return }
            var arrAudio = [AudioDevice]()
            for audioDict in audioModeList {
                if let audioDict_ = audioDict as? [String:Any], let audio = OngoingCallViewModel.audioFromDictionary(audioData: audioDict_ as NSDictionary) {
                    arrAudio.append(audio)
                }
            }
                parent.onAudioModesUpdated?(arrAudio)
        }
        
        func onCallSwitchedToVideo(info: NSDictionary) {
            guard let parent = parent else { return }
            if let intiator = info["intiator"] as? [String:Any], let responder = info["responder"] as? [String:Any], let sessionId = info["sessionId"] {
                let data = ["intiator":intiator,"responder":responder,"sessionId":sessionId]
                parent.onCallSwitchedToVideo?(data)
            }
        }
        
        func onUserMuted(info: NSDictionary) {
            guard let parent = parent else { return }
            if let mutedByUserDict = info["mutedBy"], let mutedUserDict = info["muted"] {
                if let mutedByUserDict_ = mutedUserDict as? NSDictionary, let mutedByUser = OngoingCallViewModel.userFromDictionary(userData: mutedByUserDict_), let mutedUserDict_ = mutedUserDict as? NSDictionary,
                   let mutedUser = OngoingCallViewModel.userFromDictionary(userData: mutedUserDict_) {
                    let mutedDict = ["muted":mutedUser,"mutedBy":mutedByUser]
                    parent.onUserMuted?(mutedDict)
                }
            }
        }
        
        func onRecordingToggled(info: NSDictionary) {
            guard let parent = parent else { return }
            if let userDict = info["user"] as? NSDictionary, let recordStarted = info["recordingStarted"], let user = OngoingCallViewModel.userFromDictionary(userData: userDict) {
                    if let recordingStarted = recordStarted as? Bool, recordingStarted == true {
                        parent.onRecordingStarted?(user)
                    } else {
                        parent.onRecordingStopped?(user)
                    }
            }
        }
        
        private func endCall() {
            guard let parent = parent else { return }
            if let sessionId = parent.sessionId {
                CometChat.endCall(sessionID: sessionId as String, onSuccess: { [weak parent] call in
                    CometChatLogger.debug("End Call Success")
                    if let call = call {
                        parent?.onCallEnded?()
                        CometChatCallEvents.ccCallEnded(call: call)
                    }
                }, onError: { error in
                    CometChatLogger.error("End Call failed with error \(error?.errorDescription ?? "") ")
                })
            }
        }
    }
    
    static func userFromDictionary(userData: NSDictionary) -> User? {
        
        let user:User?
        let decoder = JSONDecoder()
            
            do {
                let user_  = try decoder.decode(UserCodable.self, from: JSONSerialization.data(withJSONObject: userData, options: []))
                
                user = User(uid: user_.uid, name: user_.name)
                user?.avatar = user_.avatar
                user?.link = user_.link
                user?.role = user_.role
                if let status = userData["status"] as? String {
                    if status == "offline" {
                        user?.status = .offline
                    } else {
                        user?.status = .online
                    }
                }
                user?.statusMessage = user_.statusMessage
                user?.lastActiveAt = user_.lastActiveAt ?? 0.0
                user?.hasBlockedMe = user_.hasBlockedMe ?? false
                user?.blockedByMe = user_.blockedByMe ?? false
                user?.tags = user_.tags ?? []
                user?.deactivatedAt = user_.deactivatedAt ?? 0.0
                
                if let metadata = userData["metadata"] as? [String:Any]{
                    user?.metadata = metadata
                }
                
            }catch{
                return (nil)
            }
        return (user)
    }
    
    static func audioFromDictionary(audioData: NSDictionary) -> AudioDevice? {
        
        let audio:AudioDevice?
        let decoder = JSONDecoder()
            
            do {
                let _audio  = try decoder.decode(AudioModeCodable.self, from: JSONSerialization.data(withJSONObject: audioData, options: []));
                audio = AudioDevice()
                audio?.mode = _audio.type;
                audio?.isSelected = _audio.selected;
                
            }catch{
                return nil
            }
        return audio
        
        
    }
    
    class AudioDevice: NSObject {
        internal var mode :String?
        internal var isSelected:Bool?
    }
    
    internal struct UserCodable:Codable{
        
        let  uid :String
        let  name :String
        let  avatar :String?
        let  link :String?
        let  role :String?
        let  status :String?
        let  lastActiveAt :Double?
        let  statusMessage: String?
        let  blockedByMe : Bool?
        let  hasBlockedMe : Bool?
        let  tags : [String]?
        let  deactivatedAt : Double?
        
        private enum CodingKeys:String,CodingKey{
            
            case uid = "uid"
            case name = "name"
            case avatar = "avatar"
            case link = "link"
            case role = "role"
            case status = "status"
            case lastActiveAt = "lastActiveAt"
            case statusMessage = "statusMessage"
            case blockedByMe = "blockedByMe"
            case hasBlockedMe = "hasBlockedMe"
            case tags = "tags"
            case deactivatedAt = "deactivatedAt"
        }
    }
    
    internal struct AudioModeCodable:Codable{
        
        let type :String
        let selected :Bool
        
        private enum CodingKeys:String,CodingKey{
            case type = "type"
            case selected = "selected"
        }
    }
}
#endif
