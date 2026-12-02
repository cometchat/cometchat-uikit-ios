import UIKit
import CometChatCore

/// The row, as a real `UITableViewCell`.
///
/// `open` and reuse-identified so an integrator can subclass it, override
/// `configure(with:style:)`, or register their own cell entirely — the things a
/// UIKit developer expects and a hosted SwiftUI row cannot offer.
@objc(CometChatConversationListItem)
open class CometChatConversationListItem: UITableViewCell {

    @objc public static let reuseIdentifier = "CometChatConversationListItem"

    // MARK: - Subviews (open so subclasses can restyle or reposition)

    /// Initials, shown until (or unless) an image loads.
    public let avatarView = UILabel()
    /// The avatar image, layered over the initials.
    public let avatarImageView = UIImageView()

    /// Custom views from `set(leadingView:)` etc. Held so they can be removed on
    /// reuse — a cell keeps its subviews, so a custom view left in place would
    /// appear on whichever conversation recycles into this cell.
    private var slotViews: [UIView] = []

    /// Cancelled on reuse. Without this a fast scroll lands a late download on a
    /// recycled cell and the wrong face appears next to the wrong name — the
    /// classic table-view bug, and invisible until someone scrolls quickly.
    private var imageTask: Task<Void, Never>?
    public let titleLabel = UILabel()
    public let subtitleLabel = UILabel()
    public let dateLabel = UILabel()
    /// Padded 7 × 3 in a capsule, as the SwiftUI toolkit's `CometChatBadgeCount`.
    public let badgeLabel: UILabel = UnreadBadgeLabel()
    public let receiptView = UIImageView()
    /// The avatar's badge: the presence dot, or a group-type disc with its glyph. One slot for
    /// both, as Android has it (CLI:100–118) and v5 draws it (V5:445–470) — the cell used to
    /// draw neither, which is what made `hideUserStatus` and `hideGroupType` no-ops (G18).
    public let statusIndicatorView = UIView()
    public let statusIndicatorImageView = UIImageView()
    /// The type glyph in front of the preview text (KSR's `messageTypeImage`).
    public let messageTypeImageView = UIImageView()
    /// The bold `"<name>: "` a group message carries (KLI:264–271).
    public let senderPrefixLabel = UILabel()
    /// Replaces the preview line while someone is typing (KLI:996–1015).
    public let typingLabel = UILabel()
    /// Leading the date, as v5 places it (V5U:47–68). The SwiftUI row puts it before the
    /// badge instead, which is where Compose puts it — each toolkit follows its own reference.
    public let pinImageView = UIImageView()
    /// v5's selection images, in place of the system checkmark accessory the cell used to set
    /// (`accessoryType = .checkmark`).
    public let selectionImageView = UIImageView()

    /// Receipt, bold prefix, glyph, text — the Kotlin View toolkit's order, which Compose
    /// matches and says so (KVH/KSR; CLI:244–283). The receipt used to sit in the trailing
    /// column, where neither reference puts it (G8).
    lazy var subtitleStack: UIStackView = {
        let s = UIStackView(arrangedSubviews: [receiptView, senderPrefixLabel,
                                               messageTypeImageView, subtitleLabel])
        s.axis = .horizontal; s.spacing = 4; s.alignment = .center
        return s
    }()

    lazy var textStack: UIStackView = {
        let s = UIStackView(arrangedSubviews: [titleLabel, subtitleStack, typingLabel])
        s.axis = .vertical; s.spacing = 2; s.alignment = .leading
        return s
    }()

    /// The pin glyph leads the date, v5's tail view (V5U:47–68).
    lazy var dateRow: UIStackView = {
        let s = UIStackView(arrangedSubviews: [pinImageView, dateLabel])
        s.axis = .horizontal; s.spacing = 4; s.alignment = .center
        return s
    }()

    /// The badge 8 pt under the date, v5's tail (`s2`, V5U:43–45) — the SwiftUI row's too.
    lazy var trailingStack: UIStackView = {
        let s = UIStackView(arrangedSubviews: [dateRow, badgeLabel])
        s.axis = .vertical; s.spacing = 8; s.alignment = .trailing
        return s
    }()

    /// v5's 12 pt pin square, scaled with the text size — the SwiftUI row's
    /// `@ScaledMetric(relativeTo: .caption2)` over the same 12, so the two draw one glyph.
    static func pinSize(_ traits: UITraitCollection) -> CGFloat {
        UIFontMetrics(forTextStyle: .caption2).scaledValue(for: 12, compatibleWith: traits)
    }

    private var pinWidth: NSLayoutConstraint?
    private var pinHeight: NSLayoutConstraint?

    public override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupViews()
    }

    /// Storyboard/XIB support — a UIKit toolkit that cannot be used from a nib is
    /// not a UIKit toolkit.
    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupViews()
    }

    /// Override point: change the layout without reimplementing the cell.
    open func setupViews() {
        selectionStyle = .default
        // The list's background shows through, as on every other list (v5's `CometChatListItem`
        // clears its cell; `ListItemStyle.listItemBackground` defaults to clear).
        backgroundColor = .clear

        avatarView.textAlignment = .center
        avatarView.layer.cornerRadius = 24
        avatarView.clipsToBounds = true
        // The disc is fixed and the font follows Dynamic Type: shrink rather than "…".
        avatarView.adjustsFontSizeToFitWidth = true
        avatarView.minimumScaleFactor = 0.3
        avatarView.translatesAutoresizingMaskIntoConstraints = false

        // Dynamic Type without the caller opting in.
        [titleLabel, subtitleLabel, dateLabel, badgeLabel, senderPrefixLabel, typingLabel].forEach {
            $0.adjustsFontForContentSizeCategory = true
        }
        subtitleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.lineBreakMode = .byTruncatingTail

        badgeLabel.textAlignment = .center
        badgeLabel.clipsToBounds = true

        for glyph in [receiptView, messageTypeImageView, pinImageView, selectionImageView,
                      statusIndicatorImageView] {
            glyph.contentMode = .scaleAspectFit
            glyph.setContentHuggingPriority(.required, for: .horizontal)
            glyph.setContentCompressionResistancePriority(.required, for: .horizontal)
            glyph.isHidden = true
        }
        // The prefix keeps its full width and the preview truncates — the name is the part
        // that makes the line make sense.
        senderPrefixLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        senderPrefixLabel.isHidden = true
        typingLabel.isHidden = true
        typingLabel.lineBreakMode = .byTruncatingTail

        statusIndicatorView.isHidden = true
        statusIndicatorView.clipsToBounds = true
        statusIndicatorView.translatesAutoresizingMaskIntoConstraints = false
        statusIndicatorImageView.translatesAutoresizingMaskIntoConstraints = false
        statusIndicatorView.addSubview(statusIndicatorImageView)

        selectionImageView.translatesAutoresizingMaskIntoConstraints = false

        // A long title was compressing the date to "12…". The trailing column is
        // fixed information; the title is the part that should truncate.
        dateLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        badgeLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        subtitleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        textStack.translatesAutoresizingMaskIntoConstraints = false
        trailingStack.translatesAutoresizingMaskIntoConstraints = false

        avatarImageView.translatesAutoresizingMaskIntoConstraints = false
        avatarImageView.contentMode = .scaleAspectFill
        avatarImageView.clipsToBounds = true
        avatarImageView.layer.cornerRadius = 24
        avatarImageView.isHidden = true

        contentView.addSubview(selectionImageView)
        contentView.addSubview(avatarView)
        contentView.addSubview(avatarImageView)
        contentView.addSubview(statusIndicatorView)
        contentView.addSubview(textStack)
        contentView.addSubview(trailingStack)

        // The avatar's leading edge moves when a selection image is shown, so the row lays out
        // the same way v5's does: image, avatar, text, tail.
        avatarLeading = avatarView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor,
                                                            constant: 16)

        NSLayoutConstraint.activate([
            selectionImageView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            selectionImageView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            selectionImageView.widthAnchor.constraint(equalToConstant: Metrics.selectionImage),
            selectionImageView.heightAnchor.constraint(equalToConstant: Metrics.selectionImage),

            statusIndicatorView.trailingAnchor.constraint(equalTo: avatarView.trailingAnchor),
            statusIndicatorView.bottomAnchor.constraint(equalTo: avatarView.bottomAnchor),
            statusIndicatorView.widthAnchor.constraint(equalToConstant: Metrics.statusIndicator),
            statusIndicatorView.heightAnchor.constraint(equalToConstant: Metrics.statusIndicator),
            statusIndicatorImageView.centerXAnchor.constraint(equalTo: statusIndicatorView.centerXAnchor),
            statusIndicatorImageView.centerYAnchor.constraint(equalTo: statusIndicatorView.centerYAnchor),
            statusIndicatorImageView.widthAnchor.constraint(
                equalToConstant: Metrics.statusIndicator * 0.6),
            statusIndicatorImageView.heightAnchor.constraint(
                equalToConstant: Metrics.statusIndicator * 0.6),

            // v5's receipt box: 16 × 16 (`CometChatReceipt.swift:37`), aspect-fit.
            receiptView.widthAnchor.constraint(equalToConstant: Metrics.glyph),
            receiptView.heightAnchor.constraint(equalToConstant: Metrics.glyph),

            avatarView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            avatarView.widthAnchor.constraint(equalToConstant: 48),
            avatarView.heightAnchor.constraint(equalToConstant: 48),

            avatarImageView.leadingAnchor.constraint(equalTo: avatarView.leadingAnchor),
            avatarImageView.trailingAnchor.constraint(equalTo: avatarView.trailingAnchor),
            avatarImageView.topAnchor.constraint(equalTo: avatarView.topAnchor),
            avatarImageView.bottomAnchor.constraint(equalTo: avatarView.bottomAnchor),

            textStack.leadingAnchor.constraint(equalTo: avatarView.trailingAnchor, constant: 12),
            textStack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            textStack.topAnchor.constraint(greaterThanOrEqualTo: contentView.topAnchor, constant: 12),

            trailingStack.leadingAnchor.constraint(greaterThanOrEqualTo: textStack.trailingAnchor, constant: 8),
            trailingStack.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            trailingStack.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),

            contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: 72),
        ])
        avatarLeading?.isActive = true
        statusIndicatorView.layer.cornerRadius = Metrics.statusIndicator / 2
        statusIndicatorView.layer.borderWidth = Metrics.statusIndicatorBorder
    }

    /// The avatar's leading constraint, re-set when the selection image appears.
    private var avatarLeading: NSLayoutConstraint?

    enum Metrics {
        /// v5's badge: 12 pt with a 2-pt ring the colour of the row behind it.
        static let statusIndicator: CGFloat = 12
        static let statusIndicatorBorder: CGFloat = 2
        static let selectionImage: CGFloat = 24
        static let glyph: CGFloat = 16
        static let avatarLeadingWithSelection: CGFloat = 16 + selectionImage + 12
    }

    // MARK: - Configuration

    /// **The override point**: the whole row, and the one method the controller calls. Subclass
    /// and override it to change what a row shows without touching the table view or the data
    /// source; call `super` to keep the built-in row.
    ///
    /// There is exactly one: a shorter overload used to sit beside it as "the primary override
    /// point", and the controller never called it — a subclass that overrode it was silently
    /// ignored. The flags default to off, so a call can still leave them out.
    ///
    /// - Parameters:
    ///   - hideUserStatus: Android treats it as "offline" rather than as a separate path
    ///     (CLI:134–137), which is why one rule answers both flags.
    ///   - hideGroupType: likewise, read as "a public group".
    open func configure(with conversation: ChatConversation,
                        style: ConversationsStyle,
                        theme: CometChatUIKitTheme,
                        hideReceipts: Bool,
                        hideUserStatus: Bool = false,
                        hideGroupType: Bool = false,
                        selectionMode: SelectionMode = .disabled,
                        isSelected: Bool = false,
                        dateTimeFormatter: ((Date) -> String)?) {
        resetSlots()
        titleLabel.text = conversation.title
        titleLabel.textColor = style.itemTitleColor ?? theme.textPrimary
        titleLabel.font = style.itemTitleFont ?? theme.heading4Medium

        // The preview, split the way both references draw it: the prefix is its own bold run
        // and the glyph sits between it and the text (KVH/KSR).
        let preview = conversation.lastMessage
        subtitleLabel.textColor = style.itemSubtitleColor ?? theme.textSecondary
        subtitleLabel.font = style.itemSubtitleFont ?? theme.caption1Regular
        subtitleLabel.attributedText = Self.subtitleAttributedText(
            preview?.formattedText ?? AttributedString(), font: subtitleLabel.font,
            color: subtitleLabel.textColor, style: style, theme: theme)

        let prefix = preview?.senderPrefix ?? ""
        senderPrefixLabel.isHidden = prefix.isEmpty
        senderPrefixLabel.text = prefix.isEmpty ? nil : CometChatStrings.senderPrefix(prefix)
        senderPrefixLabel.textColor = subtitleLabel.textColor
        let subtitleFont = style.itemSubtitleFont ?? theme.caption1Regular
        senderPrefixLabel.font = UIFont(
            descriptor: subtitleFont.fontDescriptor.withSymbolicTraits(.traitBold)
                ?? subtitleFont.fontDescriptor,
            size: subtitleFont.pointSize)

        if let glyph = preview?.messageType {
            messageTypeImageView.isHidden = false
            messageTypeImageView.image = UIImage(systemName: glyph.symbolName)
            messageTypeImageView.tintColor = style.messageTypeImageTint ?? theme.iconTintSecondary
        } else {
            messageTypeImageView.isHidden = true
            messageTypeImageView.image = nil
        }

        // Typing replaces the whole preview line, as it does on both Android toolkits.
        let typing = conversation.typing
        typingLabel.isHidden = typing == nil
        subtitleStack.isHidden = typing != nil
        if let typing {
            let isGroup: Bool = { if case .group = conversation.kind { return true }; return false }()
            typingLabel.text = CometChatStrings.conversationTypingText(users: typing.users,
                                                                       isGroup: isGroup)
            typingLabel.textColor = style.typingIndicatorTextColor ?? theme.primary
            typingLabel.font = style.typingIndicatorTextFont ?? theme.caption1Regular
        }

        avatarView.text = Self.initials(for: conversation.title)
        avatarView.backgroundColor = style.avatarBackgroundColor ?? theme.avatarFallbackBackground
        avatarView.textColor = style.avatarTextColor ?? theme.avatarFallbackText
        // v5 `CometChatConversations.avatarStyle` (`AvatarStyle.textFont`); Android heading2Bold.
        avatarView.font = style.avatarTextFont ?? theme.heading2Bold

        dateLabel.text = dateTimeFormatter?(conversation.updatedAt)
            ?? RelativeDateFormatter.string(for: conversation.updatedAt)
        dateLabel.textColor = style.dateColor ?? theme.textSecondary
        dateLabel.font = style.dateFont ?? theme.caption2Regular

        let unread = conversation.unreadCount
        badgeLabel.isHidden = unread == 0
        // The Kotlin View toolkit's threshold (CometChatBadgeCount.kt:242–255): 999 and above
        // read as the localised cap. v6 capped at 99 (android-bugs C23).
        badgeLabel.text = unread < 999 ? "\(unread)" : CometChatStrings.unreadMessageCountMax
        badgeLabel.backgroundColor = style.badgeBackgroundColor ?? theme.primary
        // v5's `buttonIconColor`, white in both modes — `textWhite` is dark in dark (spec 21.1).
        badgeLabel.textColor = style.badgeTextColor ?? theme.primaryButtonIconTint
        badgeLabel.font = theme.caption2Bold

        // Android's rule, from Core so the two toolkits cannot disagree: the unread count has
        // no say in it (G8, android-bugs C6).
        let receipt = conversation.receipt
        receiptView.isHidden = !RowRules.showsReceipt(receipt: receipt,
                                                      unreadCount: conversation.unreadCount,
                                                      hideReceipts: hideReceipts)
        if let receipt, !receiptView.isHidden {
            receiptView.image = Self.receiptImage(receipt, style: style)
            receiptView.tintColor = Self.receiptTint(receipt, style: style, theme: theme)
        } else {
            receiptView.image = nil
        }

        pinImageView.isHidden = !conversation.isPinned
        // No alignment insets: a symbol's would make Auto Layout size the inset rect.
        pinImageView.image = UIImage(systemName: "pin.fill")?.withAlignmentRectInsets(.zero)
        let pinSide = Self.pinSize(traitCollection)
        if pinWidth == nil {
            pinWidth = pinImageView.widthAnchor.constraint(equalToConstant: pinSide)
            pinHeight = pinImageView.heightAnchor.constraint(equalToConstant: pinSide)
            NSLayoutConstraint.activate([pinWidth!, pinHeight!])
        }
        pinWidth?.constant = pinSide
        pinHeight?.constant = pinSide
        pinImageView.tintColor = style.pinIconTint ?? style.dateColor ?? theme.textSecondary

        applyStatusIndicator(conversation, style: style, theme: theme,
                             hideUserStatus: hideUserStatus, hideGroupType: hideGroupType)
        applySelection(selectionMode: selectionMode, isSelected: isSelected,
                       style: style, theme: theme)
        contentView.backgroundColor = selectionMode != .disabled && isSelected
            ? (style.listItemSelectedBackground ?? theme.background4)               // v5 ListItem :243
            : (style.listItemBackground ?? .clear)

        accessibilityLabel = Self.accessibilityLabel(for: conversation,
                                                     selectionMode: selectionMode,
                                                     isSelected: isSelected)

        loadAvatar(conversation.avatarURL)
    }

    /// The avatar's badge. One slot, four outcomes — Android's `StatusIndicator`.
    private func applyStatusIndicator(_ conversation: ChatConversation,
                                      style: ConversationsStyle,
                                      theme: CometChatUIKitTheme,
                                      hideUserStatus: Bool,
                                      hideGroupType: Bool) {
        let kind = RowRules.statusIndicator(for: conversation, hideUserStatus: hideUserStatus,
                                            hideGroupType: hideGroupType)
        statusIndicatorView.layer.borderColor =
            (style.statusIndicatorBorderColor ?? theme.background1).cgColor
        switch kind {
        case .none:
            statusIndicatorView.isHidden = true
            statusIndicatorImageView.isHidden = true
        case .online:
            statusIndicatorView.isHidden = false
            statusIndicatorView.backgroundColor = style.onlineStatusColor ?? theme.success
            statusIndicatorImageView.isHidden = true
        case .privateGroup:
            statusIndicatorView.isHidden = false
            statusIndicatorView.backgroundColor =
                style.privateGroupImageBackgroundColor ?? theme.success
            statusIndicatorImageView.isHidden = false
            // v5's glyphs (V5:39–40).
            statusIndicatorImageView.image = style.privateGroupIcon
                ?? UIImage(systemName: "shield.fill")
            statusIndicatorImageView.tintColor = style.privateGroupImageTintColor ?? theme.white
        case .protectedGroup:
            statusIndicatorView.isHidden = false
            statusIndicatorView.backgroundColor =
                style.passwordGroupImageBackgroundColor ?? theme.warning
            statusIndicatorImageView.isHidden = false
            statusIndicatorImageView.image = style.protectedGroupIcon
                ?? UIImage(systemName: "lock.fill")
            statusIndicatorImageView.tintColor = style.passwordGroupImageTintColor ?? theme.white
        }
    }

    /// v5's selection images, in place of the system checkmark the cell used to set — which
    /// could not be restyled and did not match either reference (G18).
    private func applySelection(selectionMode: SelectionMode, isSelected: Bool,
                                style: ConversationsStyle,
                                theme: CometChatUIKitTheme) {
        guard selectionMode != .disabled else {
            selectionImageView.isHidden = true
            avatarLeading?.constant = 16
            accessoryType = .none
            return
        }
        selectionImageView.isHidden = false
        selectionImageView.image = isSelected
            ? (style.listItemSelectedImage ?? UIImage(systemName: "checkmark.circle.fill"))
            : (style.listItemDeSelectedImage ?? UIImage(systemName: "circle"))
        selectionImageView.tintColor = style.listItemSelectionTint
            ?? (isSelected ? theme.primary : theme.strokeDark)
        avatarLeading?.constant = Metrics.avatarLeadingWithSelection
        // The image IS the affordance; a second one on the trailing edge would be two.
        accessoryType = .none
    }

    /// v5's receipt art (`CometChatReceipt.swift:47-69`), from Core — the image the message list
    /// and the SwiftUI row draw (`ReceiptState.art`). The error mark keeps its own red, as v5
    /// draws it `.alwaysOriginal`, unless the style sets `receiptFailedTint`.
    static func receiptImage(_ receipt: ReceiptState,
                             style: ConversationsStyle) -> UIImage {
        let image = receipt.art.uiImage
        guard receipt == .failed, style.receiptFailedTint != nil else { return image }
        return image.withRenderingMode(.alwaysTemplate)
    }

    /// v5's `ReceiptStyle` tints (`ReceiptStyle.swift:18-22`; `CometChatConversations.swift:18-24`).
    static func receiptTint(_ receipt: ReceiptState,
                            style: ConversationsStyle,
                            theme: CometChatUIKitTheme) -> UIColor {
        switch receipt {
        case .sending, .sent: return style.receiptSentTint ?? theme.iconTintSecondary
        case .delivered:      return style.receiptDeliveredTint ?? theme.iconTintSecondary
        case .read:           return style.receiptReadTint ?? theme.messageRead
        case .failed:         return style.receiptFailedTint ?? theme.error
        }
    }

    /// The same clauses the SwiftUI row speaks, in the same order (CLI:560–575).
    static func accessibilityLabel(for c: ChatConversation,
                                   selectionMode: SelectionMode,
                                   isSelected: Bool) -> String {
        var parts = [c.title]
        if c.isPinned { parts.append(CometChatStrings.pinned) }
        if let typing = c.typing {
            let isGroup: Bool = { if case .group = c.kind { return true }; return false }()
            parts.append(CometChatStrings.conversationTypingText(users: typing.users,
                                                                 isGroup: isGroup))
        } else if let m = c.lastMessage {
            parts.append(subtitleText(for: c).isEmpty ? m.text : subtitleText(for: c))
        }
        if c.unreadCount > 0 { parts.append(CometChatStrings.unreadMessages(c.unreadCount)) }
        let label = parts.joined(separator: ". ")
        guard selectionMode != .disabled else { return label }
        return CometChatStrings.a11yItemWithState(
            label, isSelected ? CometChatStrings.selectedState : CometChatStrings.notSelectedState)
    }

    /// Swaps integrator-supplied views into individual regions of the row.
    ///
    /// v5's `set(leadingView:)` / `titleView` / `subtitleView` / `trailView`. Each
    /// replaces **one** region and leaves the rest intact — the difference from
    /// `listItemView`, which replaces the whole row. Called after
    /// `configure(with:)`, which fills the defaults this then hides.
    open func applySlots(leading: UIView? = nil, title: UIView? = nil,
                         subtitle: UIView? = nil, trailing: UIView? = nil) {
        if let leading {
            avatarView.isHidden = true
            avatarImageView.isHidden = true
            pin(leading, over: avatarView)
        }
        if let title { replace(titleLabel, with: title) }
        // The whole preview line — receipt, sender prefix, glyph and text — is the subtitle
        // region. It replaced `subtitleLabel` alone, which since the line became a stack is not
        // one of `textStack`'s rows: the slot was dropped and the default hidden, silently.
        if let subtitle { replace(subtitleStack, with: subtitle) }
        if let trailing {
            trailingStack.isHidden = true
            pin(trailing, over: trailingStack)
        }
    }

    private func replace(_ existing: UIView, with custom: UIView) {
        existing.isHidden = true
        guard let index = textStack.arrangedSubviews.firstIndex(of: existing) else {
            assertionFailure("\(existing) is not a row of textStack — the slot would be dropped")
            return
        }
        textStack.insertArrangedSubview(custom, at: index + 1)
        slotViews.append(custom)
    }

    /// Pins a custom view over the frame of the default it replaces, so the row's
    /// layout is unchanged and only the content differs.
    private func pin(_ custom: UIView, over anchorView: UIView) {
        custom.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(custom)
        NSLayoutConstraint.activate([
            custom.leadingAnchor.constraint(equalTo: anchorView.leadingAnchor),
            custom.trailingAnchor.constraint(equalTo: anchorView.trailingAnchor),
            custom.centerYAnchor.constraint(equalTo: anchorView.centerYAnchor),
        ])
        slotViews.append(custom)
    }

    /// Loads through Core's shared cache — the same one the SwiftUI toolkit uses,
    /// so an avatar downloaded on one screen is already warm on the other.
    ///
    /// **Override point** for integrators using Kingfisher, Nuke or their own.
    open func loadAvatar(_ url: URL?) {
        imageTask?.cancel()
        avatarImageView.isHidden = true
        avatarImageView.image = nil
        guard let url else { return }

        imageTask = Task { [weak self] in
            let image = await CometChatImageLoader.shared.image(for: url)
            guard !Task.isCancelled, let self, let image else { return }
            self.avatarImageView.image = image
            self.avatarImageView.isHidden = false
        }
    }

    /// Mirrors the SwiftUI side's preview line, including the sender prefix
    /// separator that the two toolkits must agree on (see FINDINGS §10).
    /// The preview as one sentence — what a screen reader hears, and what a subclass that
    /// wants a single label can read. The cell itself draws the prefix separately so it can be
    /// bold (`Android getFormattedSubtitleText`, CU:143–160).
    static func subtitleText(for c: ChatConversation) -> String {
        guard let m = c.lastMessage else { return "" }
        guard let prefix = m.senderPrefix, !prefix.isEmpty else { return m.text }
        return CometChatStrings.senderPrefix(prefix) + m.text
    }

    /// The preview's text as the label draws it (ENG-40716). Core's formatter chain has already
    /// turned `<@uid:…>` into `@Name` and marked the run; this styles it as v5's
    /// `conversationListTextStyle` does (`CometChatMentionsFormatter.swift:39–46`) — someone else
    /// in `primary` over 20 % (or the style's `mentionTextColor` / `mentionBackgroundColor`, the
    /// Kotlin `setMentionsStyle`), the logged-in user and mention-all in `warning` over 20 %, at the
    /// line's own font. A custom formatter's UIKit colours on a run are kept.
    static func subtitleAttributedText(_ text: AttributedString, font: UIFont, color: UIColor,
                                       style: ConversationsStyle,
                                       theme: CometChatUIKitTheme) -> NSAttributedString {
        let out = NSMutableAttributedString(string: String(text.characters),
                                            attributes: [.font: font, .foregroundColor: color])
        let mention = style.mentionTextColor ?? theme.primary
        let mentionBackground = style.mentionBackgroundColor ?? mention.withAlphaComponent(0.2)
        var offset = 0
        for run in text.runs {
            let length = String(text[run.range].characters).utf16.count
            let range = NSRange(location: offset, length: length)
            offset += length
            if let fg = run[AttributeScopes.UIKitAttributes.ForegroundColorAttribute.self] {
                out.addAttribute(.foregroundColor, value: fg, range: range)
            }
            if let bg = run[AttributeScopes.UIKitAttributes.BackgroundColorAttribute.self] {
                out.addAttribute(.backgroundColor, value: bg, range: range)
            }
            guard run[CometChatMentionAttribute.self] != nil else { continue }
            let isSelf = run[CometChatMentionStyleSlotAttribute.self].map { $0 == .conversationSelfTag }
                ?? (run[CometChatSelfMentionAttribute.self] ?? false)
            out.addAttribute(.foregroundColor, value: isSelf ? theme.warning : mention, range: range)
            out.addAttribute(.backgroundColor,
                             value: isSelf ? theme.warning.withAlphaComponent(0.2) : mentionBackground,
                             range: range)
        }
        return out
    }

    /// Same rule as the SwiftUI avatar: first letter of up to two words, skipping
    /// emoji, falling back to "#" — so a name renders identically in both toolkits.
    static func initials(for title: String) -> String {
        let letters = title.split(separator: " ").prefix(2).compactMap { word in
            word.first(where: \.isLetter)
        }
        return letters.isEmpty ? "#" : String(letters).uppercased()
    }

    open override func prepareForReuse() {
        super.prepareForReuse()
        resetSlots()

        imageTask?.cancel()
        imageTask = nil
        avatarImageView.image = nil
        avatarImageView.isHidden = true
        badgeLabel.isHidden = true
        receiptView.isHidden = true
        receiptView.image = nil
        messageTypeImageView.isHidden = true
        messageTypeImageView.image = nil
        senderPrefixLabel.isHidden = true
        senderPrefixLabel.text = nil
        typingLabel.isHidden = true
        subtitleStack.isHidden = false
        pinImageView.isHidden = true
        statusIndicatorView.isHidden = true
        statusIndicatorImageView.isHidden = true
        statusIndicatorImageView.image = nil
        selectionImageView.isHidden = true
        selectionImageView.image = nil
        avatarLeading?.constant = 16
        accessoryType = .none
        accessibilityLabel = nil
    }

    /// What a slot changed, put back: the slot views out, the built-in views shown. On reuse, and
    /// at the top of `configure` — the list redraws a changed row in place (`reconfigureRows`),
    /// which hands back the same cell without `prepareForReuse`, and slots must not stack.
    private func resetSlots() {
        slotViews.forEach { $0.removeFromSuperview() }
        slotViews.removeAll()
        titleLabel.isHidden = false
        subtitleLabel.isHidden = false
        trailingStack.isHidden = false
        avatarView.isHidden = false
    }
}
