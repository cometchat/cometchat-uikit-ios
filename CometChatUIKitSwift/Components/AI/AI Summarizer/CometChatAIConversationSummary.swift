//
//  File.swift
//  
//
//  Created by SuryanshBisen on 20/10/23.
//

import Foundation
import UIKit

open class CometChatAIConversationSummary: UIView {
    /// Layout direction state (ENG-41328); the global is captured when the object is created.
    let kitDirection = CometChatLayoutDirectionState()

    /// Keeps the layout direction pushed to views added since the last pass (ENG-41328).
    open override func layoutSubviews() {
        kitApplyLayoutDirection()
        super.layoutSubviews()
    }


    // Title Label
    public let titleLabel: UILabel = {
        let label = UILabel()
        label.text = "CONVERSATION_SUMMARY".localize()
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    // Description Label
    // The summary is AI-generated text, so it follows its own language like a text bubble
    // (ENG-57146, ENG-41306): a `MarkdownParagraphLabel` is skipped by the kit's direction push, so an
    // English summary in an RTL chat is not forced right to left, nor an Arabic one in an LTR chat.
    public let descriptionLabel: UILabel = {
        let label = MarkdownParagraphLabel()
        label.text = ""
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()
    
    // Close Button
    public let closeButton: UIButton = {
        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        return button
    }()
    
    public let errorView: UIView = {
        let view = UIView().withoutAutoresizingMaskConstraints()
        return view
    }()
    
    public let errorLabel: UILabel = {
        let label = UILabel().withoutAutoresizingMaskConstraints()
        label.text = "SOMETHING_WENT_WRONG_WITH_NEW_LINE".localize()
        label.numberOfLines = 0
        label.textAlignment = .center
        return label
    }()
    
    public var id: [String: Any]?
    public static var style = AIConversationSummaryStyle()
    public lazy var style = CometChatAIConversationSummary.style
    public var loadingView: UIView!
    public var disableLoadingState: Bool = false
    public var isLoadingViewVisible = false
    
    public var onCloseButtonTapped: (() -> ())?
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        buildUI()
    }
    
    required public init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    open override func willMove(toWindow newWindow: UIWindow?) {
        if newWindow != nil {
            setupStyle()
        }
    }
    
    open func buildUI() {
        
        loadingView = CometChatAIConversationSummaryShimmer()
        
        // Add subviews
        addSubview(titleLabel)
        addSubview(descriptionLabel)
        addSubview(closeButton)
        
        // Set up constraints
        NSLayoutConstraint.activate([
                        
            // Title label constraints
            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: CometChatSpacing.Padding.p3),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: CometChatSpacing.Padding.p4),
            titleLabel.trailingAnchor.constraint(equalTo: closeButton.leadingAnchor),
            
            // Close button constraints
            closeButton.topAnchor.constraint(equalTo: topAnchor, constant: CometChatSpacing.Padding.p3),
            closeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -CometChatSpacing.Padding.p4),
            closeButton.widthAnchor.constraint(equalToConstant: 16),
            closeButton.heightAnchor.constraint(equalToConstant: 16),
            
            // Description label constraints
            descriptionLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: CometChatSpacing.Padding.p2),
            descriptionLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: CometChatSpacing.Padding.p4),
            descriptionLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -CometChatSpacing.Padding.p4),
            descriptionLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -CometChatSpacing.Padding.p3)
        ])
                
        closeButton.addTarget(self, action: #selector(onCloseButtonClicked), for: .touchUpInside)
    }
    
    open func setupStyle(){
        self.backgroundColor = style.backgroundColor
        self.borderWith(width: style.borderWidth)
        self.borderColor(color: style.borderColor)
        self.roundViewCorners(corner: style.cornerRadius ?? .init(cornerRadius: CometChatSpacing.Radius.r2))
        self.applyCornerRadiusAndShadow(cornerRadius: style.cornerRadius?.cornerRadius ?? CometChatSpacing.Radius.r2)
        self.titleLabel.textColor = style.titleTextColor
        self.titleLabel.font = style.titleTextFont
        self.titleLabel.adjustsFontForContentSizeCategory = true
        self.descriptionLabel.textColor = style.summaryTextColor
        self.descriptionLabel.font = style.summaryTextFont
        self.descriptionLabel.adjustsFontForContentSizeCategory = true
        self.closeButton.setImage(style.cancelButtonImage, for: .normal)
        closeButton.accessibilityLabel = "a11y_close".localize()
        self.closeButton.tintColor = style.cancelButtonImageTintColor
        self.errorLabel.textColor = style.errorViewTextColor
        self.errorLabel.font = style.errorViewTextFont
        self.errorLabel.adjustsFontForContentSizeCategory = true
    }
    
    public func showLoadingView() {
        if disableLoadingState { return }
        (loadingView as? CometChatShimmerView)?.startShimmer()
        
        isLoadingViewVisible = true
        
        self.addSubview(loadingView)
        
        loadingView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: CometChatSpacing.Padding.p2).isActive = true
        loadingView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: CometChatSpacing.Padding.p2).isActive = true
        loadingView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -CometChatSpacing.Padding.p2).isActive = true
        loadingView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -CometChatSpacing.Padding.p3).isActive = true
        loadingView.roundViewCorners(corner: style.cornerRadius ?? .init(cornerRadius: CometChatSpacing.Radius.r2))
        loadingView.heightAnchor.constraint(equalToConstant: 160).isActive = true
        
    }

    public func hideLoadingView() {
        (loadingView as? CometChatShimmerView)?.stopShimmer()
        
        isLoadingViewVisible = false
        
        loadingView.removeFromSuperview()
    }
    
    @objc func onCloseButtonClicked() {
        onCloseButtonTapped?()
    }
    
    @discardableResult
    public func set(summary: String) -> Self {
        // Through `attributedText` so each paragraph is aligned and ordered by its own first strong
        // letter (plain `text` would keep `.natural`, which TextKit resolves from the app direction).
        descriptionLabel.attributedText = NSAttributedString(string: summary, attributes: [
            .font: descriptionLabel.font as Any,
            .foregroundColor: descriptionLabel.textColor as Any
        ])
        return self
    }
    
    @discardableResult
    public func set(id: [String: Any]?) -> Self {
        self.id = id
        return self
    }
    
    @discardableResult
    public func set(title: String) -> Self {
        self.titleLabel.text = title
        return self
    }
    
    @discardableResult
    @objc public func show(error: Bool) -> Self {
        if error{
            addSubview(errorView)
            errorView.addSubview(errorLabel)
            NSLayoutConstraint.activate([
                errorView.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: CometChatSpacing.Padding.p2),
                errorView.leadingAnchor.constraint(equalTo: self.leadingAnchor),
                errorView.trailingAnchor.constraint(equalTo: self.trailingAnchor),
                errorView.bottomAnchor.constraint(equalTo: self.bottomAnchor),
                
                errorLabel.centerXAnchor.constraint(equalTo: errorView.centerXAnchor),
                errorLabel.centerYAnchor.constraint(equalTo: errorView.centerYAnchor),
                errorLabel.leadingAnchor.constraint(equalTo: errorView.leadingAnchor, constant: CometChatSpacing.Padding.p6),
                errorLabel.trailingAnchor.constraint(equalTo: errorView.trailingAnchor, constant: -CometChatSpacing.Padding.p6),
                errorLabel.topAnchor.constraint(equalTo: errorView.topAnchor, constant: CometChatSpacing.Padding.p2),
                errorLabel.bottomAnchor.constraint(equalTo: errorView.bottomAnchor, constant: -CometChatSpacing.Padding.p2),
                errorLabel.heightAnchor.constraint(equalToConstant: 162)
            ])
        }else{
            errorView.removeFromSuperview()
        }
        return self
    }
    
    @discardableResult
    public func set(configuration: AIConversationSummaryConfiguration?) -> Self {
        
        if let configuration = configuration {
            
            if let title = configuration.title {
                self.set(title: title)
            }
        }
        return self
    }
}
