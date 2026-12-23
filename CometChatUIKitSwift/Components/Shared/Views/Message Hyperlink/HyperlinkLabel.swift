//
//  HyperlinkLabel.swift
//  HyperlinkLabel
//
//  Created by Johannes Schickling on 9/4/15.
//  Copyright © 2015 Optonaut. All rights reserved.
//

import Foundation
import UIKit

public protocol HyperlinkLabelDelegate: class {
    func didSelect(_ text: String, type: HyperlinkType)
}

public typealias ConfigureLinkAttribute = (HyperlinkType, [NSAttributedString.Key : Any], Bool) -> ([NSAttributedString.Key : Any])
typealias ElementTuple = (range: NSRange, element: HyperlinkElement, type: HyperlinkType)

@IBDesignable public class HyperlinkLabel: UILabel {

    // Only calls super now: message text follows its own language (ENG-41306), so the kit no
    // longer sets alignment here. Kept because removing a public override changes the API baseline.
    public override func layoutSubviews() {
        super.layoutSubviews()
    }
    
    // MARK: - public properties
    public weak var delegate: HyperlinkLabelDelegate?
    
    public var enabledTypes: [HyperlinkType] = [.hashtag, .url]
    
    public var urlMaximumLength: Int?
    
    public var configureLinkAttribute: ConfigureLinkAttribute?
    
    @IBInspectable public var mentionColor: UIColor = .blue {
        didSet { updateTextStorage(parseText: false) }
    }
    @IBInspectable public var mentionSelectedColor: UIColor? {
        didSet { updateTextStorage(parseText: false) }
    }
    @IBInspectable public var hashtagColor: UIColor = .blue {
        didSet { updateTextStorage(parseText: false) }
    }
    @IBInspectable public var hashtagSelectedColor: UIColor? {
        didSet { updateTextStorage(parseText: false) }
    }
    @IBInspectable public var URLColor: UIColor = .blue {
        didSet { updateTextStorage(parseText: false) }
    }
    @IBInspectable public var URLSelectedColor: UIColor? {
        didSet { updateTextStorage(parseText: false) }
    }
    public var customColor: [HyperlinkType : UIColor] = [:]
    
    public var addUnderline: [HyperlinkType : Bool] = [:]
    
    public var customFont: [HyperlinkType : UIFont] = [:]
    
    public var customAttributes: [NSRange: [NSAttributedString.Key: Any]] = [:]
    
    public var customSelectedColor: [HyperlinkType : UIColor] = [:] {
        didSet { updateTextStorage(parseText: false) }
    }
    @IBInspectable public var lineSpacing: CGFloat = 0 {
        didSet { updateTextStorage(parseText: false) }
    }
    @IBInspectable public var minimumLineHeight: CGFloat = 0 {
        didSet { updateTextStorage(parseText: false) }
    }
    @IBInspectable public var highlightFontName: String? = nil {
        didSet { updateTextStorage(parseText: false) }
    }
    public var highlightFontSize: CGFloat? = nil {
        didSet { updateTextStorage(parseText: false) }
    }
    
    // MARK: - Computed Properties
    private var hightlightFont: UIFont? {
        guard let highlightFontName = highlightFontName, let highlightFontSize = highlightFontSize else { return nil }
        return UIFont(name: highlightFontName, size: highlightFontSize)
    }
    
    // MARK: - public methods
    public func handleMentionTap(_ handler: @escaping (String) -> ()) {
        mentionTapHandler = handler
    }
    
    public func handleHashtagTap(_ handler: @escaping (String) -> ()) {
        hashtagTapHandler = handler
    }
    
    public func handleURLTap(_ handler: @escaping (URL) -> ()) {
        urlTapHandler = handler
    }
    
    public func handleCustomTap(for type: HyperlinkType, handler: @escaping (String) -> ()) {
        customTapHandlers[type] = handler
    }
    
    public func removeHandle(for type: HyperlinkType) {
        switch type {
        case .hashtag:
            hashtagTapHandler = nil
        case .mention:
            mentionTapHandler = nil
        case .url:
            urlTapHandler = nil
        case .custom:
            customTapHandlers[type] = nil
        }
    }
    
    public func filterMention(_ predicate: @escaping (String) -> Bool) {
        mentionFilterPredicate = predicate
        updateTextStorage()
    }
    
    public func filterHashtag(_ predicate: @escaping (String) -> Bool) {
        hashtagFilterPredicate = predicate
        updateTextStorage()
    }
    
    /// The colour and font the label was given, used for runs that carry none of their own.
    private var baseTextColor: UIColor?
    private var baseFont: UIFont?
    private var isAssigningAttributedText = false
    
    // MARK: - override UILabel properties
    override public var text: String? {
        didSet { updateTextStorage() }
    }
    
    override public var attributedText: NSAttributedString? {
        // UIKit copies the style of the first character into `font` and `textColor` when
        // `attributedText` is assigned. Those copies are not the label's own style: keep
        // the style set before the assignment so uncoloured runs do not take the colour of
        // a mention (or link) at index 0.
        willSet {
            if baseTextColor == nil { baseTextColor = textColor }
            if baseFont == nil { baseFont = font }
            isAssigningAttributedText = true
        }
        didSet {
            isAssigningAttributedText = false
            updateTextStorage()
        }
    }
    
    override public var font: UIFont! {
        didSet {
            if !isAssigningAttributedText { baseFont = font }
            updateTextStorage(parseText: false)
        }
    }
    
    override public var textColor: UIColor! {
        didSet {
            if !isAssigningAttributedText { baseTextColor = textColor }
            updateTextStorage(parseText: false)
        }
    }
    
    override public var textAlignment: NSTextAlignment {
        didSet { updateTextStorage(parseText: false)}
    }
    
    public override var numberOfLines: Int {
        didSet { textContainer.maximumNumberOfLines = numberOfLines }
    }
    
    public override var lineBreakMode: NSLineBreakMode {
        didSet { textContainer.lineBreakMode = lineBreakMode }
    }
    
    // MARK: - init functions
    override public init(frame: CGRect) {
        super.init(frame: frame)
        _customizing = false
        setupLabel()
    }
    
    required public init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        _customizing = false
        setupLabel()
    }
    
    public override func awakeFromNib() {
        super.awakeFromNib()
        updateTextStorage()
    }
    
    public override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        // Re-process the attributed text when trait collection changes
        // This ensures dynamic colors are resolved correctly
        if traitCollection.hasDifferentColorAppearance(comparedTo: previousTraitCollection) {
            updateTextStorage(parseText: false)
        }
    }
    
    public override func didMoveToWindow() {
        super.didMoveToWindow()
        // Re-process the attributed text when added to a window
        // This ensures dynamic colors are resolved with the correct trait collection
        if window != nil {
            setNeedsDisplay()
        }
    }
    
    public override func drawText(in rect: CGRect) {
        textContainer.size = rect.size
        let newOrigin = textOrigin(inRect: rect)
        // A glyph range, not the character count: Arabic, Thai and other scripts can
        // lay out as more glyphs than characters, and the glyphs past the count, the
        // end of the message, were laid out but never drawn.
        let range = layoutManager.glyphRange(for: textContainer)
        
        // Ensure we're drawing with the correct trait collection
        // This helps dynamic colors resolve correctly
        traitCollection.performAsCurrent {
            layoutManager.drawBackground(forGlyphRange: range, at: newOrigin)
            layoutManager.drawGlyphs(forGlyphRange: range, at: newOrigin)
        }
    }
    
    
    // MARK: - customzation
    @discardableResult
    public func customize(_ block: (_ label: HyperlinkLabel) -> ()) -> HyperlinkLabel {
        _customizing = true
        block(self)
        _customizing = false
        updateTextStorage()
        return self
    }
    
    // MARK: - Auto layout
    
    public override var intrinsicContentSize: CGSize {
        guard let text = text, !text.isEmpty else {
            return .zero
        }

        textContainer.size = CGSize(width: self.preferredMaxLayoutWidth, height: CGFloat.greatestFiniteMagnitude)
        // usedRect(for:) reports the last layout without running one. After the
        // container resizes that layout can be stale: text with a multi-scalar emoji
        // still measured as the unwrapped line from the first auto layout pass, so
        // the bubble got one line of height and the text drew truncated.
        layoutManager.ensureLayout(for: textContainer)
        let size = layoutManager.usedRect(for: textContainer)
        return CGSize(width: ceil(size.width), height: ceil(size.height))
    }
    
    // MARK: - touch events
    func onTouch(_ touch: UITouch) -> Bool {
        let location = touch.location(in: self)
        var avoidSuperCall = false
        
        switch touch.phase {
        case .began, .moved, .regionEntered, .regionMoved:
            if let element = element(at: location) {
                if element.range.location != selectedElement?.range.location || element.range.length != selectedElement?.range.length {
                    updateAttributesWhenSelected(false)
                    selectedElement = element
                    updateAttributesWhenSelected(true)
                }
                avoidSuperCall = true
            } else {
                updateAttributesWhenSelected(false)
                selectedElement = nil
            }
        case .ended, .regionExited:
            guard let selectedElement = selectedElement else { return avoidSuperCall }
            
            switch selectedElement.element {
            case .mention(let userHandle): didTapMention(userHandle)
            case .hashtag(let hashtag): didTapHashtag(hashtag)
            case .url(let originalURL, _): didTapStringURL(originalURL)
            case .custom(let element): didTap(element, for: selectedElement.type)
            }
            
            let when = DispatchTime.now() + Double(Int64(0.25 * Double(NSEC_PER_SEC))) / Double(NSEC_PER_SEC)
            DispatchQueue.main.asyncAfter(deadline: when) {
                self.updateAttributesWhenSelected(false)
                self.selectedElement = nil
            }
            avoidSuperCall = true
        case .cancelled:
            updateAttributesWhenSelected(false)
            selectedElement = nil
        case .stationary:
            break
        @unknown default:
            break
        }
        
        return avoidSuperCall
    }
    
    // MARK: - private properties
    fileprivate var _customizing: Bool = true
    fileprivate var defaultCustomColor: UIColor = .black
    
    internal var mentionTapHandler: ((String) -> ())?
    internal var hashtagTapHandler: ((String) -> ())?
    internal var urlTapHandler: ((URL) -> ())?
    internal var customTapHandlers: [HyperlinkType : ((String) -> ())] = [:]
    
    fileprivate var mentionFilterPredicate: ((String) -> Bool)?
    fileprivate var hashtagFilterPredicate: ((String) -> Bool)?
    
    fileprivate var selectedElement: ElementTuple?
    fileprivate var heightCorrection: CGFloat = 0
    internal lazy var textStorage = NSTextStorage()
    fileprivate lazy var layoutManager = NSLayoutManager()
    fileprivate lazy var textContainer = NSTextContainer()
    lazy var hyperlinkElements = [HyperlinkType: [ElementTuple]]()
    var defaultHyperLinkElements = [HyperlinkType: [ElementTuple]]()
    
    // MARK: - helper functions
    
    fileprivate func setupLabel() {
        textStorage.addLayoutManager(layoutManager)
        layoutManager.addTextContainer(textContainer)
        textContainer.lineFragmentPadding = 0
        textContainer.lineBreakMode = lineBreakMode
        textContainer.maximumNumberOfLines = numberOfLines
        isUserInteractionEnabled = true
        
        // Add long press gesture for copy menu
        let longPressGesture = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        longPressGesture.minimumPressDuration = 0.5
        addGestureRecognizer(longPressGesture)
    }
    
    @objc private func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began else { return }
        
        becomeFirstResponder()
        
        let menuController = UIMenuController.shared
        if !menuController.isMenuVisible {
            menuController.showMenu(from: self, rect: bounds)
        }
    }
    
    fileprivate func updateTextStorage(parseText: Bool = true) {
        if _customizing { return }
        // clean up previous active elements
        guard let attributedText = attributedText, attributedText.length > 0 else {
            clearHyperlinkElements()
            textStorage.setAttributedString(NSAttributedString())
            setNeedsDisplay()
            return
        }
        
        let mutAttrString = addLineBreak(attributedText)
        
        if parseText {
            clearHyperlinkElements()
            let originalString = mutAttrString.string
            let newString = parseTextAndExtractHyperlinkElements(mutAttrString)
            
            // Only replace the string if it actually changed (e.g., URL shortening)
            // This preserves the original attributed string's formatting (bold, italic, etc.)
            if newString != originalString {
                mutAttrString.mutableString.setString(newString)
            }
        }
        
        hyperlinkElements.append(with: defaultHyperLinkElements)
        
        addLinkAttribute(mutAttrString)
        
        textStorage.setAttributedString(mutAttrString)
        
        // Invalidate layout to ensure colors are rendered correctly
        layoutManager.invalidateLayout(forCharacterRange: NSRange(location: 0, length: textStorage.length), actualCharacterRange: nil)
        layoutManager.invalidateDisplay(forCharacterRange: NSRange(location: 0, length: textStorage.length))
        
        // Note: We intentionally do NOT set self.text here because:
        // 1. Setting text triggers didSet which calls updateTextStorage again
        // 2. The text property only stores a plain String, losing all formatting
        // 3. The textStorage already has the correct attributed string
        // The label will display correctly from textStorage via drawText(in:)
        setNeedsDisplay()
    }
    
    fileprivate func clearHyperlinkElements() {
        selectedElement = nil
        for (type, _) in hyperlinkElements {
            hyperlinkElements[type]?.removeAll()
        }
    }
    
    fileprivate func textOrigin(inRect rect: CGRect) -> CGPoint {
        let usedRect = layoutManager.usedRect(for: textContainer)
        heightCorrection = (rect.height - usedRect.height)/2
        let glyphOriginY = heightCorrection > 0 ? rect.origin.y + heightCorrection : rect.origin.y
        return CGPoint(x: rect.origin.x, y: glyphOriginY)
    }
    
    /// add link attribute
    fileprivate func addLinkAttribute(_ mutAttrString: NSMutableAttributedString) {
        guard mutAttrString.length > 0 else { return }
        
        var range = NSRange(location: 0, length: 0)
        var attributes = mutAttrString.attributes(at: 0, effectiveRange: &range)
        
        // Only set font and color if not already set in the attributed string
        // This preserves rich text formatting (bold, italic, etc.)
        if attributes[NSAttributedString.Key.font] == nil {
            attributes[NSAttributedString.Key.font] = baseFont ?? font!
        }
        if attributes[NSAttributedString.Key.foregroundColor] == nil {
            attributes[NSAttributedString.Key.foregroundColor] = baseTextColor ?? textColor
        }
        
        // Don't overwrite existing attributes - only add paragraph style if needed
        let paragraphStyle = attributes[NSAttributedString.Key.paragraphStyle] as? NSMutableParagraphStyle ?? NSMutableParagraphStyle()
        paragraphStyle.lineBreakMode = NSLineBreakMode.byWordWrapping
        paragraphStyle.alignment = textAlignment
        // The text follows its own language (ENG-41306): `kitParagraphsFollowingTheirOwnLanguage`
        // below sets each paragraph's alignment and direction from its first strong letter.
        paragraphStyle.baseWritingDirection = .natural
        paragraphStyle.lineSpacing = lineSpacing
        paragraphStyle.minimumLineHeight = minimumLineHeight > 0 ? minimumLineHeight: self.font.pointSize * 1.14
        attributes[NSAttributedString.Key.paragraphStyle] = paragraphStyle
        
        // Only apply default attributes to ranges that don't have custom formatting
        // Enumerate through the string to preserve existing formatting
        guard mutAttrString.length > 0 else { return }
        mutAttrString.enumerateAttributes(in: NSRange(location: 0, length: mutAttrString.length), options: []) { existingAttrs, subRange, _ in
            // If this range doesn't have a font, apply the default
            if existingAttrs[NSAttributedString.Key.font] == nil {
                mutAttrString.addAttribute(.font, value: baseFont ?? font!, range: subRange)
            }
            // If this range doesn't have a foreground color, apply the default
            if existingAttrs[NSAttributedString.Key.foregroundColor] == nil {
                mutAttrString.addAttribute(.foregroundColor, value: baseTextColor ?? textColor!, range: subRange)
            }
            // Always apply paragraph style
            mutAttrString.addAttribute(.paragraphStyle, value: paragraphStyle, range: subRange)
        }
        
        // Each paragraph aligns and reads by its own first strong letter (ENG-41306).
        mutAttrString.setAttributedString(mutAttrString.kitParagraphsFollowingTheirOwnLanguage())
        
        addLeftToRightRuns(mutAttrString)
        
        //attributes[NSAttributedString.Key.foregroundColor] = mentionColor
        
        for (type, elements) in hyperlinkElements {
            var linkAttributes: [NSAttributedString.Key: Any] = [:]
            
            switch type {
            case .mention: linkAttributes[NSAttributedString.Key.foregroundColor] = mentionColor
            case .hashtag: linkAttributes[NSAttributedString.Key.foregroundColor] = hashtagColor
            case .url:
                linkAttributes[NSAttributedString.Key.foregroundColor] = URLColor
                linkAttributes[NSAttributedString.Key.underlineStyle] = NSUnderlineStyle.single.rawValue
            case .custom:
                if addUnderline[type] ?? false {
                    linkAttributes[NSAttributedString.Key.underlineStyle] = NSUnderlineStyle.single.rawValue
                }
                linkAttributes[NSAttributedString.Key.foregroundColor] = customColor[type] ?? defaultCustomColor
                if let customFont = customFont[type] { linkAttributes[NSAttributedString.Key.font] = customFont }
            }
            
            if let highlightFont = hightlightFont, customFont[type] == nil {
                linkAttributes[NSAttributedString.Key.font] = highlightFont
            }
            
            if let configureLinkAttribute = configureLinkAttribute {
                linkAttributes = configureLinkAttribute(type, linkAttributes, false)
            }
            
            for element in elements {
                if let preAddedAttributes = customAttributes[element.range] {
                    mutAttrString.addAttributes(preAddedAttributes, range: element.range)
                } else {
                    mutAttrString.addAttributes(linkAttributes, range: element.range)
                }
            }
        }
    }
    
    private static let linkDetector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
    
    /// URLs and email addresses read left to right, also inside Arabic or Hebrew text (ENG-41306).
    /// Without it the bidi algorithm moves a URL's trailing "/" or an email's "@" to the wrong side
    /// of the run. A left-to-right embedding keeps each run together and in order.
    fileprivate func addLeftToRightRuns(_ mutAttrString: NSMutableAttributedString) {
        guard let detector = HyperlinkLabel.linkDetector else { return }
        let text = mutAttrString.string
        let direction = NSWritingDirection.leftToRight.rawValue | NSTextWritingDirection.embedding.rawValue
        detector.enumerateMatches(in: text, options: [], range: NSRange(location: 0, length: (text as NSString).length)) { match, _, _ in
            guard let range = match?.range, range.length > 0 else { return }
            mutAttrString.addAttribute(.writingDirection, value: [direction], range: range)
        }
    }
    
    /// use regex check all link ranges
    fileprivate func parseTextAndExtractHyperlinkElements(_ attrString: NSAttributedString) -> String {
        var textString = attrString.string
        var textLength = textString.utf16.count
        var textRange = NSRange(location: 0, length: textLength)
        
        if enabledTypes.contains(.url) {
            let tuple = HyperlinkBuilder.createURLElements(from: textString, range: textRange, maximumLength: urlMaximumLength)
            let urlElements = tuple.0
            let finalText = tuple.1
            textString = finalText
            textLength = textString.utf16.count
            textRange = NSRange(location: 0, length: textLength)
            hyperlinkElements[.url] = urlElements
        }
        
        for type in enabledTypes where type != .url {
            var filter: ((String) -> Bool)? = nil
            if type == .mention {
                filter = mentionFilterPredicate
            } else if type == .hashtag {
                filter = hashtagFilterPredicate
            }
            let hashtagElements = HyperlinkBuilder.createElements(type: type, from: textString, range: textRange, filterPredicate: filter)
            hyperlinkElements[type] = hashtagElements
        }
        
        return textString
    }
    
    
    /// add line break mode
    fileprivate func addLineBreak(_ attrString: NSAttributedString) -> NSMutableAttributedString {
        let mutAttrString = NSMutableAttributedString(attributedString: attrString)
        
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineBreakMode = NSLineBreakMode.byWordWrapping
        paragraphStyle.alignment = textAlignment
        paragraphStyle.baseWritingDirection = .natural
        paragraphStyle.lineSpacing = lineSpacing
        paragraphStyle.minimumLineHeight = minimumLineHeight > 0 ? minimumLineHeight: self.font.pointSize * 1.14
        
        // Only add paragraph style, don't overwrite other attributes
        mutAttrString.addAttribute(.paragraphStyle, value: paragraphStyle, range: NSRange(location: 0, length: mutAttrString.length))
        
        return mutAttrString
    }
    
    fileprivate func updateAttributesWhenSelected(_ isSelected: Bool) {
        guard let selectedElement = selectedElement else {
            return
        }
        
        guard textStorage.length > 0 else { return }
        guard selectedElement.range.location + selectedElement.range.length <= textStorage.length else { return }
        
        var attributes = textStorage.attributes(at: 0, effectiveRange: nil)
        let type = selectedElement.type
        
        if isSelected {
            let selectedColor: UIColor
            switch type {
            case .mention: selectedColor = mentionSelectedColor ?? mentionColor
            case .hashtag: selectedColor = hashtagSelectedColor ?? hashtagColor
            case .url: selectedColor = URLSelectedColor ?? URLColor
            case .custom:
                let possibleSelectedColor = customSelectedColor[selectedElement.type] ?? customColor[selectedElement.type]
                selectedColor = possibleSelectedColor ?? defaultCustomColor
            }
            attributes[NSAttributedString.Key.foregroundColor] = selectedColor
        } else {
            let unselectedColor: UIColor
            switch type {
            case .mention: unselectedColor = mentionColor
            case .hashtag: unselectedColor = hashtagColor
            case .url: unselectedColor = URLColor
            case .custom: unselectedColor = customColor[selectedElement.type] ?? defaultCustomColor
            }
            attributes[NSAttributedString.Key.foregroundColor] = unselectedColor
        }
        
        if let highlightFont = hightlightFont {
            attributes[NSAttributedString.Key.font] = highlightFont
        }
        
        if let configureLinkAttribute = configureLinkAttribute {
            attributes = configureLinkAttribute(type, attributes, isSelected)
        }
        
        if let preAddedAttributes = customAttributes[selectedElement.range] {
            textStorage.addAttributes(preAddedAttributes, range: selectedElement.range)
        } else {
            textStorage.addAttributes(attributes, range: selectedElement.range)
        }
        
        setNeedsDisplay()
    }
    
    fileprivate func element(at location: CGPoint) -> ElementTuple? {
        guard textStorage.length > 0 else {
            return nil
        }
        
        var correctLocation = location
        correctLocation.y -= heightCorrection
        let boundingRect = layoutManager.boundingRect(forGlyphRange: NSRange(location: 0, length: textStorage.length), in: textContainer)
        guard boundingRect.contains(correctLocation) else {
            return nil
        }
        
        let index = layoutManager.glyphIndex(for: correctLocation, in: textContainer)
        
        for (_, elements) in hyperlinkElements {
            for element in elements {
                if index >= element.range.location && index <= element.range.location + element.range.length {
                    return element
                }
            }
        }
        
        return nil
    }
    
    
    //MARK: - Handle UI Responder touches
    public override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        if onTouch(touch) { return }
        super.touchesBegan(touches, with: event)
    }
    
    public override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        if onTouch(touch) { return }
        super.touchesMoved(touches, with: event)
    }
    
    public override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        _ = onTouch(touch)
        super.touchesCancelled(touches, with: event)
    }
    
    public override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        if onTouch(touch) { return }
        super.touchesEnded(touches, with: event)
    }
    
    //MARK: - HyperlinkLabel handler
    fileprivate func didTapMention(_ username: String) {
        guard let mentionHandler = mentionTapHandler else {
            delegate?.didSelect(username, type: .mention)
            return
        }
        mentionHandler(username)
    }
    
    fileprivate func didTapHashtag(_ hashtag: String) {
        guard let hashtagHandler = hashtagTapHandler else {
            delegate?.didSelect(hashtag, type: .hashtag)
            return
        }
        hashtagHandler(hashtag)
    }
    
    fileprivate func didTapStringURL(_ stringURL: String) {
        guard let urlHandler = urlTapHandler, let url = URL(string: stringURL) else {
            delegate?.didSelect(stringURL, type: .url)
            return
        }
        urlHandler(url)
    }
        
    fileprivate func didTap(_ element: String, for type: HyperlinkType) {
        guard let elementHandler = customTapHandlers[type] else {
            delegate?.didSelect(element, type: type)
            return
        }
        elementHandler(element)
    }
}

extension HyperlinkLabel: UIGestureRecognizerDelegate {
    
    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        return true
    }
    
    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRequireFailureOf otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        return true
    }
    
    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        return true
    }
}

// MARK: - Copy Support
extension HyperlinkLabel {
    
    public override var canBecomeFirstResponder: Bool {
        return true
    }
    
    public override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        return action == #selector(copy(_:))
    }
    
    public override func copy(_ sender: Any?) {
        // Copy both plain text and attributed text to pasteboard
        // The attributed text allows the composer to detect formatting
        if let attributedText = attributedText {
            UIPasteboard.general.items = [[
                "public.utf8-plain-text": attributedText.string,
                "public.rtf": try? attributedText.data(from: NSRange(location: 0, length: attributedText.length), documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf])
            ].compactMapValues { $0 }]
            
            // Also set the attributed string directly if possible
            // Convert to markdown for plain text fallback
            let markdown = RichTextFormatterManager.shared.convertToMarkdown(attributedText)
            UIPasteboard.general.string = markdown
        } else if let text = text {
            UIPasteboard.general.string = text
        }
    }
}
