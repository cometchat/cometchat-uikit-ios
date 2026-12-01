//
//  CustomTextFiled.swift
//  CometChatUIKit
//
//  Created by Suryansh on 25/12/24.
//

import UIKit
import CometChatUIKitSwift

class CustomTextFiled: UIStackView {
    
    lazy var label: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = "LOGIN_UID".masterLocalized()
        label.textColor = CometChatTheme.textColorPrimary
        label.font = CometChatTypography.Body.regular
        // At least 100pt so the field lines up, wider when the language needs it: a fixed
        // width cut the Arabic "معرّف المستخدم" off.
        label.widthAnchor.constraint(greaterThanOrEqualToConstant: 100).isActive = true
        label.setContentHuggingPriority(.required, for: .horizontal)
        label.setContentCompressionResistancePriority(.required, for: .horizontal)
        return label
    }()
    
    lazy var textField: UITextField = {
        let textField = UITextField()
        textField.translatesAutoresizingMaskIntoConstraints = false
        textField.placeholder = "ENTER_UID".localize()
        textField.font = CometChatTypography.Body.regular
        textField.textColor = CometChatTheme.textColorPrimary.withAlphaComponent(0.4)
        return textField
    }()
    
    init(leadingText: String, placeholderText: String) {
        super.init(frame: .infinite)
        
        label.text = leadingText
        textField.placeholder = placeholderText
        buildUI()
    }
    
    func buildUI() {
        self.spacing = 0
        self.axis = .horizontal
        self.distribution = .fill
        self.heightAnchor.constraint(equalToConstant: 44).isActive = true
        
        let bottomBorderView = UIView()
        bottomBorderView.translatesAutoresizingMaskIntoConstraints = false
        bottomBorderView.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
        bottomBorderView.backgroundColor = CometChatTheme.textColorPrimary.withAlphaComponent(0.4)
        self.addSubview(bottomBorderView)
        NSLayoutConstraint.activate([
            self.bottomAnchor.constraint(equalTo: bottomBorderView.bottomAnchor),
            self.leadingAnchor.constraint(equalTo: bottomBorderView.leadingAnchor),
            self.trailingAnchor.constraint(equalTo: bottomBorderView.trailingAnchor)
        ])
        
        self.addArrangedSubview(label)
        self.addArrangedSubview(textField)

    }
    
    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
}
