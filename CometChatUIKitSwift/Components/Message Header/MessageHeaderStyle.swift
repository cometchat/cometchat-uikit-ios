//
//  MessageHeaderStyle.swift
//
//
//  Created by Abdullah Ansari on 25/08/22.
//

import UIKit

public struct MessageHeaderStyle {
    
    public var titleTextColor = CometChatTheme.textColorPrimary
    public var titleTextFont = CometChatTypography.Heading4.bold
    public var subtitleTextColor = CometChatTheme.textColorSecondary
    public var subtitleTextFont:UIFont = CometChatTypography.Caption1.regular
    public var backButtonImageTintColor = CometChatTheme.iconColorPrimary
    public var privateGroupBadgeImageTintColor : UIColor = CometChatTheme.backgroundColor01
    public var passwordProtectedGroupBadgeImageTintColor : UIColor = CometChatTheme.backgroundColor01
    public var passwordGroupImageBackgroundColor: UIColor = CometChatTheme.warningColor
    public var privateGroupImageBackgroundColor: UIColor = CometChatTheme.successColor
    /// Not applied: public groups show no badge on the header avatar, so there is nothing to fill. Kept for source compatibility.
    public var groupImageBackgroundColor : UIColor = .clear
    /// Not applied: the header avatar reads `CometChatMessageHeader.avatarStyle` (or the instance `avatarStyle`) instead. Kept for source compatibility.
    public var avatarStyle : AvatarStyle = CometChatAvatar.style
    public var backgroundColor: UIColor = CometChatTheme.backgroundColor01
    public var cornerRadius: CometChatCornerStyle? = nil
    public var borderWidth: CGFloat = 0
    public var borderColor: UIColor = .clear
    public var backButtonIcon = UIImage(systemName: "chevron.left")?.withRenderingMode(.alwaysTemplate).imageFlippedForRightToLeftLayoutDirection()
    public var privateGroupIcon = UIImage(systemName: "shield.fill")?.withRenderingMode(.alwaysTemplate)
    public var protectedGroupIcon = UIImage(systemName: "lock.fill")?.withRenderingMode(.alwaysTemplate)
    public var backgroundImage: UIImage?

    public var menuIcon: UIImage = UIImage(systemName: "ellipsis") ?? UIImage()
    public var menuIconTintColor: UIColor = CometChatTheme.iconColorPrimary
    
    public var newChatButtonImageTintColor: UIColor? = CometChatTheme.iconColorPrimary
    public var chatHistoryButtonImageTintColor: UIColor? = CometChatTheme.iconColorPrimary
    public var newChatButtonImage = UIImage(named: "newChatIcon", in: CometChatUIKit.bundle, compatibleWith: nil)?.withRenderingMode(.alwaysOriginal) ?? UIImage()
    public var chatHistoryButtonImage = UIImage(named: "chatHistoryIcon", in: CometChatUIKit.bundle, compatibleWith: nil)?.withRenderingMode(.alwaysOriginal) ?? UIImage()
  
    public init() {}
}
