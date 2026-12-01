//
//  Created by Pushpsen Airekar on 01/02/22.
//

import Foundation
import CometChatSDK
import CoreMedia



final public class CometChatUIKit {
    
    public enum ApiStatus {
        case success(User)
        case onError(CometChatException)
    }
    
    public static var dateTimeFormatter: CometChatDateTimeFormatter = CometChatDateTimeFormatter()
    
    public static var bundle =  Bundle(for: CometChatUIKit.self)
    static var uiKitSettings: UIKitSettings?
    static let authKeyMissingError = CometChatException(errorCode: "Err_101", errorDescription: "No Auth Key found. Set it with UIKitSettings.set(authKey:), or under credentials.authKey in cometchat-settings.json. In production, log in with login(authToken:) instead.")
    static let userManagementAuthKeyError = CometChatException(errorCode: "Err_102", errorDescription: "Creating or updating a user requires an Auth Key, which is for development only. In production, create and update users from your server with the CometChat REST API.")
    static var sdkEventInitializer: SDKEventInitializer?
    static public let soundManager = CometChatSoundManager()

    /// `true` when the UIKit was initialised via `initFromSettings` (AI agent skills path).
    /// Used to route internal Calls SDK initialisation through `CometChatCalls.initFromSettings`
    /// so `integrationSource = "ai-agent"` propagates to Calls telemetry as well.
    static var isInitializedFromSettings: Bool = false
    
    #if canImport(CometChatCallsSDK)
    static var callingExtension: CallingExtension?

    // Calls SDK init state. As in the Android UI Kit, the Calls SDK is only logged in and out
    // when its init succeeded, and `init` reports its result only once that init has finished,
    // so a login made from the init callback sees the settled state.
    private static let callsSDKInitLock = NSLock()
    private static var _isCallsSDKInitialized = false
    private static var isCallsSDKInitPending = false
    private static var afterCallsSDKInitBlocks: [() -> Void] = []

    static var isCallsSDKInitialized: Bool {
        callsSDKInitLock.lock()
        defer { callsSDKInitLock.unlock() }
        return _isCallsSDKInitialized
    }

    /// Called by the calling decorator as it starts the Calls SDK init.
    static func callsSDKInitStarted() {
        callsSDKInitLock.lock()
        _isCallsSDKInitialized = false
        isCallsSDKInitPending = true
        callsSDKInitLock.unlock()
    }

    /// Called from the Calls SDK init callbacks; runs whatever was waiting on the init.
    static func callsSDKInitFinished(success: Bool) {
        callsSDKInitLock.lock()
        _isCallsSDKInitialized = success
        isCallsSDKInitPending = false
        let blocks = afterCallsSDKInitBlocks
        afterCallsSDKInitBlocks = []
        callsSDKInitLock.unlock()
        blocks.forEach { $0() }
    }
    #endif

    /// Runs `block` once a Calls SDK init in flight has finished, or at once if none is.
    /// A deferred block runs on the main thread: the chat SDK delivers its init callback there,
    /// and integrators build UI from it, whichever thread the Calls SDK finishes on.
    private static func afterCallsSDKInit(_ block: @escaping () -> Void) {
        #if canImport(CometChatCallsSDK)
        callsSDKInitLock.lock()
        if isCallsSDKInitPending {
            afterCallsSDKInitBlocks.append {
                if Thread.isMainThread { block() } else { DispatchQueue.main.async(execute: block) }
            }
            callsSDKInitLock.unlock()
            return
        }
        callsSDKInitLock.unlock()
        #endif
        block()
    }

    @discardableResult
    public init(uiKitSettings: UIKitSettings, result: @escaping (Result<Bool, Error>) -> Void) {
        CometChatUIKit.isInitializedFromSettings = false
        // Read now: a set(layoutDirection:) made after this call must win over the settings below.
        let runtimeSetCount = CometChatLayoutDirectionStore.runtimeSetCount
        CometChat.init(appId: uiKitSettings.appID, appSettings: AppSettings(builder: uiKitSettings.appSettingsBuilder)) { isSuccess  in
            CometChatUIKit.uiKitSettings = uiKitSettings
            if isSuccess {
                CometChatUIKit.applyLayoutDirection(from: uiKitSettings, unlessRuntimeSetSince: runtimeSetCount)
                CometChat.setSource(resource: "uikit-v5", platform: "ios", language: "swift", version: UIKitConstants.version)
                // Registered at init, never gated on the offline switch and never removed on logout.
                OfflineHub.shared.start()
                #if canImport(CometChatCallsSDK)
                if !uiKitSettings.isCallingDisabled {
                    if let customCallingExtension = uiKitSettings.callingExtensions {
                        CometChatUIKit.callingExtension = customCallingExtension
                    } else {
                        CometChatUIKit.callingExtension = CallingExtension()
                    }
                    CometChatUIKit.callingExtension?.enable()
                }
                #endif
                CometChatUIKit.sdkEventInitializer = SDKEventInitializer()
                CometChatUIKit.configureAI(extensions: uiKitSettings.aiExtensions)
                CometChatUIKit.configureExtensions(extensions: uiKitSettings.extensions)
                CometChatUIKit.registerForVOIP(with: uiKitSettings.voipToken)
                CometChatUIKit.registerForPushNotification(with: uiKitSettings.deviceToken)
                CometChatUIKit.registerForFCM(with: uiKitSettings.fcmKey)
            }
            FlagReasonsManager.shared.getFlagReasons()
            CometChatUIKit.afterCallsSDKInit { result(.success(isSuccess)) }
        } onError: { error in
            result(.failure(NSError(domain: error.errorCode, code: 0)))
        }
    }
    
    /// Backing store for the thread-subscription gate. Held here rather than on
    /// `UIKitSettings` so it reads true from process start: a surface built before
    /// `CometChatUIKit.init` has run still sees the feature as on.
    ///
    /// Locked so an integrator may set it from any thread while the surfaces read it
    /// on the main thread.
    private static let threadSubscriptionLock = NSLock()
    private static var _isThreadSubscriptionEnabled = true

    // :nodoc:
    /// Whether the thread-subscription surfaces should be offered at all.
    ///
    /// **On by default**, matching the React, React Native and Android UI Kits — an
    /// integrator opts OUT via `UIKitSettings.enable(threadSubscription:)`. The
    /// per-surface controls (`hideThreadSubscriptionOption`,
    /// `hideThreadSubscriptionButton`) are ANDed with this one.
    ///
    /// - Important: Deliberately undocumented. Kept with its 5.1.22 signature so
    ///   existing integrator code keeps compiling.
    public static func isThreadSubscriptionEnabled() -> Bool {
        threadSubscriptionLock.lock()
        defer { threadSubscriptionLock.unlock() }
        return _isThreadSubscriptionEnabled
    }

    /// Sets the gate. Internal: `UIKitSettings.enable(threadSubscription:)` is the
    /// integrator-facing way in, so there is a single control surface.
    static func setThreadSubscriptionEnabled(_ enabled: Bool) {
        threadSubscriptionLock.lock()
        defer { threadSubscriptionLock.unlock() }
        _isThreadSubscriptionEnabled = enabled
    }

    // :nodoc:
    /// Initializes CometChatUIKit by reading configuration from `cometchat-settings.json`
    /// bundled in the app's main bundle. Delegates to the Chat SDK's `initFromSettings`
    /// which sets `integrationSource = "ai-agent"` for telemetry attribution.
    ///
    /// - Important: This method is NOT intended for developer use. It exists exclusively
    ///   for AI agent skills integration. It will NOT appear in public documentation.
    ///
    /// - Parameter completion: Called with `(true, nil)` on success, or `(false, error)` on failure.
    public static func initFromSettings(completion: @escaping (Bool, CometChatException?) -> Void) {
        // Kept as its own entry point: this signature ships in the published binary, and a default
        // argument on the overload below would remove it (an ABI break, caught by the API baseline).
        initFromSettings(offlineConfig: nil, from: initFromSettingsBundle, completion: completion)
    }

    // :nodoc:
    /// As `initFromSettings(completion:)`, with an offline config passed in code.
    ///
    /// - Important: Same status as the call above: for AI agent skills, not documented for developers.
    ///
    /// - Parameters:
    ///   - offlineConfig: Offline messaging settings, the same config `UIKitSettings.setOfflineConfig(_:)`
    ///     takes on `init`. A non-nil config is handed to the Chat SDK's `initFromSettings` and replaces
    ///     the settings file's `chatSDK.offline` block; `nil` keeps the file's block, exactly as
    ///     `initFromSettings(completion:)`. Needs a Chat SDK that has
    ///     `initFromSettings(offlineConfig:onSuccess:onError:)`.
    ///   - completion: Called with `(true, nil)` on success, or `(false, error)` on failure.
    public static func initFromSettings(offlineConfig: OfflineConfig?, completion: @escaping (Bool, CometChatException?) -> Void) {
        initFromSettings(offlineConfig: offlineConfig, from: initFromSettingsBundle, completion: completion)
    }

    /// Where `cometchat-settings.json` is read from. A seam: tests point it at a temporary bundle.
    static var initFromSettingsBundle: Bundle = .main

    /// The Chat SDK's `initFromSettings(offlineConfig:onSuccess:onError:)`. A seam: a unit test cannot
    /// start a real SDK, so it replaces this to see what the kit hands over.
    static var chatSDKInitFromSettings: (OfflineConfig?, @escaping (Bool) -> Void, @escaping (CometChatException) -> Void) -> Void = { config, onSuccess, onError in
        CometChat.initFromSettings(offlineConfig: config, onSuccess: onSuccess, onError: onError)
    }

    static func initFromSettings(offlineConfig: OfflineConfig?, from bundle: Bundle, completion: @escaping (Bool, CometChatException?) -> Void) {
        
        // 1. Read and parse cometchat-settings.json from the app bundle
        guard let fileURL = bundle.url(forResource: "cometchat-settings", withExtension: "json") else {
            let error = CometChatException(errorCode: "SETTINGS_FILE_NOT_FOUND", errorDescription: "cometchat-settings.json not found. Ensure the file exists in the app bundle.")
            completion(false, error)
            return
        }
        
        let data: Data
        do {
            data = try Data(contentsOf: fileURL)
        } catch {
            let exception = CometChatException(errorCode: "SETTINGS_FILE_READ_ERROR", errorDescription: "Failed to read cometchat-settings.json: \(error.localizedDescription)")
            completion(false, exception)
            return
        }
        
        let json: [String: Any]
        do {
            guard let parsed = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                let exception = CometChatException(errorCode: "SETTINGS_INVALID_JSON", errorDescription: "cometchat-settings.json is not valid JSON.")
                completion(false, exception)
                return
            }
            json = parsed
        } catch {
            let exception = CometChatException(errorCode: "SETTINGS_INVALID_JSON", errorDescription: "cometchat-settings.json is not valid JSON.")
            completion(false, exception)
            return
        }
        
        // 2. Validate required fields
        guard let appId = json["appId"] as? String, !appId.isEmpty else {
            let error = CometChatException(errorCode: "SETTINGS_MISSING_APP_ID", errorDescription: "appId is required in cometchat-settings.json.")
            completion(false, error)
            return
        }
        
        guard let region = json["region"] as? String, !region.isEmpty else {
            let error = CometChatException(errorCode: "SETTINGS_MISSING_REGION", errorDescription: "region is required in cometchat-settings.json.")
            completion(false, error)
            return
        }
        
        // 3. Parse optional sections
        let credentials = json["credentials"] as? [String: Any]
        let authKey = credentials?["authKey"] as? String ?? ""
        
        let uiKitSection = json["uiKit"] as? [String: Any]
        let subscribePresenceForAllUsers = uiKitSection?["subscribePresenceForAllUsers"] as? Bool ?? true
        
        // 4. Build UIKitSettings from parsed values
        let uiKitSettings = UIKitSettings()
            .set(appID: appId)
            .set(region: region)
            .set(authKey: authKey)
        
        if subscribePresenceForAllUsers {
            uiKitSettings.subscribePresenceForAllUsers()
        }

        // Same as init: the kit's settings carry the offline config.
        if let offlineConfig = offlineConfig {
            uiKitSettings.setOfflineConfig(offlineConfig)
        }
        
        uiKitSettings.build()
        
        // 5. Delegate to Chat SDK's initFromSettings (sets integrationSource = "ai-agent")
        CometChatUIKit.isInitializedFromSettings = true
        CometChatLogger.debug("[CometChatUIKit] initFromSettings: Delegating to Chat SDK's initFromSettings (integrationSource will be set to 'ai-agent')")
        // Offline: a config passed in code replaces the file's `chatSDK.offline`; nil keeps the file's.
        chatSDKInitFromSettings(offlineConfig, { isSuccess in
            CometChatLogger.debug("[CometChatUIKit] initFromSettings: Chat SDK init succeeded = \(isSuccess), integrationSource = 'ai-agent' persisted to UserDefaults")
            CometChatUIKit.uiKitSettings = uiKitSettings
            if isSuccess {
                CometChat.setSource(resource: "uikit-v5", platform: "ios", language: "swift", version: UIKitConstants.version)
                // Registered at init, never gated on the offline switch and never removed on logout.
                OfflineHub.shared.start()
                #if canImport(CometChatCallsSDK)
                if !uiKitSettings.isCallingDisabled {
                    if let customCallingExtension = uiKitSettings.callingExtensions {
                        CometChatUIKit.callingExtension = customCallingExtension
                    } else {
                        CometChatUIKit.callingExtension = CallingExtension()
                    }
                    CometChatUIKit.callingExtension?.enable()
                }
                #endif
                CometChatUIKit.sdkEventInitializer = SDKEventInitializer()
                CometChatUIKit.configureAI(extensions: uiKitSettings.aiExtensions)
                CometChatUIKit.configureExtensions(extensions: uiKitSettings.extensions)
            }
            FlagReasonsManager.shared.getFlagReasons()
            afterCallsSDKInit { completion(isSuccess, nil) }
        }, { error in
            completion(false, error)
        })
    }
    
    // Registered Push Notification.
    private static func registerForPushNotification(with token: String?) {
        guard let token = token, token != "" else { return }
        register(with: token, VOIP: false)
    }
    
    private static func register(with token: String, VOIP: Bool? = true) {
        CometChat.registerTokenForPushNotification(token: token, settings: ["voip": VOIP]) { (success) in
            CometChatLogger.debug("onSuccess to registerTokenForPushNotification: \(success)")
        }
            onError: { (error) in
            CometChatLogger.error("error to registerTokenForPushNotification")
        }
    }
    
    private static func registerForFCM(with FCMToken: String?) {
        guard let token = FCMToken, token != "" else { return }
        CometChat.registerTokenForPushNotification(token: token, onSuccess: { (sucess) in
            CometChatLogger.debug("token registered \(sucess)")
        }) { (error) in
            CometChatLogger.error("token registered error \(String(describing: error?.errorDescription))")
        }
    }
    
    private static func registerForVOIP(with token: String?) {
        guard let token = token, !token.isEmpty else { return }
        register(with: token)
    }
    
    private static func registerNotificationAndVOIP() {
        registerForVOIP(with: uiKitSettings?.voipToken)
        registerForPushNotification(with: uiKitSettings?.deviceToken)
        registerForFCM(with: uiKitSettings?.fcmKey)
    }
    
    #if canImport(CometChatCallsSDK)
    /// Calling is on and the Calls SDK initialised; the Android UI Kit's
    /// `enableCalling && isCallsSDKInitialized`.
    private static var shouldManageCallsSession: Bool {
        CometChatUIKit.callingExtension != nil && CometChatUIKit.isCallsSDKInitialized
    }
    #endif

    /// Calls SDK 5 keeps its own session: its requests (call logs, call tokens) send
    /// `CometChatCalls.getUserAuthToken()`, which is empty until `CometChatCalls.login` runs.
    /// Log it in with the chat session's token after every UI Kit login, as the Android UI Kit
    /// (v6, also on Calls SDK 5) does — including reporting a Calls failure as a login failure.
    private static func loginCallsSDK(then completion: @escaping (CometChatException?) -> Void) {
        #if canImport(CometChatCallsSDK)
        guard shouldManageCallsSession else { return completion(nil) }
        CometChatCalls.login(authToken: CometChat.getUserAuthToken() ?? "", onSuccess: { _ in
            completion(nil)
        }, onError: { error in
            CometChatLogger.error("CometChatCalls login failed: \(error.errorDescription)")
            completion(CometChatException(errorCode: error.errorCode, errorDescription: error.errorDescription))
        })
        #else
        completion(nil)
        #endif
    }

    /// Ends the Calls SDK session alongside the chat one, so the next user does not inherit it.
    /// Reports a Calls failure as a logout failure, as the Android UI Kit does. Skipped when the
    /// Calls SDK holds no session — a user logged in by a kit version that never logged it in.
    private static func logoutCallsSDK(then completion: @escaping (CometChatException?) -> Void) {
        #if canImport(CometChatCallsSDK)
        guard shouldManageCallsSession, CometChatCalls.getLoggedInUser() != nil else { return completion(nil) }
        CometChatCalls.logout(onSuccess: { _ in
            completion(nil)
        }, onError: { error in
            CometChatLogger.error("CometChatCalls logout failed: \(error.errorDescription)")
            completion(CometChatException(errorCode: error.errorCode, errorDescription: error.errorDescription))
        })
        #else
        completion(nil)
        #endif
    }

    static public func login(authToken: String, result: @escaping (ApiStatus) -> Void) {
        CometChat.login(authToken: authToken) {  user in
            if let uiKitSettings = uiKitSettings {
                CometChatUIKit.configureAI(extensions: uiKitSettings.aiExtensions)
                CometChatUIKit.configureExtensions(extensions: uiKitSettings.extensions)
            }
            clearSessionScopedState(sessionEnded: false)
            FlagReasonsManager.shared.getFlagReasons()
            registerNotificationAndVOIP()
            loginCallsSDK { error in result(error.map { .onError($0) } ?? .success(user)) }
        } onError: { error in
            result(.onError(error))
            CometChatLogger.error("\(error.description)")
        }
    }
    
    static private func configureAI(extensions: [ExtensionDataSource]?) {
        let extensions = extensions ?? DefaultExtensions.listOfAIExtensions()
        if  !extensions.isEmpty {
            if let extensions = extensions as? [ExtensionDataSource]  {
                for i in extensions {
                    i.enable()
                }
            }
        }
    }
    
    static private func configureExtensions(extensions: [ExtensionDataSource]?) {
        let extensions = extensions ?? DefaultExtensions.listOfExtensions()
        if  !extensions.isEmpty {
            if let extensions = extensions as? [ExtensionDataSource]  {
                for i in extensions {
                    i.enable()
                }
            }
        }
    }
    
    static public func login(uid: String, result: @escaping (ApiStatus) -> Void) {
        // Try UIKitSettings authKey first, then fall back to Chat SDK's getAuthKeyFromSettings()
        let authKey: String? = {
            if let key = CometChatUIKit.uiKitSettings?.authKey, !key.isEmpty {
                return key
            }
            return CometChat.getAuthKeyFromSettings()
        }()
        guard let authKey = authKey, !authKey.isEmpty else { return result(.onError(authKeyMissingError)) }
        CometChat.login(UID: uid, authKey: authKey) { user in
            clearSessionScopedState(sessionEnded: false)
            registerNotificationAndVOIP()
            loginCallsSDK { error in result(error.map { .onError($0) } ?? .success(user)) }
            CometChatUIKit.configureExtensions(extensions: CometChatUIKit.uiKitSettings?.extensions)
            CometChatUIKit.configureAI(extensions: CometChatUIKit.uiKitSettings?.aiExtensions)
            FlagReasonsManager.shared.getFlagReasons()
        } onError: { error in
            result(.onError(error))
            CometChatLogger.error("\(error.description)")
        }
    }
    
   static public func create(user: User, result: @escaping (ApiStatus) -> Void) {
        guard let authKey = CometChatUIKit.uiKitSettings?.authKey, !authKey.isEmpty else { return result(.onError(userManagementAuthKeyError)) }
        CometChat.createUser(user: user, authKey: authKey) { user in
            result(.success(user))
        } onError: { error in
            if let error = error {
                result(.onError(error))
                CometChatLogger.error("\(error.description)")
            }
        }
    }
    
    static public func update(user: User, result: @escaping (ApiStatus) -> Void) {
        guard let authKey = CometChatUIKit.uiKitSettings?.authKey, !authKey.isEmpty else { return result(.onError(userManagementAuthKeyError)) }
        CometChat.updateUser(user: user, authKey: authKey) { user in
            result(.success(user))
        } onError: { error in
            if let error = error {
                result(.onError(error))
                CometChatLogger.error("\(error.description)")
            }
        }
    }
    
    /// Unsent composer text is per process, not per user: drop it whenever a session ends or
    /// a new one starts, so one user's draft never appears in the next user's composer.
    /// `sessionEnded`: false on a login, which clears the same state but ends nothing still waiting
    /// for an answer (a user switch ends it through the hub's login listener).
    static func clearSessionScopedState(sessionEnded: Bool = true) {
        ComposerDraftStore.removeAll()
        // Also the offline hub's per-session bookkeeping; its SDK registrations stay. A logout answers
        // every send still waiting, once, quietly.
        OfflineHub.shared.endSession(rejectingOpenSends: sessionEnded)
        // And the saved avatars, so the next user's offline screens never show this user's contacts.
        AvatarDiskCache.shared.removeAll()
    }

    static public func logout(user: User, result: @escaping (ApiStatus) -> Void) {
        CometChat.logout { isSuccess in
            clearSessionScopedState()
            logoutCallsSDK { error in result(error.map { .onError($0) } ?? .success(user)) }
        } onError: { error in
            // The SDK already cleared a revoked session; still end the Calls one.
            if error.errorCode == "ERROR_USER_NOT_LOGGED_IN" {
                clearSessionScopedState()
                return logoutCallsSDK { error in result(error.map { .onError($0) } ?? .success(user)) }
            }
            result(.onError(error))
            CometChatLogger.error("\(error.description)")
        }
    }
    
    static public func getLoggedInUser() -> User? {
        guard let user = CometChat.getLoggedInUser() else { return nil }
        return user
    }
}

//Methods related to Sending of messages
//=============================================
extension CometChatUIKit {
    
    public static func sendTextMessage(message: TextMessage) {
        
        if message.sender == nil { message.sender = CometChat.getLoggedInUser() }
        if message.muid == "" { message.muid = "\(Date().timeIntervalSince1970)" }
        if message.senderUid == "" { message.senderUid = CometChat.getLoggedInUser()?.uid ?? "" }
        
        CometChatMessageEvents.ccMessageSent(message: message, status: MessageStatus.inProgress)
        // Offline ON (read once for this send): the offline send helper emits the public transitions.
        if OfflineGate.isOn() {
            OfflineSend.send(message, onSent: nil, onFailed: nil)
            return
        }
        CometChat.sendTextMessage(message: message) { textMessage in
            // iOS 26 fix: Ensure callback is on main thread
            if Thread.isMainThread {
                CometChatMessageEvents.ccMessageSent(message: textMessage, status: MessageStatus.success)
            } else {
                DispatchQueue.main.async {
                    CometChatMessageEvents.ccMessageSent(message: textMessage, status: MessageStatus.success)
                }
            }
        } onError: { (error) in
            if let error = error {
                // iOS 26 fix: Ensure callback is on main thread
                if Thread.isMainThread {
                    CometChatMessageEvents.ccMessageSent(message: message, status: MessageStatus.error)
                } else {
                    DispatchQueue.main.async {
                        CometChatMessageEvents.ccMessageSent(message: message, status: MessageStatus.error)
                    }
                }
            }
        }
    }

    public static func sendCustomMessage(message: CustomMessage) {
        
        if message.sender == nil { message.sender = CometChat.getLoggedInUser() }
        if message.muid == "" { message.muid = "\(Date().timeIntervalSince1970)" }
        if message.senderUid == "" { message.senderUid = CometChat.getLoggedInUser()?.uid ?? "" }
        
        CometChatMessageEvents.ccMessageSent(message: message, status: MessageStatus.inProgress)
        // Offline ON (read once for this send): the offline send helper emits the public transitions.
        if OfflineGate.isOn() {
            OfflineSend.send(message, onSent: { sent in
                if sent.quotedMessage != nil { CometChatMessageEvents.ccReplyToMessage(message: sent, status: .success) }
            }, onFailed: nil)
            return
        }
        CometChat.sendCustomMessage(message: message) { customMessage in
            // iOS 26 fix: Ensure callback is on main thread
            let successBlock = {
                if let _ = customMessage.quotedMessage {
                    CometChatMessageEvents.ccReplyToMessage(message: customMessage, status: .success)
                }
                CometChatMessageEvents.ccMessageSent(message: customMessage, status: MessageStatus.success)
            }
            
            if Thread.isMainThread {
                successBlock()
            } else {
                DispatchQueue.main.async { successBlock() }
            }
        } onError: { error in
            if let error = error {
                // iOS 26 fix: Ensure callback is on main thread
                if Thread.isMainThread {
                    CometChatMessageEvents.ccMessageSent(message: message, status: MessageStatus.error)
                } else {
                    DispatchQueue.main.async {
                        CometChatMessageEvents.ccMessageSent(message: message, status: MessageStatus.error)
                    }
                }
            }
        }
    }

    public static func sendMediaMessage(message: MediaMessage) {
        
        if message.sender == nil { message.sender = CometChat.getLoggedInUser() }
        if message.muid == "" { message.muid = "\(Date().timeIntervalSince1970)" }
        if message.senderUid == "" { message.senderUid = CometChat.getLoggedInUser()?.uid ?? "" }
        
        CometChatMessageEvents.ccMessageSent(message: message, status: MessageStatus.inProgress)
        // Offline ON (read once for this send): the offline send helper emits the public transitions.
        if OfflineGate.isOn() {
            OfflineSend.send(message, onSent: nil, onFailed: nil)
            return
        }
        CometChat.sendMediaMessage(message: message) { mediaMessage in
            // iOS 26 fix: Ensure callback is on main thread
            if Thread.isMainThread {
                CometChatMessageEvents.ccMessageSent(message: mediaMessage, status: MessageStatus.success)
            } else {
                DispatchQueue.main.async {
                    CometChatMessageEvents.ccMessageSent(message: mediaMessage, status: MessageStatus.success)
                }
            }
        } onError: { error in
            if let error = error {
                // iOS 26 fix: Ensure callback is on main thread
                if Thread.isMainThread {
                    CometChatMessageEvents.ccMessageSent(message: message, status: MessageStatus.error)
                } else {
                    DispatchQueue.main.async {
                        CometChatMessageEvents.ccMessageSent(message: message, status: MessageStatus.error)
                    }
                }
            }
        }
    }
}


extension CometChatUIKit {
    static public func getDataSource() -> DataSource {
        return ChatConfigurator.getDataSource()
    }
}

extension CometChatUIKit {
    /// `sendFormMessage` method is used to send formMessage
    /// - Parameters:
    ///     - `formMessage`: Specifies the `FormMessage` to be sent.
    ///     - `onSuccess`:  A callback that contains `FormMessage` object that is sent.
    ///     - `onError`:  A callback that contains `Error` object which contains errorCode and errorDescription. The callback is received only if there is an error  while sending `FormMessage`.
    /// - Returns: This method does not return anything.
    public static func sendFormMessage(_ formMessage: FormMessage, onSuccess: @escaping (FormMessage) -> (), onError:  @escaping (CometChatException?) -> ()) {
        
        let interactiveMessage = formMessage.interactiveMessage()
        interactiveMessage.sender = CometChat.getLoggedInUser()
        interactiveMessage.senderUid = CometChat.getLoggedInUser()?.uid ?? ""
        interactiveMessage.muid = "\(NSDate().timeIntervalSince1970)"
        
        CometChatMessageEvents.ccMessageSent(message: formMessage, status: MessageStatus.inProgress)
        // Offline ON (read once for this send): the offline send helper emits the public transitions.
        if OfflineGate.isOn() {
            OfflineSend.send(interactiveMessage, onSent: { sent in
                if let sent = sent as? InteractiveMessage { onSuccess(FormMessage.toFormMessage(sent)) }
            }, onFailed: { onError($0) })
            return
        }
        CometChat.sendInteractiveMessage(message: interactiveMessage, onSuccess: { interactiveMessage in
            // iOS 26 fix: Ensure callback is on main thread
            let successBlock = {
                let formMessage = FormMessage.toFormMessage(interactiveMessage)
                onSuccess(formMessage)
                CometChatMessageEvents.ccMessageSent(message: formMessage, status: MessageStatus.success)
            }
            if Thread.isMainThread {
                successBlock()
            } else {
                DispatchQueue.main.async { successBlock() }
            }
        }) { error in
            // iOS 26 fix: Ensure callback is on main thread
            let errorBlock = {
                if let error = error {
                    CometChatMessageEvents.ccMessageSent(message: formMessage, status: MessageStatus.error)
                }
                onError(error)
            }
            if Thread.isMainThread {
                errorBlock()
            } else {
                DispatchQueue.main.async { errorBlock() }
            }
        }
        
    }
    
    /// `sendCardMessage` method is used to send formMessage
    /// - Parameters:
    ///     - `cardMessage`: Specifies the `CardMessage` to be sent.
    ///     - `onSuccess`:  A callback that contains `CardMessage` object that is sent.
    ///     - `onError`:  A callback that contains `Error` object which contains errorCode and errorDescription. The callback is received only if there is an error  while sending `CardMessage`.
    /// - Returns: This method does not return anything.
    public static func sendCardMessage(_ cardMessage: CardMessage, onSuccess: @escaping (CardMessage) -> (), onError:  @escaping (CometChatException?) -> ()) {
        
        let interactiveMessage = cardMessage.interactiveMessage()
        interactiveMessage.sender = CometChat.getLoggedInUser()
        interactiveMessage.senderUid = CometChat.getLoggedInUser()?.uid ?? ""
        interactiveMessage.muid = "\(NSDate().timeIntervalSince1970)"
        
        CometChatMessageEvents.ccMessageSent(message: cardMessage, status: MessageStatus.inProgress)
        // Offline ON (read once for this send): the offline send helper emits the public transitions.
        if OfflineGate.isOn() {
            OfflineSend.send(interactiveMessage, onSent: { sent in
                if let sent = sent as? InteractiveMessage { onSuccess(CardMessage.toCardMessage(sent)) }
            }, onFailed: { onError($0) })
            return
        }
        CometChat.sendInteractiveMessage(message: interactiveMessage, onSuccess: { interactiveMessage in
            // iOS 26 fix: Ensure callback is on main thread
            let successBlock = {
                let cardMessage = CardMessage.toCardMessage(interactiveMessage)
                onSuccess(cardMessage)
                CometChatMessageEvents.ccMessageSent(message: cardMessage, status: MessageStatus.success)
            }
            if Thread.isMainThread {
                successBlock()
            } else {
                DispatchQueue.main.async { successBlock() }
            }
        }) { error in
            // iOS 26 fix: Ensure callback is on main thread
            let errorBlock = {
                if let error = error {
                    CometChatMessageEvents.ccMessageSent(message: cardMessage, status: MessageStatus.error)
                }
                onError(error)
            }
            if Thread.isMainThread {
                errorBlock()
            } else {
                DispatchQueue.main.async { errorBlock() }
            }
        }
        
    }
    
    public static func sendSchedulerMessage(schedulerMessage: SchedulerMessage, onSuccess: @escaping (SchedulerMessage) -> (), onError:  @escaping (CometChatException?) -> ()) {
        
        let interactiveMessage = SchedulerMessage.interactiveMessage(from: schedulerMessage)
        interactiveMessage.sender = CometChat.getLoggedInUser()
        interactiveMessage.senderUid = CometChat.getLoggedInUser()?.uid ?? ""
        interactiveMessage.muid = "\(NSDate().timeIntervalSince1970)"
        
        CometChatMessageEvents.ccMessageSent(message: schedulerMessage, status: MessageStatus.inProgress)
        // Offline ON (read once for this send): the offline send helper emits the public transitions.
        if OfflineGate.isOn() {
            OfflineSend.send(interactiveMessage, onSent: { sent in
                if let sent = sent as? InteractiveMessage { onSuccess(SchedulerMessage.toSchedulerMessage(sent)) }
            }, onFailed: { onError($0) })
            return
        }
        CometChat.sendInteractiveMessage(message: interactiveMessage, onSuccess: { interactiveMessage in
            // iOS 26 fix: Ensure callback is on main thread
            let successBlock = {
                let schedulerMessage = SchedulerMessage.toSchedulerMessage(interactiveMessage)
                onSuccess(schedulerMessage)
                CometChatMessageEvents.ccMessageSent(message: schedulerMessage, status: MessageStatus.success)
            }
            if Thread.isMainThread {
                successBlock()
            } else {
                DispatchQueue.main.async { successBlock() }
            }
        }) { error in
            // iOS 26 fix: Ensure callback is on main thread
            let errorBlock = {
                if let error = error { CometChatMessageEvents.ccMessageSent(message: schedulerMessage, status: MessageStatus.error) }
                onError(error)
            }
            if Thread.isMainThread {
                errorBlock()
            } else {
                DispatchQueue.main.async { errorBlock() }
            }
        }
        
    }
}
