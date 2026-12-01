//
//  CometChatWhiteboardBubble.swift
 
//
//  Created by Abdullah Ansari on 16/05/22.
//

import UIKit
import CometChatSDK

public class CometChatCollaborativeBubble: UIStackView {

    /// Layout direction state (ENG-41328): a base component, so it never has its own setting.
    let kitDirection = CometChatLayoutDirectionState()

    /// Applies the component's (or the global) direction to this view and its subviews.
    public override func layoutSubviews() {
        kitApplyLayoutDirection()
        super.layoutSubviews()
    }

    // MARK: - Properties
    public lazy var topImageView: UIImageView = {
        let imageView = UIImageView().withoutAutoresizingMaskConstraints()
        imageView.pin(anchors: [.height], to: 140)
        imageView.roundViewCorners(corner: .init(cornerRadius: CometChatSpacing.Radius.r2))
        imageView.image = topImage
        return imageView
    }()
    
    // Title label
    public lazy var title: UILabel = {
        let label = UILabel().withoutAutoresizingMaskConstraints()
        // .natural follows the layout direction, so in RTL the text starts next to the icon at the start edge (ENG-41504); .left pinned it to the far end edge.
        label.textAlignment = .natural
        return label
    }()

    // Icon image view
    public lazy var icon: UIImageView = {
        let imageView = UIImageView().withoutAutoresizingMaskConstraints()
        imageView.image = collaborativeIconImage
        imageView.pin(anchors: [.width, .height], to: 32)
        return imageView
    }()

    // Subtitle label
    public lazy var subTitle: UILabel = {
        let label = UILabel().withoutAutoresizingMaskConstraints()
        // .natural follows the layout direction, so in RTL the text starts next to the icon at the start edge (ENG-41504); .left pinned it to the far end edge.
        label.textAlignment = .natural
        return label
    }()

    // Whiteboard button
    public lazy var openButton: UIButton = {
        let button = UIButton(type: .system).withoutAutoresizingMaskConstraints()
        button.pin(anchors: [.height], to: 25)
        return button
    }()
    
    // divider button
    public lazy var dividerView: UIView = {
        let view = UIView().withoutAutoresizingMaskConstraints()
        view.backgroundColor = .black.withAlphaComponent(0.4)
        view.pin(anchors: [.height], to: 0.3)
        return view
    }()
    
    // Line view
    public lazy var middleContainerView: UIView = {
        let view = UIView().withoutAutoresizingMaskConstraints()
        view.addSubview(icon)
        view.addSubview(title)
        view.addSubview(subTitle)
        
        icon.pin(anchors: [.top, .bottom], to: view)
        title.pin(anchors: [.top, .trailing], to: view)
        subTitle.pin(anchors: [.bottom, .trailing], to: view)
        NSLayoutConstraint.activate([
            icon.leadingAnchor.pin(equalTo: view.leadingAnchor, constant: CometChatSpacing.Padding.p1),
            icon.trailingAnchor.pin(equalTo: title.leadingAnchor, constant: -CometChatSpacing.Padding.p1),
            title.bottomAnchor.pin(equalTo: icon.centerYAnchor, constant: CometChatSpacing.Padding.p),
            subTitle.leadingAnchor.pin(equalTo: title.leadingAnchor),
            subTitle.topAnchor.pin(equalTo: title.bottomAnchor)
        ])
        
        return view
    }()
    
    // MARK: - Initializers
    private var customMessage: CustomMessage?
    public var style = CollaborativeBubbleStyle()
    public var onOpenButtonClicked: (() -> ())?
    public var collaborativeIconImage: UIImage? = UIImage(named: "collaborative-message-icon", in: CometChatUIKit.bundle, with: nil)?.withRenderingMode(.alwaysTemplate) {
        didSet {
            self.icon.image = collaborativeIconImage
        }
    }
    public var topImage: UIImage? = UIImage(named: "collaborative-document-image", in: CometChatUIKit.bundle, with: nil)?.withRenderingMode(.alwaysOriginal) {
        didSet {
            self.topImageView.image = topImage
        }
    }
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        buildUI()
        setupThemeObserver()
    }
    
    convenience init(frame: CGRect, message: CustomMessage) {
        self.init(frame: frame)
        self.customMessage = message
        buildUI()
    }
    
    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self, name: NSNotification.Name("CometChatThemeChanged"), object: nil)
    }
    
    private func setupThemeObserver() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleThemeChange),
            name: NSNotification.Name("CometChatThemeChanged"),
            object: nil
        )
    }
    
    @objc private func handleThemeChange() {
        // Update colors from the style's computed properties
        icon.tintColor = style.iconTint
        openButton.setTitleColor(style.buttonTextColor, for: .normal)
    }
    
    public override func willMove(toWindow newWindow: UIWindow?) {
        if newWindow != nil {
            setupStyle()
        }
    }
    
    public func buildUI() {
        withoutAutoresizingMaskConstraints()
        axis = .vertical
        distribution = .fillProportionally
        spacing = CometChatSpacing.Padding.p2
        isLayoutMarginsRelativeArrangement = true
        layoutMargins = UIEdgeInsets(
            top: CometChatSpacing.Padding.p1,
            left: CometChatSpacing.Padding.p1,
            bottom: 0,
            right: CometChatSpacing.Padding.p1
        )
        
        addArrangedSubview(topImageView)
        addArrangedSubview(middleContainerView)
        setCustomSpacing(CometChatSpacing.Padding.p3, after: middleContainerView)
        addArrangedSubview(dividerView)
        setCustomSpacing(CometChatSpacing.Padding.p1, after: dividerView)

        addArrangedSubview(openButton)
        
        openButton.addTarget(self, action: #selector(onOpenWhiteboardClick), for: .primaryActionTriggered)
    }
    
    public func setupStyle() {
        title.font = style.titleFont
        title.adjustsFontForContentSizeCategory = true
        title.textColor = style.titleColor
        subTitle.font = style.subTitleFont
        subTitle.adjustsFontForContentSizeCategory = true
        subTitle.textColor = style.subTitleColor
        icon.tintColor = style.iconTint
        openButton.tintColor = style.buttonTextColor
        openButton.titleLabel?.font = style.buttonTextFont
        dividerView.backgroundColor = style.dividerTint
    }
    
    @discardableResult
    public func set(title: String) -> Self {
        self.title.text = title
        return self
    }
    
    @discardableResult
    public func set(subTitle: String) -> Self {
        self.subTitle.text = subTitle
        return self
    }
    
    @discardableResult
    public func set(buttonText: String) -> Self {
        self.openButton.setTitle(buttonText, for: .normal)
        return self
    }
    
    @discardableResult
    public func set(onOpenButtonClicked: @escaping (() -> ())) -> Self {
        self.onOpenButtonClicked = onOpenButtonClicked
        return self
    }
    
    @objc func onOpenWhiteboardClick() {
        onOpenButtonClicked?()
    }
}
