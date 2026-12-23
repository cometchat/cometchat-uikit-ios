import SwiftUI
import AppSupport
import UIKit
import CometChatSwiftUI
import CometChatSDK

// The SwiftUI home's Groups tab, and the group flows behind it (GroupFlows.swift).

/// The groups tab, as Android's sample app has it: a tap opens the group's chat — joining a
/// public group on the way, and asking the password for a protected one — and the bar's
/// button creates a group. The chat's header leads to the group's details.
struct HomeSwiftUIGroups: View {
    @State private var openChat: ChatTarget?
    // The tab owns the store so the join sheet can join through it.
    @State private var store = GroupsStore()
    @State private var asking: AskedGroup?
    @State private var isCreating = false

    var body: some View {
        NavigationStack {
            CometChatGroups(
                groupsStore: store,
                overflowMenu: { AnyView(Menu {
                    Button(AppStrings.newGroup, systemImage: "plus") { isCreating = true }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }) },
                embedsNavigationStack: false,
                trailingView: { group in
                    AnyView(Text(verbatim: group.hasJoined ? AppStrings.joined : "")
                        .font(.caption).foregroundStyle(.secondary))
                },
                // A joined group, a public one the list has just joined for us — or a password
                // group we are not in yet, which is ours to ask the password for.
                onItemClick: { group in
                    if group.hasJoined {
                        openChat = ChatTarget(group: group)
                    } else {
                        asking = AskedGroup(group: group)
                    }
                },
                onError: { print("groups error:", $0.message) })
            .chatDestination(item: $openChat)
            .sheet(isPresented: $isCreating) {
                CreateGroupSheet { created in
                    if created.hasJoined { openChat = ChatTarget(group: created) }
                }
            }
            .sheet(item: $asking) { asked in
                JoinPasswordGroupSheet(group: asked.group, store: store) { joined in
                    openChat = ChatTarget(group: joined)
                }
            }
        }
    }
}

/// A group the join sheet is asking the password for.
struct AskedGroup: Identifiable, Hashable {
    let group: CometChatSDK.Group
    var id: String { group.guid }
    static func == (lhs: AskedGroup, rhs: AskedGroup) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
