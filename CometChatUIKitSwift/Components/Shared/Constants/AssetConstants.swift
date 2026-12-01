//
//  File.swift
//  
//
//  Created by Pushpsen Airekar on 14/02/23.
//

import Foundation
import UIKit

public struct AssetConstants {
    
    static let report = UIImage(systemName: "info.circle")?.withRenderingMode(.alwaysTemplate)
    static let edit = UIImage(systemName: "pencil")?.withRenderingMode(.alwaysTemplate)
    static let delete = UIImage(systemName: "trash")?.withRenderingMode(.alwaysTemplate)
    static let forward = UIImage()
    static let copy = UIImage(systemName: "doc.on.doc")?.withRenderingMode(.alwaysTemplate)
    static let share = UIImage(systemName: "square.and.arrow.up")?.withRenderingMode(.alwaysTemplate)
    static let markAsUnread = UIImage(systemName: "message.badge")?.withRenderingMode(.alwaysTemplate)
    static let translate = UIImage(named: "translate-icon", in: CometChatUIKit.bundle, compatibleWith: nil)?.withRenderingMode(.alwaysTemplate)
    static let messageInfo = UIImage(systemName: "info.circle")?.withRenderingMode(.alwaysTemplate)
    // Directional: flagged so the reply arrow follows the kit's resolved direction (see CometChatLayoutDirection).
    static let reply = UIImage(systemName: "arrowshape.turn.up.left")?.withRenderingMode(.alwaysTemplate).imageFlippedForRightToLeftLayoutDirection()
    // Directional: flagged so the thread arrow mirrors in RTL like the reply arrow above.
    static let thread = UIImage(systemName: "arrow.turn.down.right")?.withRenderingMode(.alwaysTemplate).imageFlippedForRightToLeftLayoutDirection()
    static let privately = UIImage(named: "send-message-in-private", in: CometChatUIKit.bundle, compatibleWith: nil)?.withRenderingMode(.alwaysTemplate)
    static let pinMessage = UIImage(systemName: "pin")?.withRenderingMode(.alwaysTemplate)
    static let unpinMessage = UIImage(systemName: "pin.slash")?.withRenderingMode(.alwaysTemplate)
    static let saveMessage = UIImage(systemName: "bookmark")?.withRenderingMode(.alwaysTemplate)
    static let unsaveMessage = UIImage(systemName: "bookmark.fill")?.withRenderingMode(.alwaysTemplate)
    static let more = UIImage(systemName: "ellipsis")?.withRenderingMode(.alwaysTemplate)
    static let followThread = UIImage(systemName: "bell")?.withRenderingMode(.alwaysTemplate)
    static let unfollowThread = UIImage(systemName: "bell.slash")?.withRenderingMode(.alwaysTemplate)


//      static let spinner = "assets/icons/spinner.png";
//      static let close = "assets/icons/close.png";
//      static let write = "assets/icons/write.png";
//      static let checkmark = "assets/icons/checkmark.png";
//      static let messageReceived = "assets/icons/message_received.png";
//      static let messageSent = "assets/icons/message_sent.png";
//      static let info = "assets/icons/info.png";
//      static let imagePlaceholder = "assets/icons/image_placeholder.png";
//      static let messagesUnsafe = "assets/icons/messages_unsafe.png";
//      static let download = "assets/icons/download.png";
//      static let pause = "assets/icons/pause.png";
//      static let play = "assets/icons/play.png";
//      static let back = "assets/icons/back.png";
//      static let add = "assets/icons/add.png";
//      static let send = "assets/icons/send.png";
//      static let heart = "assets/icons/heart.png";
//      static let smileys = "assets/icons/smileys.png";
//      static let photoLibrary = "assets/icons/photo_library.png";
//      static let attachmentFile = "assets/icons/attachment_file.png";
//      static let audio = "assets/icons/audio.png";
//      static let stop = "assets/icons/stop.png";
//      static let keyboard = "assets/icons/keyboard.png";
//      static let smile = "assets/icons/smile.png";
//      static let warning = "assets/icons/warning.png";
//      static let polls = "assets/icons/polls.png";
//      static let collaborativeWhiteboard = "assets/icons/collaborative_whiteboard.png";
//      static let collaborativeDocument = "assets/icons/collaborative_document.png";
}
