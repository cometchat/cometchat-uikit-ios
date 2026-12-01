//
//  EmptyTableViewCell.swift
//  CometChatUIKitSwift
//
//  Created by SuryanshBisen on 30/11/23.
//

import UIKit

class EmptyTableViewCell: UITableViewCell {
    /// Layout direction state (ENG-41328); the cell takes the direction of the component it sits in.
    let kitDirection = CometChatLayoutDirectionState()

    override func layoutSubviews() {
        super.layoutSubviews()
        // Rows are created on dequeue and scrolled in without a parent layout pass.
        kitApplyLayoutDirection()
    }


    @IBOutlet weak var baseContainerView: UIStackView!
    
    static let identifier = "EmptyTableViewCell"
    
    override func awakeFromNib() {
        super.awakeFromNib()
        // Initialization code
        
        baseContainerView.backgroundColor = .clear
    }

    override func setSelected(_ selected: Bool, animated: Bool) {
        super.setSelected(selected, animated: animated)

        // Configure the view for the selected state
    }
    
    override func prepareForReuse() {
        self.baseContainerView.subviews.forEach({ $0.removeFromSuperview() })
    }
    
    @discardableResult
    public func set(customView: UIView) -> Self {
        baseContainerView.addArrangedSubview(customView)
        return self
    }
}
