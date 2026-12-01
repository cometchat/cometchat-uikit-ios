//
//  CometChatRichTextToolbar.swift
//  CometChatUIKitSwift
//
//  Created by Dawinder on 29/01/26.
//

import UIKit

/// A scroll view's content always begins at the left and opens at contentOffset 0, which is the
/// row's end in RTL. Without this, a short button row sits at the left with a gap on the right,
/// and an overflowing row opens with the first button scrolled out past the right (start) edge
/// (ENG-57147). This subclass keeps the content anchored to the start edge in RTL, and re-anchors
/// it whenever the content or the view resizes (for example when the formats change), keeping the
/// user's scroll distance from the start. (A subclass avoids a public `layoutSubviews` override
/// on the public toolbar, which would change the API.) The system's safe-area insets are left in
/// place and included in the math.
private final class RTLStartAnchoredScrollView: UIScrollView {
    private struct Placement: Equatable {
        var isRTL: Bool
        var contentWidth: CGFloat
        var boundsWidth: CGFloat
        var safeAreaLeft: CGFloat
        var safeAreaRight: CGFloat
    }

    private var placement: Placement?
    /// The content offset that put the start edge in view at the last placement.
    private var placedStartOffset: CGFloat = 0

    override var contentSize: CGSize {
        didSet {
            if contentSize.width != oldValue.width { setNeedsLayout() }
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, contentSize.width > 0 else { return }
        let isRTL = effectiveUserInterfaceLayoutDirection == .rightToLeft
        // The part of the adjusted inset that comes from the safe area (not from contentInset).
        let safeLeft = adjustedContentInset.left - contentInset.left
        let safeRight = adjustedContentInset.right - contentInset.right
        let current = Placement(isRTL: isRTL, contentWidth: contentSize.width, boundsWidth: bounds.width,
                                safeAreaLeft: safeLeft, safeAreaRight: safeRight)
        guard current != placement else { return }
        // Don't fight the user's finger; the next layout re-places the row.
        guard !isDragging, !isDecelerating else { return }

        let previous = placement
        placement = current

        guard isRTL else {
            // LTR: nothing to anchor; undo what an earlier RTL placement did.
            if previous?.isRTL == true {
                contentInset.left = 0
                contentOffset.x = -adjustedContentInset.left
            }
            return
        }

        let visibleWidth = bounds.width - safeLeft - safeRight
        // Short row: the free width goes on the left so the row's start (right) edge meets the view's.
        let extra = max(0, visibleWidth - contentSize.width)
        if contentInset.left != extra { contentInset.left = extra }

        let minOffset = -(safeLeft + extra)
        let startOffset = contentSize.width + safeRight + contentInset.right - bounds.width
        // Distance the user has scrolled away from the start edge (0 on first placement).
        let distance = previous?.isRTL == true ? max(0, placedStartOffset - contentOffset.x) : 0
        placedStartOffset = startOffset
        contentOffset.x = max(minOffset, startOffset - distance)
    }
}

/// A horizontal toolbar for rich text formatting options
open class CometChatRichTextToolbar: UIView {

    /// Layout direction state (ENG-41328): a base component, so it never has its own setting.
    let kitDirection = CometChatLayoutDirectionState()

    /// Applies the component's (or the global) direction to this view and its subviews.
    open override func layoutSubviews() {
        kitApplyLayoutDirection()
        super.layoutSubviews()
    }

    
    // MARK: - UI Components
    
    public lazy var scrollView: UIScrollView = {
        let scrollView = RTLStartAnchoredScrollView().withoutAutoresizingMaskConstraints()
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.alwaysBounceHorizontal = true
        scrollView.contentInsetAdjustmentBehavior = .never
        return scrollView
    }()
    
    public lazy var buttonStackView: UIStackView = {
        let stackView = UIStackView().withoutAutoresizingMaskConstraints()
        stackView.axis = .horizontal
        stackView.alignment = .center
        stackView.distribution = .fill
        stackView.spacing = style.buttonSpacing
        return stackView
    }()
    
    // MARK: - Properties
    
    /// The currently active formats
    public private(set) var activeFormats: Set<FormatType> = []
    
    /// Callback when a format is selected
    public var onFormatSelected: ((FormatType) -> Void)?
    
    /// The enabled format types
    public var enabledFormats: [FormatType] = FormatType.allCases {
        didSet { rebuildButtons() }
    }

    /// Custom buttons rendered after the built-in formats, separated by a
    /// divider. Empty by default, in which case no divider is drawn.
    public var trailingActions: [CometChatRichTextToolbarAction] = [] {
        didSet { rebuildButtons() }
    }

    /// The rendered trailing buttons, keyed by their action's `id`.
    public private(set) var trailingActionButtons: [String: UIButton] = [:]

    /// Supplies the composer input handed to a trailing action's `onClick`. The
    /// host composer installs this; when nil, trailing buttons do nothing, since
    /// an action with no input to act on has nothing to do.
    public var composerInputProvider: (() -> CometChatComposerInput?)?
    
    /// Style configuration
    public static var style = RichTextToolbarStyle()
    public lazy var style = CometChatRichTextToolbar.style {
        didSet { applyStyle() }
    }
    
    /// Format buttons dictionary
    public private(set) var formatButtons: [FormatType: UIButton] = [:]
    
    // MARK: - Initialization
    
    public override init(frame: CGRect) {
        super.init(frame: frame)
        buildUI()
        applyStyle()
    }
    
    required public init?(coder: NSCoder) {
        super.init(coder: coder)
        buildUI()
        applyStyle()
    }
    
    // MARK: - UI Setup
    
    private func buildUI() {
        addSubview(scrollView)
        scrollView.addSubview(buttonStackView)
        
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),
            scrollView.heightAnchor.constraint(greaterThanOrEqualToConstant: 36),
            
            buttonStackView.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: style.contentPadding.top),
            buttonStackView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: style.contentPadding.left),
            buttonStackView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -style.contentPadding.right),
            buttonStackView.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -style.contentPadding.bottom),
            
            // Constrain height to frame to prevent vertical scrolling
            buttonStackView.heightAnchor.constraint(equalTo: scrollView.frameLayoutGuide.heightAnchor, constant: -(style.contentPadding.top + style.contentPadding.bottom))
        ])
        
        rebuildButtons()
    }
    
    private func rebuildButtons() {
        buttonStackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        formatButtons.removeAll()
        trailingActionButtons.removeAll()

        for format in enabledFormats {
            let button = createFormatButton(for: format)
            formatButtons[format] = button
            buttonStackView.addArrangedSubview(button)

            // Add separator after specific formats to group related buttons
            // Group 1: bold, italic, underline, strikethrough | Group 2: link, numberedList, bulletList | Group 3: blockquote, code, codeBlock
            if format == .strikethrough || format == .bulletList {
                let separator = createSeparatorView()
                buttonStackView.addArrangedSubview(separator)
            }
        }

        // Custom trailing buttons, fenced off by the same divider that groups the
        // built-in formats. Built here rather than appended from outside so they
        // survive the stack wipe above when enabledFormats changes.
        guard !trailingActions.isEmpty else { return }
        buttonStackView.addArrangedSubview(createSeparatorView())
        for action in trailingActions {
            let button = createTrailingActionButton(for: action)
            trailingActionButtons[action.id] = button
            buttonStackView.addArrangedSubview(button)
        }
    }
    
    /// Creates a vertical separator view for grouping toolbar buttons
    private func createSeparatorView() -> UIView {
        let separator = UIView()
        separator.translatesAutoresizingMaskIntoConstraints = false
        separator.backgroundColor = style.separatorColor
        
        NSLayoutConstraint.activate([
            separator.widthAnchor.constraint(equalToConstant: style.separatorWidth),
            separator.heightAnchor.constraint(equalToConstant: style.separatorHeight)
        ])
        
        return separator
    }
    
    private func createFormatButton(for format: FormatType) -> UIButton {
        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        
        // Use the format's image property which handles custom images and SF Symbol fallback
        let image = format.image
        button.setImage(image, for: .normal)
        button.tintColor = style.iconTintColor
        button.backgroundColor = style.buttonBackgroundColor
        button.layer.cornerRadius = style.buttonCornerRadius
        
        button.accessibilityLabel = format.accessibilityLabel
        button.tag = enabledFormats.firstIndex(of: format) ?? 0
        
        // Ensure button is interactive
        button.isUserInteractionEnabled = true
        button.isEnabled = true
        
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: style.buttonSize),
            button.heightAnchor.constraint(equalToConstant: style.buttonSize)
        ])
        
        button.addTarget(self, action: #selector(formatButtonTapped(_:)), for: .touchUpInside)

        return button
    }

    private func createTrailingActionButton(for action: CometChatRichTextToolbarAction) -> UIButton {
        let button = TrailingActionButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.action = action

        button.setImage(action.icon, for: .normal)
        button.tintColor = action.tint ?? style.iconTintColor
        button.backgroundColor = style.buttonBackgroundColor
        button.layer.cornerRadius = style.buttonCornerRadius

        button.accessibilityLabel = action.accessibilityLabel ?? action.id

        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: style.buttonSize),
            button.heightAnchor.constraint(equalToConstant: style.buttonSize)
        ])

        // A separate selector from formatButtonTapped(_:), which resolves a format
        // by indexing enabledFormats with the button's tag — an untagged button
        // defaults to tag 0 and would silently apply the first format.
        button.addTarget(self, action: #selector(trailingActionButtonTapped(_:)), for: .touchUpInside)

        return button
    }

    private func applyStyle() {
        backgroundColor = style.backgroundColor
        layer.borderColor = style.borderColor.cgColor
        layer.borderWidth = style.borderWidth
//        roundViewCorners(corner: style.cornerRadius)
        
        buttonStackView.spacing = style.buttonSpacing
        
        for (format, button) in formatButtons {
            let isActive = activeFormats.contains(format)
            button.tintColor = isActive ? style.activeIconTintColor : style.iconTintColor
            button.backgroundColor = isActive ? style.activeButtonBackgroundColor : style.buttonBackgroundColor
        }

        // Trailing buttons have no active/inactive state of their own.
        for (id, button) in trailingActionButtons {
            button.tintColor = trailingActions.first { $0.id == id }?.tint ?? style.iconTintColor
            button.backgroundColor = style.buttonBackgroundColor
        }
    }

    // MARK: - Actions

    @objc private func formatButtonTapped(_ sender: UIButton) {
        guard sender.tag < enabledFormats.count else { return }
        let format = enabledFormats[sender.tag]
        onFormatSelected?(format)
    }

    @objc private func trailingActionButtonTapped(_ sender: UIButton) {
        guard let action = (sender as? TrailingActionButton)?.action,
              let input = composerInputProvider?() else { return }
        action.onClick(input)
        input.commit()
    }
    
    // MARK: - Public Methods
    
    /// Sets the active formats and updates button states
    /// - Parameter formats: The set of active format types
    public func setActiveFormats(_ formats: Set<FormatType>) {
        activeFormats = formats
        
        // Update button visual states immediately (without animation for responsiveness)
        for (format, button) in formatButtons {
            let isActive = formats.contains(format)
            button.tintColor = isActive ? self.style.activeIconTintColor : self.style.iconTintColor
            button.backgroundColor = isActive ? self.style.activeButtonBackgroundColor : self.style.buttonBackgroundColor
        }
    }
    
    /// Toggles a format's active state
    /// - Parameter format: The format to toggle
    public func toggleFormat(_ format: FormatType) {
        if activeFormats.contains(format) {
            activeFormats.remove(format)
        } else {
            activeFormats.insert(format)
        }
        setActiveFormats(activeFormats)
    }
    
    /// Disables all buttons except the specified format
    /// - Parameter exceptFormat: The format to keep enabled (typically .codeBlock)
    public func disableAllButtons(except exceptFormat: FormatType) {
        for (format, button) in formatButtons {
            if format != exceptFormat {
                button.isEnabled = false
                button.alpha = 0.3
            }
        }
    }
    
    /// Enables all buttons
    public func enableAllButtons() {
        for (_, button) in formatButtons {
            button.isEnabled = true
            button.alpha = 1.0
        }
    }
    
    /// Disables specific format buttons
    /// - Parameter formats: The formats to disable
    public func disableButtons(for formats: Set<FormatType>) {
        for format in formats {
            if let button = formatButtons[format] {
                button.isEnabled = false
                button.alpha = 0.3
            }
        }
    }
    
    /// Enables specific format buttons
    /// - Parameter formats: The formats to enable
    public func enableButtons(for formats: Set<FormatType>) {
        for format in formats {
            if let button = formatButtons[format] {
                button.isEnabled = true
                button.alpha = 1.0
            }
        }
    }
    
    /// Updates button states based on format compatibility rules
    /// - Parameter activeFormats: The currently active formats
    public func updateButtonStates(for activeFormats: Set<FormatType>) {
        let compatibilityEngine = RichTextFormatterManager.shared.compatibilityEngine
        let disabledFormats = compatibilityEngine.getDisabledFormats(for: activeFormats)
        
        // Update each button's state
        for (format, button) in formatButtons {
            var shouldBeEnabled = !disabledFormats.contains(format)
            
            // When no formats are active, all buttons should be enabled
            if activeFormats.isEmpty {
                shouldBeEnabled = true
            }
            
            let isActive = activeFormats.contains(format)
            
            updateButton(button, format: format, isEnabled: shouldBeEnabled, isActive: isActive)
        }
    }
    
    /// Updates a single button's visual state
    /// - Parameters:
    ///   - button: The button to update
    ///   - format: The format type
    ///   - isEnabled: Whether the button should be enabled
    ///   - isActive: Whether the format is currently active
    private func updateButton(_ button: UIButton, format: FormatType, isEnabled: Bool, isActive: Bool) {
        button.isEnabled = isEnabled
        button.alpha = isEnabled ? 1.0 : 0.3
        button.tintColor = isActive ? self.style.activeIconTintColor : self.style.iconTintColor
        button.backgroundColor = isActive ? self.style.activeButtonBackgroundColor : self.style.buttonBackgroundColor
    }
}

// MARK: - Trailing Actions

/// Carries its own action so a trailing button never enters the tag-indexed
/// dispatch that format buttons use. Holding the action here also ties its
/// lifetime to the button, so `rebuildButtons()` releases it with no separate
/// bookkeeping to keep in step.
private final class TrailingActionButton: UIButton {
    var action: CometChatRichTextToolbarAction?
}

// MARK: - Builder Pattern
extension CometChatRichTextToolbar {
    
    @discardableResult
    public func set(style: RichTextToolbarStyle) -> Self {
        self.style = style
        return self
    }
    
    @discardableResult
    public func set(enabledFormats: [FormatType]) -> Self {
        self.enabledFormats = enabledFormats
        return self
    }
    
    @discardableResult
    public func set(onFormatSelected: @escaping (FormatType) -> Void) -> Self {
        self.onFormatSelected = onFormatSelected
        return self
    }

    @discardableResult
    public func set(trailingActions: [CometChatRichTextToolbarAction]) -> Self {
        self.trailingActions = trailingActions
        return self
    }
}
