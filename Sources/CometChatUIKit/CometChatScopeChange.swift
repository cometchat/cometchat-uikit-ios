import UIKit
import CometChatSDK
import CometChatCore

/// **The scope sheet** — iOS v5's `CometChatScopeChange`: its subviews, `buildUI()`,
/// `buildOptionsView()`, `onOptionSelected(_:)`, `setupStyle()`, the two button handlers and
/// `set(group:groupMember:)`, with v5's layout, tokens and behaviour.
///
/// * It offers **the scopes the member can be moved to** — never their current one, and no
///   "Admin" when the viewer is a moderator — with **nothing selected**.
/// * **Save** does nothing until a row is picked. Then it shows a spinner, changes the scope,
///   tells the Kit's other components, and closes when the change has gone through.
/// * The members list hands it `onScopeSelected`, so the change goes through the list's store;
///   used on its own, the sheet calls the SDK itself.
@objc(CometChatScopeChange)
open class CometChatScopeChange: UIViewController {

    /// The scopes offered. Set by `set(group:groupMember:)`.
    public private(set) var options: [GroupMemberScope] = [.admin, .moderator, .participant]

    // MARK: - Subviews (v5's, V5SC:14–63)

    public lazy var titleLabel: UILabel = {
        let label = UILabel()
        label.textAlignment = .center
        label.text = CometChatStrings.scopeChange
        label.adjustsFontForContentSizeCategory = true
        label.accessibilityTraits = .header
        return label
    }()

    public lazy var subtitleLabel: UILabel = {
        let label = UILabel()
        label.textAlignment = .center
        label.numberOfLines = 2
        label.text = CometChatStrings.changeScopeSubtitle
        label.adjustsFontForContentSizeCategory = true
        return label
    }()

    public lazy var imageView: UIImageView = {
        let view = UIImageView()
        view.contentMode = .scaleAspectFit
        view.isAccessibilityElement = false
        return view
    }()

    public lazy var optionsContainerView: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .fill
        stack.distribution = .fillEqually
        stack.clipsToBounds = true
        return stack
    }()

    public lazy var imageContainerView: UIView = {
        let container = UIView()
        container.layer.cornerRadius = 40
        imageView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(imageView)
        NSLayoutConstraint.activate([
            container.widthAnchor.constraint(equalToConstant: 80),
            container.heightAnchor.constraint(equalToConstant: 80),
            imageView.topAnchor.constraint(equalTo: container.topAnchor, constant: 16),
            imageView.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -16),
            imageView.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            imageView.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
        ])
        return container
    }()

    public lazy var saveButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle(CometChatStrings.optionSave, for: .normal)
        button.addTarget(self, action: #selector(onSaveButtonClicked), for: .primaryActionTriggered)
        button.layer.cornerRadius = 8
        button.heightAnchor.constraint(equalToConstant: 48).isActive = true
        button.accessibilityIdentifier = "cometchat.scopechange.save"
        return button
    }()

    public lazy var cancelButton: UIButton = {
        let button = UIButton(type: .system)
        button.setTitle(CometChatStrings.cancel, for: .normal)
        button.addTarget(self, action: #selector(onCancelButtonClicked), for: .primaryActionTriggered)
        button.layer.borderWidth = 1
        button.layer.cornerRadius = 8
        button.heightAnchor.constraint(equalToConstant: 48).isActive = true
        button.accessibilityIdentifier = "cometchat.scopechange.cancel"
        return button
    }()

    // MARK: - Configuration

    @objc public static var style = ScopeChangeStyle()
    @objc public lazy var style = CometChatScopeChange.style.copied()
    @objc public var theme = CometChatUIKitTheme.shared
    @objc public var group: CometChatSDK.Group?
    @objc public var groupMember: CometChatSDK.GroupMember?

    /// The row that is selected; `nil` until one is tapped.
    public private(set) var selectedScope: GroupMemberScope?
    /// The scopes the viewer may pick. The others are listed and disabled.
    public var enabledScopes: [GroupMemberScope] = [.admin, .moderator, .participant] {
        didSet { if isViewLoaded { styleOptions() } }
    }

    /// Called by Save with the chosen scope, in place of the sheet's own SDK call. The sheet
    /// shows its spinner and is closed by whoever set this.
    public var onScopeSelected: ((GroupMemberScope) -> Void)?
    /// Called by Cancel.
    public var onCancelled: (() -> Void)?

    /// v5's sheet height: 345 plus 48 a row.
    @objc public var sheetHeight: CGFloat { 345 + 48 * CGFloat(options.count) }

    private let activityIndicator = UIActivityIndicatorView(style: .medium)

    private var optionViews: [(scope: GroupMemberScope, row: UIControl, label: UILabel, image: UIImageView)] = []

    // MARK: - Lifecycle

    open override func viewDidLoad() {
        super.viewDidLoad()
        buildUI()
        setupStyle()
    }

    /// **Override point** (V5SC:94). v5's stack: 20 from the top, the disc, 8, the title, 8,
    /// the subtitle, 24, the options, then Save above Cancel 8 apart and 32 from the bottom;
    /// 24-pt side insets.
    open func buildUI() {
        let side: CGFloat = 24
        [imageContainerView, titleLabel, subtitleLabel, optionsContainerView, saveButton, cancelButton].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview($0)
        }
        buildOptionsView()
        NSLayoutConstraint.activate([
            imageContainerView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            imageContainerView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),

            titleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: side),
            titleLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -side),
            titleLabel.topAnchor.constraint(equalTo: imageContainerView.bottomAnchor, constant: 8),

            subtitleLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: side),
            subtitleLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -side),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 8),

            optionsContainerView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: side),
            optionsContainerView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -side),
            optionsContainerView.topAnchor.constraint(equalTo: subtitleLabel.bottomAnchor, constant: 24),

            saveButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: side),
            saveButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -side),
            saveButton.topAnchor.constraint(greaterThanOrEqualTo: optionsContainerView.bottomAnchor, constant: 16),

            cancelButton.topAnchor.constraint(equalTo: saveButton.bottomAnchor, constant: 8),
            cancelButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: side),
            cancelButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -side),
            cancelButton.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -32),
        ])
    }

    /// **Override point** (V5SC:156). One 48-pt row a scope: its name, and a 24-pt radio.
    open func buildOptionsView() {
        optionViews.forEach { $0.row.removeFromSuperview() }
        optionViews = []
        for (index, scope) in options.enumerated() {
            let row = UIControl()
            row.tag = index
            row.addTarget(self, action: #selector(optionTapped(_:)), for: .touchUpInside)
            row.isAccessibilityElement = true
            row.accessibilityLabel = GroupMembersText.scopeName(scope)
            row.accessibilityIdentifier = "cometchat.scopechange.option.\(scope.rawValue)"

            let label = UILabel()
            label.text = GroupMembersText.scopeName(scope)
            label.adjustsFontForContentSizeCategory = true
            let image = UIImageView()
            image.contentMode = .scaleAspectFit
            [label, image].forEach {
                $0.translatesAutoresizingMaskIntoConstraints = false
                $0.isUserInteractionEnabled = false
                row.addSubview($0)
            }
            NSLayoutConstraint.activate([
                row.heightAnchor.constraint(equalToConstant: 48),
                label.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 16),
                label.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                image.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -16),
                image.centerYAnchor.constraint(equalTo: row.centerYAnchor),
                image.widthAnchor.constraint(equalToConstant: 24),
                image.heightAnchor.constraint(equalToConstant: 24),
                label.trailingAnchor.constraint(lessThanOrEqualTo: image.leadingAnchor, constant: -8),
            ])
            optionsContainerView.addArrangedSubview(row)
            optionViews.append((scope, row, label, image))
        }
    }

    @objc private func optionTapped(_ sender: UIControl) { onOptionSelected(sender.tag) }

    /// **Override point** (V5SC:191). Selects the row at `index`.
    @objc open func onOptionSelected(_ index: Int) {
        guard options.indices.contains(index), enabledScopes.contains(options[index]) else { return }
        selectedScope = options[index]
        styleOptions()
    }

    /// **Override point** (V5SC:212).
    open func setupStyle() {
        view.backgroundColor = style.backgroundColor ?? theme.background1
        view.layer.borderColor = (style.borderColor ?? .clear).cgColor
        view.layer.borderWidth = style.borderWidth
        view.layer.cornerRadius = style.cornerRadius

        imageContainerView.backgroundColor = theme.background2
        imageView.image = style.changeImage
            ?? UIImage(systemName: "arrow.triangle.2.circlepath.circle")?.withRenderingMode(.alwaysTemplate)
        imageView.tintColor = style.changeImageTintColor ?? theme.primary

        titleLabel.textColor = style.titleTextColor ?? theme.textPrimary
        titleLabel.font = style.titleFont ?? theme.heading2Medium
        subtitleLabel.textColor = style.subtitleTextColor ?? theme.textSecondary
        subtitleLabel.font = style.subtitleFont ?? theme.bodyRegular

        saveButton.backgroundColor = style.saveButtonTintColor ?? theme.primary
        saveButton.setTitleColor(theme.white, for: .normal)
        saveButton.titleLabel?.font = theme.buttonMedium
        cancelButton.backgroundColor = style.cancelButonTintColor ?? theme.background1
        cancelButton.setTitleColor(theme.error, for: .normal)
        cancelButton.titleLabel?.font = theme.buttonMedium
        cancelButton.layer.borderColor = theme.strokeDark.cgColor

        optionsContainerView.layer.borderColor = (style.optionContainerBorderColor ?? theme.strokeLight).cgColor
        optionsContainerView.layer.borderWidth = style.optionContainerBorderWidth
        optionsContainerView.layer.cornerRadius = style.optionsContainerCornerRadius
        styleOptions()
    }

    private func styleOptions() {
        for option in optionViews {
            let isSelected = option.scope == selectedScope
            option.row.backgroundColor = isSelected
                ? (style.selectedOptionBackgroundColor ?? theme.neutral200)
                : (style.optionBackgroundColor ?? theme.background1)
            option.label.textColor = isSelected
                ? (style.selectedOptionTextColor ?? theme.textPrimary)
                : (style.optionTextColor ?? theme.textSecondary)
            option.label.font = style.optionFont ?? theme.bodyMedium
            option.image.image = isSelected
                ? (style.selectedOptionImage ?? CometChatAsset.optionSelected.uiImage)
                : (style.optionImage ?? CometChatAsset.optionDeselected.uiImage)
            option.image.tintColor = theme.strokeDefault
            let isEnabled = enabledScopes.contains(option.scope)
            option.row.isEnabled = isEnabled
            option.row.alpha = isEnabled ? 1 : 0.4
            option.row.accessibilityTraits = isSelected ? [.button, .selected] : .button
        }
    }

    // MARK: - Actions

    /// **Override point** (v5's). Nothing happens until a row is picked. Then Save shows a
    /// spinner and the scope is changed — through `onScopeSelected` when the members list set
    /// it, otherwise by the sheet's own SDK call, which closes the sheet when it succeeds.
    @objc open func onSaveButtonClicked() {
        guard let scope = selectedScope else { return }
        if let onScopeSelected {
            onScopeSelected(scope)
            return
        }
        guard let uid = groupMember?.uid, let guid = group?.guid else { return }
        // The sheet closes first and the request follows.
        close()
        Task { @MainActor in
            _ = await GroupMembersStore.updateScope(uid: uid, guid: guid, scope: scope)
        }
    }

    /// Puts the spinner in Save, or takes it out — for a change that failed.
    @objc public func showSpinner(_ spinning: Bool) {
        if spinning {
            activityIndicator.color = theme.white
            activityIndicator.translatesAutoresizingMaskIntoConstraints = false
            saveButton.addSubview(activityIndicator)
            NSLayoutConstraint.activate([
                activityIndicator.centerXAnchor.constraint(equalTo: saveButton.centerXAnchor),
                activityIndicator.centerYAnchor.constraint(equalTo: saveButton.centerYAnchor),
            ])
            saveButton.setTitle("", for: .normal)
            activityIndicator.startAnimating()
        } else {
            activityIndicator.stopAnimating()
            activityIndicator.removeFromSuperview()
            saveButton.setTitle(CometChatStrings.optionSave, for: .normal)
        }
    }

    /// **Override point** (v5's).
    @objc open func onCancelButtonClicked() {
        if let onCancelled { onCancelled() } else { close() }
    }

    /// `dismiss(animated:)` is a no-op on a pushed controller (v5's `close()`).
    private func close() {
        if let navigationController, navigationController.viewControllers.first !== self {
            navigationController.popViewController(animated: true)
        } else {
            dismiss(animated: true)
        }
    }

    /// The group and the member whose scope is being changed (v5's). The scopes offered are
    /// the ones the viewer may give — a moderator cannot make an admin — minus the member's
    /// current one; none is selected.
    @discardableResult
    @objc public func set(group: CometChatSDK.Group, groupMember: CometChatSDK.GroupMember) -> Self {
        self.group = group
        self.groupMember = groupMember
        // All three, the member's own selected; a moderator cannot pick Admin. The members
        // list narrows `enabledScopes` from the viewer's own row afterwards.
        let viewerScope = ConversationMapper.map(group).scope ?? .participant
        let isOwner = group.owner != nil && group.owner == CometChat.getLoggedInUser()?.uid
        options = GroupMembersPermissions.scopeOptions
        enabledScopes = options.filter {
            GroupMembersPermissions.canAssign($0, viewerScope: viewerScope, viewerIsOwner: isOwner)
        }
        selectedScope = GroupMemberMapper.map(groupMember).scope
        if isViewLoaded { buildOptionsView(); styleOptions() }
        return self
    }
}
