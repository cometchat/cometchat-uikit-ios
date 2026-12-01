//
//  ConversationHelper.swift
//  CometChatUIKitSwift
//
//  Created by Dawinder on 27/09/24.
//

import UIKit
import Foundation

internal func addImageToText(text: String, image: String, flipsForRightToLeft: Bool = false, additionalConfiguration: AdditionalConfiguration) -> NSMutableAttributedString{
    let text = text
    let imageName = image

    var image = UIImage(named: imageName, in: CometChatUIKit.bundle, compatibleWith: nil)?.withRenderingMode(.alwaysTemplate).withTintColor(additionalConfiguration.conversationsStyle.messageTypeImageTint) ?? UIImage()
    // A directional icon (call direction) is flagged in code so it follows the kit's resolved direction exactly once.
    if flipsForRightToLeft { image = image.imageFlippedForRightToLeftLayoutDirection() }

    let imageAttachment = NSTextAttachment()
    imageAttachment.image = image
    
    let imageOffsetY: CGFloat = -3.0
    imageAttachment.bounds = CGRect(x: 0, y: imageOffsetY, width: 16, height: 16)

    let imageString = NSAttributedString(attachment: imageAttachment)
    
    let textString = NSMutableAttributedString(string: text, attributes: [.font: additionalConfiguration.conversationsStyle.listItemSubTitleFont])
    
    let finalAttributedString = NSMutableAttributedString()
    finalAttributedString.append(imageString)
    finalAttributedString.append(NSAttributedString(string: " "))
    finalAttributedString.append(textString)

    return finalAttributedString
}

private var flaggedAttachmentsKey: UInt8 = 0

/// Marks `label` (whose attributed text is `text`) when the text carries a direction-flagged image in an attachment, so
/// `mirrorFlaggedAttachments(in:)` revisits only these labels. Reading `attributedText` of a label that was given a plain
/// `text` changes how it aligns in right-to-left, so a row's other labels must not be read.
internal func markFlaggedAttachments(of text: NSAttributedString?, on label: UILabel) {
    guard let text, text.length > 0 else { return }
    var flagged = false
    text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, _, stop in
        if let image = (value as? NSTextAttachment)?.image, image.flipsForRightToLeftLayoutDirection {
            flagged = true
            stop.pointee = true
        }
    }
    objc_setAssociatedObject(label, &flaggedAttachmentsKey, flagged ? true : nil, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
}

/// Draws the direction-flagged images in the text attachments of the labels marked by `markFlaggedAttachments` under
/// `view` mirrored when the label lays out right to left, and as drawn otherwise. A text attachment draws its image as
/// given and ignores `flipsForRightToLeftLayoutDirection`, so a flagged call-direction icon in a conversation subtitle
/// would stay as drawn in every kit direction. Call it after the kit has pushed its direction into `view`: a label's
/// effective direction is then the kit's resolved one. A mirrored copy keeps the flag and has the `.upMirrored`
/// orientation, so the state can be read back and an unchanged label is left alone.
internal func mirrorFlaggedAttachments(in view: UIView) {
    if let label = view as? UILabel, objc_getAssociatedObject(label, &flaggedAttachmentsKey) != nil,
       let text = label.attributedText, text.length > 0 {
        let wantsMirrored = label.effectiveUserInterfaceLayoutDirection == .rightToLeft
        let result = NSMutableAttributedString(attributedString: text)
        var changed = false
        text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, range, _ in
            guard let attachment = value as? NSTextAttachment, let image = attachment.image,
                  image.flipsForRightToLeftLayoutDirection,
                  (image.imageOrientation == .upMirrored) != wantsMirrored else { return }
            let swapped = NSTextAttachment()
            swapped.image = image.withHorizontallyFlippedOrientation().imageFlippedForRightToLeftLayoutDirection()
            swapped.bounds = attachment.bounds
            result.addAttribute(.attachment, value: swapped, range: range)
            changed = true
        }
        if changed { label.attributedText = result }
    }
    view.subviews.forEach { mirrorFlaggedAttachments(in: $0) }
}
