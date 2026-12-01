//
//  AIConversationStarterCell.swift
//  CometChatUIKitSwift
//
//  Created by Dawinder on 18/11/24.
//

import Foundation
import UIKit

class AIConversationStarterCell: UITableViewCell {
    /// Layout direction state (ENG-41328); the cell takes the direction of the component it sits in.
    let kitDirection = CometChatLayoutDirectionState()

    override func layoutSubviews() {
        super.layoutSubviews()
        // Rows are created on dequeue and scrolled in without a parent layout pass.
        kitApplyLayoutDirection()
    }


    // The suggestion is AI-generated text, so it follows its own language like a text bubble
    // (ENG-57168, ENG-41306): a `MarkdownParagraphLabel` is skipped by the kit's direction push, so an
    // English suggestion in an RTL chat is not forced right to left, nor an Arabic one in an LTR chat.
    let cellLabel: UILabel = {
        let label = MarkdownParagraphLabel().withoutAutoresizingMaskConstraints()
        label.numberOfLines = 0
        label.lineBreakMode = .byWordWrapping
        return label
    }()
    
    let containerView: UIView = {
        let view = UIView().withoutAutoresizingMaskConstraints()
        view.backgroundColor = .clear
        return view
    }()
    
    var onButtonClicked: ((String) -> Void)?
    
    private var trailingConstraint: NSLayoutConstraint!
    
    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupViews()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }
    
    private func setupViews() {
        selectionStyle = .none
        contentView.addSubview(containerView)
        containerView.addSubview(cellLabel)
        
        NSLayoutConstraint.activate([
            cellLabel.topAnchor.constraint(equalTo: containerView.topAnchor, constant: CometChatSpacing.Padding.p2),
            cellLabel.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: CometChatSpacing.Padding.p5),
            cellLabel.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -CometChatSpacing.Padding.p2)
        ])
        
        trailingConstraint = cellLabel.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -CometChatSpacing.Padding.p5)
        trailingConstraint.isActive = true
        
        NSLayoutConstraint.activate([
            containerView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: CometChatSpacing.Padding.p1),
            containerView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: CometChatSpacing.Padding.p),
            containerView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -CometChatSpacing.Padding.p1)
        ])
        
        trailingConstraint = containerView.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -CometChatSpacing.Padding.p)
        trailingConstraint.isActive = true
    }
    
    func configure(with text: String, maxWidth: CGFloat) {
        // Through `attributedText` so the paragraph is aligned and ordered by its own first strong
        // letter (plain `text` would keep `.natural`, which TextKit resolves from the app direction).
        cellLabel.attributedText = NSAttributedString(string: text, attributes: [
            .font: cellLabel.font as Any,
            .foregroundColor: cellLabel.textColor as Any
        ])
        
        if cellLabel.intrinsicContentSize.width > (self.contentView.frame.width + 50){
            containerView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -CometChatSpacing.Padding.p).isActive = true
        }else{
            trailingConstraint.isActive = false
        }
                
        layoutIfNeeded()
    }
}

