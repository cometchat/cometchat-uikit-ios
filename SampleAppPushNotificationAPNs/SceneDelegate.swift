//
//  SceneDelegate.swift
//  Sample App v5
//
//  Created by Suryansh on 17/10/24.
//

import UIKit
import FirebaseAuth
import CometChatUIKitSwift
import CometChatSDK
import CometChatPushNotificationsSwift

var userLoggedIn = false
func isUserLoggedIn() -> Bool{
    if let loggedInUser = CometChatUIKit.getLoggedInUser(),
       let currentUser = Auth.auth().currentUser,
       loggedInUser.uid != currentUser.uid {
        userLoggedIn = true  // User is logged in
    } else {
        userLoggedIn = false // User is not logged in
    }
    return userLoggedIn
}

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?
    var currentScene: UIScene?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        // Use this method to optionally configure and attach the UIWindow `window` to the provided UIWindowScene `scene`.
        // If using a storyboard, the `window` property will automatically be initialized and attached to the scene.
        // This delegate does not imply the connecting scene or session are new (see `application:configurationForConnectingSceneSession` instead).
        guard let windowScene = (scene as? UIWindowScene) else { return }
        
        currentScene = scene

        // Before any UI exists: the saved language and the app direction it implies.
        AppLanguageSetting.applyStored()
                
        initialisationCometChatUIKit(completion: {
            if CometChat.getLoggedInUser() != nil {
                self.setRootViewController(self.makeChatRoot())
            } else {
                
                if AppConstants.APP_ID.isEmpty || AppConstants.AUTH_KEY.isEmpty || AppConstants.REGION.isEmpty {
                    self.setRootViewController(ChangeAppCredentialsVC())
                } else {
                    self.setRootViewController(LoginWithUidVC())
                }
            }
        })
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        // Called as the scene is being released by the system.
        // This occurs shortly after the scene enters the background, or when its session is discarded.
        // Release any resources associated with this scene that can be re-created the next time the scene connects.
        // The scene may re-connect later, as its session was not necessarily discarded (see `application:didDiscardSceneSessions` instead).
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        // Called when the scene has moved from an inactive state to an active state.
        // Use this method to restart any tasks that were paused (or not yet started) when the scene was inactive.
        CometChatPushNotifications.shared.clearBadgeCount()
        print("Badge count cleared")
    }

    func sceneWillResignActive(_ scene: UIScene) {
        // Called when the scene will move from an active state to an inactive state.
        // This may occur due to temporary interruptions (ex. an incoming phone call).
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
        // Called as the scene transitions from the background to the foreground.
        // Use this method to undo the changes made on entering the background.
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        // Called as the scene transitions from the foreground to the background.
        // Use this method to save data, release shared resources, and store enough scene-specific state information
        // to restore the scene back to its current state.
    }
    
    /// The signed-in root. Built again after a language change, so every screen opens in the new language and direction.
    func makeChatRoot() -> UIViewController {
        if UIDevice.current.userInterfaceIdiom == .pad {
            return SplitViewController()
        }
        return UINavigationController(rootViewController: HomeScreenViewController())
    }

    /// Rebuilds the signed-in root so the screens opened from now on use the current language.
    func rebuildChatRoot() {
        guard CometChat.getLoggedInUser() != nil else { return }
        homeScreen(in: window?.rootViewController)?.disconnectKitListeners()
        setRootViewController(makeChatRoot())
    }

    /// The home screen inside a chat root (a navigation controller on iPhone, the split view's primary column on iPad).
    private func homeScreen(in root: UIViewController?) -> HomeScreenViewController? {
        if let navigation = root as? UINavigationController {
            return navigation.viewControllers.compactMap { $0 as? HomeScreenViewController }.first
        }
        if let split = root as? UISplitViewController {
            return split.viewControllers.lazy.compactMap { self.homeScreen(in: $0) }.first
        }
        return nil
    }

    func setRootViewController(_ viewController: UIViewController){
      
      guard let scene = (currentScene as? UIWindowScene) else { return }
      
        UIView.animate(withDuration: 0.2) {  [weak self] in
            guard let self else { return }
            window = UIWindow(frame: scene.coordinateSpace.bounds)
            window?.tintColor = CometChatTheme.primaryColor
            window?.windowScene = scene
            
            //adding fade transition
            let transition = CATransition()
            transition.type = .fade
            transition.duration = 0.3 // Adjust the duration for smoother or faster transitions
            window?.layer.add(transition, forKey: kCATransition)
            
            window?.rootViewController = viewController
            window?.makeKeyAndVisible()
        }
      
    }
    
    func initialisationCometChatUIKit(completion: @escaping () -> ()) {
                
        AppConstants.retrieveAppConstants()
        
        if AppConstants.APP_ID.isEmpty || AppConstants.AUTH_KEY.isEmpty || AppConstants.REGION.isEmpty {
            print("Incorrect App Constants")
            completion()
        } else {
                        
            let uikitSettings = UIKitSettings()
            uikitSettings.set(appID: AppConstants.APP_ID)
                .set(authKey: AppConstants.AUTH_KEY)
                .set(region: AppConstants.REGION)
                .subscribePresenceForAllUsers()
                .enable(inAppIncomingCall: false)
            // The push sample app turns offline support ON (the kit itself keeps it OFF unless the app
            // calls setOfflineConfig). Launch with `-SampleOfflineOff` to run with offline off.
            if !ProcessInfo.processInfo.arguments.contains("-SampleOfflineOff") {
                _ = uikitSettings.setOfflineConfig(OfflineConfig.Builder().setEnabled(true).build())
            }
            _ = uikitSettings.build()
            
            CometChatUIKit.init(uiKitSettings: uikitSettings, result: { result in
                switch result {
                case .success(_):
                    CometChat.setSource(resource: "uikit-v5", platform: "ios", language: "swift")
                    // Tell the push SDK the Calls stack is ready so a call that arrived
                    // during cold start can be presented.
                    CometChatPushNotifications.shared.notifyCallsSDKReady()
                    completion()
                case .failure(let error):
                    print("Initialization Error: \(error.localizedDescription)")
                    completion()
                }
            })
        }
    }
}

