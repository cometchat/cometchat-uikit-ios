import Foundation
import SwiftUI
import Testing
import UIKit
@testable import AppSupport

/// The sample apps' own words come from AppSupport's catalogue in the Kit's 19 locales
/// (``AppStrings``), and the Language & Direction screen is one tap away in every app's
/// home menu.
@MainActor
@Suite("The apps' own strings and the home menu's way to Language & Direction")
struct AppStringsTests {

    /// `Apps/`, from this file's place in the checkout (the simulator reads the Mac's files).
    private static let apps = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// The catalogue's bundle for one locale.
    private func bundle(_ locale: String) throws -> Bundle {
        let path = try #require(AppSupportStrings.bundle.path(forResource: locale, ofType: "lproj"), "no \(locale).lproj")
        return try #require(Bundle(path: path))
    }

    private func value(_ key: String, in locale: String) throws -> String {
        try bundle(locale).localizedString(forKey: key, value: nil, table: "Localizable")
    }

    /// Every plain accessor and its key.
    private static let pairs: [(String, String)] = [
            (AppStrings.cancel, "app_cancel"),
            (AppStrings.ok, "app_ok"),
            (AppStrings.joined, "app_group_joined"),
            (AppStrings.chats, "app_tab_chats"),
            (AppStrings.calls, "app_tab_calls"),
            (AppStrings.users, "app_tab_users"),
            (AppStrings.groups, "app_tab_groups"),
            (AppStrings.notifications, "app_tab_notifications"),
            (AppStrings.createConversation, "app_menu_create_conversation"),
            (AppStrings.savedMessages, "app_menu_saved_messages"),
            (AppStrings.aiAssistants, "app_ai_assistants"),
            (AppStrings.logout, "app_menu_logout"),
            (AppStrings.aiAgents, "app_ai_agents"),
            (AppStrings.newChat, "app_new_chat"),
            (AppStrings.thread, "app_thread"),
            (AppStrings.search, "app_chat_search"),
            (AppStrings.viewDetails, "app_chat_view_details"),
            (AppStrings.userInfo, "app_user_info"),
            (AppStrings.voice, "app_voice"),
            (AppStrings.video, "app_video"),
            (AppStrings.pinnedMessages, "app_pinned_messages"),
            (AppStrings.block, "app_block"),
            (AppStrings.unblock, "app_unblock"),
            (AppStrings.deleteChat, "app_delete_chat"),
            (AppStrings.delete, "app_delete"),
            (AppStrings.blockTitle, "app_block_confirm_title"),
            (AppStrings.unblockTitle, "app_unblock_confirm_title"),
            (AppStrings.deleteChatTitle, "app_delete_chat_confirm_title"),
            (AppStrings.blockMessage, "app_block_confirm_message"),
            (AppStrings.unblockMessage, "app_unblock_confirm_message"),
            (AppStrings.deleteChatMessage, "app_delete_chat_confirm_message"),
            (AppStrings.userBlocked, "app_user_blocked"),
            (AppStrings.blockFailed, "app_block_failed"),
            (AppStrings.userUnblocked, "app_user_unblocked"),
            (AppStrings.unblockFailed, "app_unblock_failed"),
            (AppStrings.deleteFailed, "app_delete_failed"),
            (AppStrings.blockedBarMessage, "app_blocked_bar_message"),
            (AppStrings.blockedBarUnblock, "app_blocked_bar_unblock"),
            (AppStrings.errorTryAgain, "app_error_try_again"),
            (AppStrings.errorGeneric, "app_error_generic"),
            (AppStrings.groupPublic, "app_group_type_public"),
            (AppStrings.groupPrivate, "app_group_type_private"),
            (AppStrings.groupProtected, "app_group_type_protected"),
            (AppStrings.groupType, "app_group_type"),
            (AppStrings.groupName, "app_group_name"),
            (AppStrings.groupNamePlaceholder, "app_group_name_placeholder"),
            (AppStrings.password, "app_group_password"),
            (AppStrings.passwordPlaceholder, "app_group_password_placeholder"),
            (AppStrings.createGroup, "app_group_create"),
            (AppStrings.newGroup, "app_group_new"),
            (AppStrings.joinGroupTitle, "app_group_join_title"),
            (AppStrings.joinGroupButton, "app_group_join_button"),
            (AppStrings.leaveGroup, "app_group_leave_title"),
            (AppStrings.deleteAndExit, "app_group_delete_and_exit"),
            (AppStrings.leaveMessage, "app_group_leave_confirm_message"),
            (AppStrings.deleteGroupMessage, "app_group_delete_confirm_message"),
            (AppStrings.leave, "app_group_leave"),
            (AppStrings.noLongerMember, "app_group_no_longer_member"),
            (AppStrings.viewMembers, "app_group_view_members"),
            (AppStrings.addMembers, "app_group_add_members"),
            (AppStrings.bannedMembers, "app_group_banned_members"),
            (AppStrings.groupDetails, "app_group_details"),
            (AppStrings.noBannedTitle, "app_group_no_banned_title"),
            (AppStrings.noBannedMessage, "app_group_no_banned_message"),
            (AppStrings.back, "app_back"),
            (AppStrings.unban, "app_unban"),
            (AppStrings.myGroupMembers, "app_demo_my_group_members"),
            (AppStrings.members, "app_members"),
            (AppStrings.chat, "app_demo_chat"),
            (AppStrings.selectOne, "app_demo_select_one"),
            (AppStrings.selectMany, "app_demo_select_many"),
            (AppStrings.noSelection, "app_demo_no_selection"),
            (AppStrings.selection, "app_demo_selection"),
            (AppStrings.single, "app_demo_single"),
            (AppStrings.multiple, "app_demo_multiple"),
    ]

    /// The keys behind a format: a name, a count or a plural.
    private static let formatKeys = ["app_user_blocked_by_me", "app_user_has_blocked_me", "app_group_members_count",
                                     "app_selected_count", "app_unban_title", "app_unban_confirm_message"]

    @Test("Each accessor reads its own catalogue key, in English as the apps said it before")
    func accessorsReadTheirKeys() throws {
        for (value, key) in Self.pairs {
            #expect(value == (try self.value(key, in: "en")), "\(key)")
            #expect(value != key, "\(key) fell through to its key")
        }
        #expect(Set(Self.pairs.map(\.1)).count == Self.pairs.count, "a key is listed twice")
        // The words the screens showed in English before they were localised, unchanged.
        #expect(AppStrings.userInfo == "User Info")
        #expect(AppStrings.block == "Block")
        #expect(AppStrings.chats == "Chats")
        #expect(AppStrings.logout == "Logout")
        #expect(AppStrings.deleteChatMessage == "Are you sure you want to delete this chat? This action cannot be undone.")
    }

    @Test("Every app string is in Arabic in the Arabic catalogue, and in each of the 19 locales")
    func arabicAndEveryLocale() throws {
        let arabicScript = try Regex("[\\u0600-\\u06FF]")
        for key in Self.pairs.map(\.1) + Self.formatKeys {
            // A plural reads back as its format; its Arabic is in the form the count picks.
            let format = try value(key, in: "ar")
            let arabic = key == "app_group_members_count" ? String(format: format, locale: Locale(identifier: "ar"), 5) : format
            #expect(arabic.contains(arabicScript), "\(key) is not Arabic in ar: \(arabic)")
            for locale in AppPreferences.kitLocales {
                let text = try value(key, in: locale)
                #expect(text != key && !text.isEmpty, "\(locale) has no \(key)")
            }
        }
        #expect(try value("app_user_info", in: "ar") == "معلومات المستخدم")
        #expect(try value("app_block", in: "ar") == "حظر")
        #expect(try value("app_tab_chats", in: "ar") == "المحادثات")
    }

    @Test("Words the Kit also says read as the Kit says them, in every locale",
          arguments: [("app_tab_chats", "cometchat_chats"), ("app_tab_users", "cometchat_users"),
                      ("app_tab_groups", "cometchat_groups"), ("app_block", "cometchat_block"),
                      ("app_unblock", "cometchat_unblock"), ("app_menu_saved_messages", "cometchat_saved_messages")])
    func kitWordsMatchTheKit(appKey: String, kitKey: String) throws {
        let catalog = Self.apps.deletingLastPathComponent()
            .appending(path: "Sources/CometChatCore/Localization/Resources/Localizable.xcstrings")
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: catalog)) as? [String: Any]
        let entry = try #require((json?["strings"] as? [String: Any])?[kitKey] as? [String: Any])
        let localizations = try #require(entry["localizations"] as? [String: [String: [String: String]]])
        for locale in AppPreferences.kitLocales where locale != "en-GB" {
            #expect(try value(appKey, in: locale) == localizations[locale]?["stringUnit"]?["value"], "\(appKey) in \(locale)")
        }
    }

    @Test("A name goes in between FSI and PDI, in the language's own sentence")
    func namesAreIsolated() throws {
        #expect(AppStrings.youBlocked("Ana") == "You have blocked \u{2068}Ana\u{2069}")
        #expect(AppStrings.blockedYou("Ana") == "\u{2068}Ana\u{2069} has blocked you")
        #expect(AppStrings.unbanTitle("Ana") == "Unban \u{2068}Ana\u{2069}")
        #expect(AppStrings.unbanMessage("Ana") == "Are you sure you want to unban \u{2068}Ana\u{2069}?")
        let arabic = AppStrings.named(try value("app_user_blocked_by_me", in: "ar"), "Ana")
        #expect(arabic == "لقد حظرت \u{2068}Ana\u{2069}")
    }

    @Test("Counts: the member count is a plural, as the apps counted before; the selection count is formatted")
    func counts() throws {
        #expect(AppStrings.membersCount(0) == "0 Member")
        #expect(AppStrings.membersCount(1) == "1 Member")
        #expect(AppStrings.membersCount(2) == "2 Members")
        #expect(AppStrings.membersCount(12) == "12 Members")
        #expect(AppStrings.selectedCount(3) == "3 Selected")
        // Arabic's own forms: two, few, many.
        let format = try value("app_group_members_count", in: "ar")
        let arabic = Locale(identifier: "ar")
        #expect(String(format: format, locale: arabic, 2) == "2 عضوان")
        #expect(String(format: format, locale: arabic, 5) == "5 أعضاء")
        #expect(String(format: format, locale: arabic, 11) == "11 عضوًا")
    }

    // MARK: The home menu's way in

    @Test("A UIKit home menu's entry says Language & Direction with the globe, and presents the screen")
    func uikitMenuAction() throws {
        let preferences = AppPreferences(defaults: UserDefaults(suiteName: "menu.\(UUID().uuidString)")!,
                                         launch: LaunchOptions(arguments: ["App"]), setKitDirection: { _ in })
        var presented: [UIViewController] = []
        let action = AppPreferencesScreen.menuAction(preferences: preferences) { presented.append($0) }
        #expect(action.title == "Language & Direction")
        #expect(action.image != nil)
        #expect(action.accessibilityIdentifier == "app.preferences.open")
        action.performWithSender(nil, target: nil)
        #expect(presented.count == 1)
        let screen = try #require(presented.first as? UIHostingController<AppPreferencesScreen>)
        _ = screen.view
    }

    @Test("A SwiftUI home menu's entry opens the menu's sheet")
    func swiftUIMenuItem() {
        var isPresented = false
        let binding = Binding(get: { isPresented }, set: { isPresented = $0 })
        let item = AppPreferencesMenuItem(isPresented: binding)
        let host = UIHostingController(rootView: Menu("Account") { item })
        host.view.frame = CGRect(x: 0, y: 0, width: 320, height: 200)
        host.view.layoutIfNeeded()
        _ = item.body
        #expect(!isPresented)
        item.open()
        #expect(isPresented)
    }

    @Test("The sign-in screens' way in is the same entry: Language & Direction, the globe and its identifier")
    func signInButton() {
        let preferences = AppPreferences(defaults: UserDefaults(suiteName: "button.\(UUID().uuidString)")!,
                                         launch: LaunchOptions(arguments: ["App"]), setKitDirection: { _ in })
        let button = AppPreferencesButton(preferences: preferences)
        _ = button.body
        let host = UIHostingController(rootView: button)
        let size = host.sizeThatFits(in: CGSize(width: 320, height: 200))
        #expect(size.width > 0 && size.height > 0, "the button draws nothing")
        // The pre-sign-in UI tests and the home menu's test find it by these.
        #expect(AppPreferencesScreen.openID == "app.preferences.open")
        #expect(AppPreferencesScreen.symbol == "globe")
        #expect(UIImage(systemName: AppPreferencesScreen.symbol) != nil)
    }

    // MARK: No English left in the apps' screens

    /// A UI call handed an English literal: `Text("Chats")`, `Button("Logout", …)`,
    /// `.navigationTitle("New Chat")`, `UIAction(title: "Chat", …)`, `title = "AI Agents"`,
    /// `static let title = "User Info"`, `case .block: "Block"`.
    private static let englishLiteral = try! Regex(
        #"(?:\b(?:Text|Button|Label|Picker|TextField|SecureField|Toggle|Section|navigationTitle|accessibilityLabel|alert|confirmationDialog)\(\s*(?:verbatim:\s*)?"[A-Z][a-zA-Z]"#
        + #"|\b(?:title|message|items|placeholder):\s*\[?\s*"[A-Z][a-zA-Z]"#
        + #"|\.?\b(?:title|text|placeholder|prompt)\s*=\s*"[A-Z][a-zA-Z]"#
        + #"|\bstatic let \w+ = "[A-Z][a-z]"#
        + #"|\bcase [^:]+:\s*"[A-Z][a-z][^"]*"$)"#)
        // Word boundaries between letters and the rest, so `label.text` has one before `text`.
        .wordBoundaryKind(.simple)

    @Test("The four apps' screens hand no English literal to the screen",
          arguments: ["SampleApp", "MasterApp", "AISampleApp", "PushSampleApp"])
    func noEnglishLiterals(app: String) throws {
        let folder = Self.apps.appending(path: app)
        let files = try #require(FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil))
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" && !$0.path.contains("UITests") }
        #expect(files.count > 5, "\(app) has no sources at \(folder.path)")
        var found: [String] = []
        for file in files {
            for (number, line) in try String(contentsOf: file, encoding: .utf8).split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                let code = line.trimmingCharacters(in: .whitespaces)
                if code.hasPrefix("//") || code.contains("print(") { continue }
                if code.contains(Self.englishLiteral) {
                    found.append("\(file.lastPathComponent):\(number + 1): \(code)")
                }
            }
        }
        #expect(found.isEmpty, "English literals:\n\(found.joined(separator: "\n"))")
    }

    @Test("The scan finds what it is meant to find", arguments: [
        #"Text("Chats")"#, #"Button("Logout", systemImage: "x") {}"#, #".navigationTitle("New Chat")"#,
        #"UIAction(title: "Chat", image: nil) { _ in }"#, #"list.title = "AI Agents""#, #"static let title = "User Info""#,
        #"case .block: "Block""#, #"label.text = "Joined""#, #"UISegmentedControl(items: ["Users", "Groups"])"#, #"Text(verbatim: "Name")"#,
    ])
    func scanCatches(line: String) {
        #expect(line.contains(Self.englishLiteral))
    }

    @Test("The scan leaves identifiers, symbols and diagnostics alone", arguments: [
        #".accessibilityIdentifier("sample.account")"#, #"Image(systemName: "bell")"#, #"Text(verbatim: "owner: \(x)")"#,
        #"Button(AppStrings.logout, systemImage: "rectangle.portrait.and.arrow.right")"#, #"case "search": searching = true"#,
    ])
    func scanIgnores(line: String) {
        #expect(!line.contains(Self.englishLiteral))
    }
}
