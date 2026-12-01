//
//  CometChatEmojiKeyboardItem.swift
 
//
//  Created by Abdullah Ansari on 08/06/22.
//

import UIKit

class CometChatEmojiKeyboardItem: UICollectionViewCell {
    /// Layout direction state (ENG-41328); the cell takes the direction of the component it sits in.
    let kitDirection = CometChatLayoutDirectionState()

    override func layoutSubviews() {
        super.layoutSubviews()
        // Rows are created on dequeue and scrolled in without a parent layout pass.
        kitApplyLayoutDirection()
    }


    static let idetifier = "CometChatEmojiKeyboardItem"
    @IBOutlet weak var emojiIcon: UIImageView!
    
    override func awakeFromNib() {
        super.awakeFromNib()
        // Initialization code
    }

}
