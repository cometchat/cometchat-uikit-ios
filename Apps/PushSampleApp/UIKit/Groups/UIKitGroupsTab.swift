import SwiftUI
import UIKit
import AppSupport
import CometChatUIKit
import CometChatSDK

extension UIKitHomeScreens {
    /// As Android's and v5's sample apps: a joined group opens its chat; a password group we are
    /// not in opens the join sheet, which joins through the list's own store; the bar's menu
    /// creates a group.
    static func groups() -> CometChatGroups {
        let groups = CometChatGroups()
        groups.set(trailingView: { group in
            let label = UILabel()
            label.text = group.hasJoined ? AppStrings.joined : ""
            label.font = .preferredFont(forTextStyle: .caption1)
            label.textColor = .secondaryLabel
            return label
        })
        let openChat: (CometChatSDK.Group) -> Void = { [weak groups] group in
            groups?.navigationController?
                .showDetail(UIKitChatViewController(user: nil, group: group))
        }
        groups.set(onItemClick: { [weak groups] group, _ in
            guard !group.hasJoined else { openChat(group); return }
            guard let groups else { return }
            let sheet = UIHostingController(rootView: JoinPasswordGroupSheet(
                group: group, store: groups.groupsStore, onJoined: openChat))
            groups.present(sheet, animated: true)
        })
        groups.set(onError: { print("uikit groups error:", $0.errorCode) })
        groups.setOverflowMenu(UIBarButtonItem(image: UIImage(systemName: "ellipsis.circle"), menu: UIMenu(children: [
            UIAction(title: AppStrings.newGroup, image: UIImage(systemName: "plus")) { [weak groups] _ in
                let sheet = UIHostingController(rootView: CreateGroupSheet { created in
                    if created.hasJoined { openChat(created) }
                })
                groups?.present(sheet, animated: true)
            },
        ])))
        return groups
    }
}
