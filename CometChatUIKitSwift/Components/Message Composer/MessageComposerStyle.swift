//
//  MessageComposerStyle.swift
//  
//
//  Created by Abdullah Ansari on 07/09/22.
//

import UIKit

public struct MessageComposerStyle {
    
    public var placeHolderTextFont: UIFont = CometChatTypography.Body.regular
    public var placeHolderTextColor: UIColor = CometChatTheme.textColorTertiary
    public var textFiledColor: UIColor = CometChatTheme.textColorPrimary
    public var textFiledFont: UIFont = CometChatTypography.Body.regular
    
    public var backgroundColor: UIColor = UIColor.dynamicColor(
        lightModeColor: CometChatTheme.backgroundColor03.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)),
        darkModeColor: CometChatTheme.backgroundColor02.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
    )
    public var cornerRadius: CometChatCornerStyle?
    public var borderWidth: CGFloat = 0
    public var borderColor: UIColor = .clear
    // Flagged to flip for right to left in code (not in the asset catalog, whose "Mirrors" follows the app's trait collection, not the kit's direction), so the arrow follows the kit's resolved direction exactly once.
    public var sendButtonImage: UIImage = UIImage(named: "custom-send", in: CometChatUIKit.bundle, with: nil)?.withRenderingMode(.alwaysTemplate).imageFlippedForRightToLeftLayoutDirection() ?? UIImage()
    public var sendButtonImageTint: UIColor = CometChatTheme.white
    
    private var _activeSendButtonImageBackgroundColor: UIColor?
    public var activeSendButtonImageBackgroundColor: UIColor {
        get { return _activeSendButtonImageBackgroundColor ?? CometChatTheme.primaryColor }
        set { _activeSendButtonImageBackgroundColor = newValue }
    }
    
    public var inactiveSendButtonImageBackgroundColor: UIColor = CometChatTheme.neutralColor300
    
    public var composeBoxBackgroundColor: UIColor = CometChatTheme.backgroundColor01
    public var composeBoxBorderColor: UIColor = CometChatTheme.borderColorDefault
    public var composeBoxBorderWidth: CGFloat = 1
    public var composerBoxCornerRadius: CometChatCornerStyle = .init(cornerRadius: CometChatSpacing.Radius.r2)
    public var composerSeparatorColor: UIColor = CometChatTheme.borderColorLight
    
    public var attachmentImage: UIImage = UIImage(systemName: "plus.circle")?.withRenderingMode(.alwaysTemplate) ?? UIImage()
    public var attachmentImageTint: UIColor = CometChatTheme.iconColorSecondary
    
    public var voiceRecordingImage: UIImage = UIImage(systemName: "mic")?.withRenderingMode(.alwaysTemplate) ?? UIImage()
    public var voiceRecordingImageTint: UIColor = CometChatTheme.iconColorSecondary
    
    public var aiImage: UIImage = UIImage(named: "ai-image", in: CometChatUIKit.bundle, with: nil)?.withRenderingMode(.alwaysTemplate) ?? UIImage()
    public var aiImageTint: UIColor = CometChatTheme.iconColorSecondary
    
    public var stickerImage: UIImage = UIImage(named: "sticker-image", in: CometChatUIKit.bundle, with: nil)?.withRenderingMode(.alwaysTemplate) ?? UIImage()
    public var stickerTint: UIColor = CometChatTheme.iconColorSecondary
    
    public var editPreviewTitleTextFont: UIFont = CometChatTypography.Body.regular
    /// Font for runs of the edit-preview subtitle that carry no font of their own (plain
    /// text around mentions). Defaults to the 17pt system font the label drew before this
    /// was wired, so the default look is unchanged.
    public var editPreviewMessageTextFont: UIFont = UIFont.systemFont(ofSize: 17)
    public var editPreviewTitleTextColor: UIColor = CometChatTheme.textColorPrimary
    /// Colour for runs of the edit-preview subtitle that carry no colour of their own.
    /// Defaults to `.label`, the colour the label drew before this was wired.
    public var editPreviewMessageTextColor: UIColor = .label
    public var editPreviewBackgroundColor: UIColor = CometChatTheme.backgroundColor03
    public var editPreviewCornerRadius: CometChatCornerStyle = .init(cornerRadius: CometChatSpacing.Radius.r1)
    
    private var _editPreviewBorderColor: UIColor?
    public var editPreviewBorderColor: UIColor {
        get { return _editPreviewBorderColor ?? CometChatTheme.borderColorHighlight }
        set { _editPreviewBorderColor = newValue }
    }
    
    public var editPreviewBorderWidth: CGFloat = 0
    public var editPreviewCloseIcon: UIImage = UIImage(systemName: "xmark")?.withRenderingMode(.alwaysTemplate) ?? UIImage()
    
    private var _editPreviewCloseIconTint: UIColor?
    public var editPreviewCloseIconTint: UIColor {
        get { return _editPreviewCloseIconTint ?? CometChatTheme.iconColorHighlight }
        set { _editPreviewCloseIconTint = newValue }
    }
    
    public var infoIcon: UIImage = UIImage(systemName: "info.circle")?.withRenderingMode(.alwaysTemplate) ?? UIImage()
    public var infoIconTint: UIColor = CometChatTheme.errorColor
    public var infoTextColor: UIColor = CometChatTheme.errorColor
    public var infoTextFont: UIFont = CometChatTypography.Caption1.regular
    public var infoSeparatorColor: UIColor = CometChatTheme.borderColorLight
    public var infoBackgroundColor: UIColor = CometChatTheme.backgroundColor02
    public var infoCornerRadius: CometChatCornerStyle = .init(cornerRadius: 0)
    public var infoBorderColor: UIColor = .clear
    public var infoBorderWidth: CGFloat = 0
    
    public var agenticSendButtonImage: UIImage = UIImage(systemName: "arrow.up")?.withRenderingMode(.alwaysTemplate) ?? UIImage()
    public var agenticSendButtonImageTint: UIColor = CometChatTheme.neutralColor50
    public var agenticActiveSendButtonImageBackgroundColor: UIColor = CometChatTheme.neutralColor900
    public var agenticInactiveSendButtonImageBackgroundColor: UIColor = CometChatTheme.neutralColor300

    public init() { }
    
}
