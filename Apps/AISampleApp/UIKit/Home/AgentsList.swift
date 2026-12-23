import UIKit
import AppSupport
import CometChatUIKit
import CometChatSDK

/// The AI sample's home, straight after sign-in: Android's `AIAssistantUsersScreen.kt` as v5's
/// `openAIAgents()` builds it — the users list filtered to the agentic role, titled "AI Agents",
/// with the signed-in user's avatar in the bar. A tap opens that agent's chat.
@MainActor
enum AgentsList {

    static func make(flow: AppFlow) -> CometChatUsers {
        // v5's builder: `set(limit: 30).set(roles: ["@agentic"])`.
        let agents = UsersRequest.UsersRequestBuilder().set(limit: 30).set(roles: ["@agentic"])
        let list = CometChatUsers(usersRequestBuilder: agents)
        list.title = AppStrings.aiAgents
        list.set(onItemClick: { [weak list] agent, _ in
            list?.navigationController?.pushViewController(AIChatViewController(agent: agent), animated: true)
        })
        list.set(onError: { print("uikit ai agents error:", $0.errorDescription) })
        // The list's own bar slot: it resets `navigationItem.rightBarButtonItems` from it.
        list.setOverflowMenu(accountButton(flow: flow, presenter: { [weak list] in list }))
        return list
    }

    /// The signed-in user's avatar and its menu, as Android's AI sample has them: the name (no
    /// action), Logout, and the version line. The avatar is v5's: 30 pt, initials in Caption1
    /// medium on the primary colour until the image loads, and the menu as the button's primary
    /// action.
    private static func accountButton(flow: AppFlow,
                                      presenter: @escaping @MainActor () -> UIViewController?) -> UIBarButtonItem {
        let menu = UIMenu(children: [
            UIAction(title: flow.signedInName, image: UIImage(systemName: "person.circle")) { _ in },
            // The app language and the Kit direction, after sign-in too.
            AppPreferencesScreen.menuAction(preferences: flow.preferences) { presenter()?.present($0, animated: true) },
            UIAction(title: AppStrings.logout, image: UIImage(systemName: "rectangle.portrait.and.arrow.right"),
                     attributes: .destructive) { _ in Task { await flow.signOut() } },
            UIAction(title: AccountInfo.versionLabel, attributes: .disabled) { _ in },
        ])
        let avatar = CometChatAvatar()
        avatar.style.size = 30
        avatar.style.backgroundColor = CometChatUIKitTheme.shared.primary
        avatar.style.textColor = .white
        avatar.style.textFont = CometChatUIKitTheme.shared.caption1Medium
        avatar.setAvatar(avatarUrl: flow.signedInAvatar?.absoluteString, with: flow.signedInName)
        avatar.isUserInteractionEnabled = false
        let button = UIButton(type: .custom)
        button.addSubview(avatar)
        avatar.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            avatar.widthAnchor.constraint(equalToConstant: 30),
            avatar.heightAnchor.constraint(equalToConstant: 30),
            avatar.centerXAnchor.constraint(equalTo: button.centerXAnchor),
            avatar.centerYAnchor.constraint(equalTo: button.centerYAnchor),
            button.widthAnchor.constraint(equalToConstant: 30),
            button.heightAnchor.constraint(equalToConstant: 30),
        ])
        button.menu = menu
        button.showsMenuAsPrimaryAction = true
        button.accessibilityLabel = flow.signedInName
        return UIBarButtonItem(customView: button)
    }
}
