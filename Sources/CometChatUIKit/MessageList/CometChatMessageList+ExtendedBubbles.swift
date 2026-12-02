import UIKit
import CometChatSDK
import CometChatCore

// The built-in views beyond the core six kinds — meeting, sticker, poll, collaborative, card and AI
// (bubbles.md §4.9-§4.15). Each is the Kotlin toolkit's bubble in v5's look.

extension CometChatMessageList {

    /// Join opens the meeting through the coordinator, with the session id the Kit wrote —
    /// `customData["sessionID"]`, read here rather than taken from the bubble, which reads
    /// Compose's `sessionId` and so hands over an empty id (android-bugs.md L155, ruled "Leave").
    /// A message with no session id joins nothing. The screen is `CometChatCallPresenter`'s when
    /// it is started, else presented full screen from the list's controller.
    func joinMeeting(_ message: ChatMessage) {
        guard let meeting = MeetingSession(message.custom) else { return }
        let coordinator = callCoordinator ?? .shared
        let joined = coordinator.joinMeeting(sessionID: meeting.sessionID, kind: meeting.kind,
                                             title: group?.name ?? user?.name ?? "",
                                             avatarURL: group?.icon.flatMap(URL.init(string:)))
        CallScreenPresentation.present(from: self, coordinator: coordinator) {
            CometChatOngoingCall(store: joined, coordinator: coordinator)
        }
    }

    /// Open on a collaborative document or whiteboard: the link in the Kit's web view, pushed on the
    /// navigation stack the list sits in — v5's `CollaborativeDocumentViewModel.swift:110-120` and
    /// `CollaborativeWhiteboardViewModel.swift:111-122`. A list with no navigation controller presents
    /// it in one, with a close button, from the list's presenter (v5 opened nothing there). A message
    /// with no link, or one that is not a URL, opens nothing — Compose's handler ignores it too
    /// (`CometChatCollaborativeBubble.kt:157-166`). Kotlin's View list opens nothing at all (L174, L308).
    func openCollaborative(_ message: ChatMessage, link: String) {
        guard let url = CometChatWebView.url(link) else { return }
        let title = message.collaborative?.type == .whiteboard ? CometChatStrings.messageCollaborativeWhiteboard
                                                                : CometChatStrings.messageCollaborativeDocument
        let web = CometChatWebView(url: url, title: title)
        if let navigation = hostController?.navigationController {
            navigation.pushViewController(web, animated: true)
        } else if let presenter = presentingController {
            web.showsCloseButton = true
            let navigation = UINavigationController(rootViewController: web)
            navigation.modalPresentationStyle = .fullScreen
            presenter.present(navigation, animated: true)
        }
    }
}

// MARK: - AI panels

extension CometChatMessageList {
    /// The conversation starter, smart replies and summary in the footer region (plan §2.3).
    func renderAI() { renderAIPanels() }
}
