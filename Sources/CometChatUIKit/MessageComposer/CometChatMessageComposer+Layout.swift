import UIKit
import CometChatSDK
import CometChatCore

// The view tree — v5's compact composer (`CometChatCompactMessageComposer.swift:520-673`,
// origin/master-v5) holding the View toolkit's regions in its order
// (`cometchat_message_composer.xml` at ff3d94b42): header, suggestions, the mention-limit
// panel, the compose box — edit preview, reply preview, the input row, the tray, the
// toolbar, the multi-line row — then the footer and the bottom panel. Every region exists
// from the start and is shown or hidden, so the text view is created once (plan D2).

extension CometChatMessageComposer {

    /// Metrics shared by both layouts — v5's.
    enum Metrics {
        static let boxInset: CGFloat = 8
        static let rowMinHeight: CGFloat = 48
        static let rowHorizontalPadding: CGFloat = 12
        static let rowVerticalPadding: CGFloat = 8
        static let spacing: CGFloat = 12
        static let iconSize: CGFloat = 24
        static let sendSize: CGFloat = 32
        /// The AI button — v5's regular composer's 32-pt button (MC5:237-243; spec 7.3).
        static let aiButtonSize: CGFloat = 32
        /// The multi-line row — v5's regular composer's bottom row (MC5:122-126, 553-597; spec 9.4).
        static let multilineRowHeight: CGFloat = 48
        static let multilineSpacing: CGFloat = 16
        /// The suggestions' and the info row's own margins (CCMC:113-126; spec 1.6, 17.5).
        static let regionVerticalMargin: CGFloat = 4
        /// The sticker keyboard's fixed height (KT:6319, `cometchat_296dp`).
        static let stickerKeyboardHeight: CGFloat = 296
    }

    func buildComposerUI() {
        clipsToBounds = false
        glassView.translatesAutoresizingMaskIntoConstraints = false
        glassView.isUserInteractionEnabled = false
        glassView.isHidden = true
        addSubview(glassView)
        // The background's reach into the bottom safe area, which `layoutSubviews` measures and
        // both of these carry. It is nothing until the composer is in a host that has one.
        bottomEdgeView.translatesAutoresizingMaskIntoConstraints = false
        bottomEdgeView.isUserInteractionEnabled = false
        addSubview(bottomEdgeView)

        // v5's container (CCMC:77-84, 520-540): the regions with no spacing between them, 8 at
        // the sides and below the box (spec 1.5, 1.6); the sticker keyboard below all of it,
        // full width, with no margin (spec 18.1).
        containerStack.axis = .vertical
        containerStack.spacing = 0
        containerStack.translatesAutoresizingMaskIntoConstraints = false
        containerStack.isLayoutMarginsRelativeArrangement = true
        containerStack.directionalLayoutMargins = .init(top: 0, leading: Metrics.boxInset,
                                                        bottom: Metrics.boxInset, trailing: Metrics.boxInset)
        rootStack.axis = .vertical
        rootStack.spacing = 0
        rootStack.translatesAutoresizingMaskIntoConstraints = false
        rootStack.addArrangedSubview(containerStack)
        rootStack.addArrangedSubview(bottomPanel)
        addSubview(rootStack)
        bottomEdgeHeight = bottomEdgeView.heightAnchor.constraint(equalToConstant: 0)
        NSLayoutConstraint.activate([
            // The glass card: the container's regions within v5's box inset (ENG-40950).
            glassView.topAnchor.constraint(equalTo: containerStack.topAnchor),
            glassView.leadingAnchor.constraint(equalTo: containerStack.leadingAnchor, constant: Metrics.boxInset),
            glassView.trailingAnchor.constraint(equalTo: containerStack.trailingAnchor, constant: -Metrics.boxInset),
            glassView.bottomAnchor.constraint(equalTo: containerStack.bottomAnchor, constant: -Metrics.boxInset),
            bottomEdgeView.topAnchor.constraint(equalTo: bottomAnchor),
            bottomEdgeView.leadingAnchor.constraint(equalTo: leadingAnchor),
            bottomEdgeView.trailingAnchor.constraint(equalTo: trailingAnchor),
            bottomEdgeHeight,
            rootStack.topAnchor.constraint(equalTo: topAnchor),
            rootStack.leadingAnchor.constraint(equalTo: leadingAnchor),
            rootStack.trailingAnchor.constraint(equalTo: trailingAnchor),
            rootStack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        headerViewContainer.isHidden = true
        suggestionListContainer.isHidden = true
        infoPanel.isHidden = true
        recorderContainer.isHidden = true
        footerViewContainer.isHidden = true
        bottomPanel.isHidden = true
        bottomPanel.clipsToBounds = true
        bottomPanelHeight = bottomPanel.heightAnchor.constraint(equalToConstant: Metrics.stickerKeyboardHeight)
        bottomPanelHeight.isActive = true
        headerViewContainer.accessibilityIdentifier = "cometchat.composer.header"
        footerViewContainer.accessibilityIdentifier = "cometchat.composer.footer"
        bottomPanel.accessibilityIdentifier = "cometchat.composer.bottomPanel"

        // The suggestions and the info row carry v5's own 4 above and below (the 8 at the
        // sides is the stack's).
        suggestionListView.translatesAutoresizingMaskIntoConstraints = false
        suggestionListContainer.addSubview(suggestionListView)
        infoPanel.translatesAutoresizingMaskIntoConstraints = false
        infoPanelContainer.addSubview(infoPanel)
        infoPanelContainer.isHidden = true
        infoPanel.onVisibilityChange = { [weak self] hidden in
            self?.infoPanelContainer.isHidden = hidden
            self?.invalidateIntrinsicContentSize()
        }
        // Their sides: the container's 8 in `.multiLine`; `.singleLine` has no container margin,
        // so they take the 8 themselves (`applyRowGeometry`).
        regionSideConstraints = [
            suggestionListView.leadingAnchor.constraint(equalTo: suggestionListContainer.leadingAnchor),
            suggestionListContainer.trailingAnchor.constraint(equalTo: suggestionListView.trailingAnchor),
            infoPanel.leadingAnchor.constraint(equalTo: infoPanelContainer.leadingAnchor),
            infoPanelContainer.trailingAnchor.constraint(equalTo: infoPanel.trailingAnchor),
        ]
        NSLayoutConstraint.activate(regionSideConstraints + [
            suggestionListView.topAnchor.constraint(equalTo: suggestionListContainer.topAnchor,
                                                    constant: Metrics.regionVerticalMargin),
            suggestionListView.bottomAnchor.constraint(equalTo: suggestionListContainer.bottomAnchor,
                                                       constant: -Metrics.regionVerticalMargin),
            infoPanel.topAnchor.constraint(equalTo: infoPanelContainer.topAnchor, constant: Metrics.regionVerticalMargin),
            infoPanel.bottomAnchor.constraint(equalTo: infoPanelContainer.bottomAnchor,
                                              constant: -Metrics.regionVerticalMargin),
        ])

        for view in [headerViewContainer, suggestionListContainer, infoPanelContainer, composeBox, recorderContainer,
                     footerViewContainer] {
            containerStack.addArrangedSubview(view)
        }

        buildComposeBox()
    }

    private func buildComposeBox() {
        composeBox.clipsToBounds = true
        composeBoxStack.axis = .vertical
        composeBoxStack.translatesAutoresizingMaskIntoConstraints = false
        composeBox.addSubview(composeBoxStack)
        NSLayoutConstraint.activate([
            composeBoxStack.topAnchor.constraint(equalTo: composeBox.topAnchor),
            composeBoxStack.leadingAnchor.constraint(equalTo: composeBox.leadingAnchor),
            composeBoxStack.trailingAnchor.constraint(equalTo: composeBox.trailingAnchor),
            composeBoxStack.bottomAnchor.constraint(equalTo: composeBox.bottomAnchor),
        ])

        editPreviewView.isHidden = true
        messagePreviewView.isHidden = true
        editPreviewView.onClose = { [weak self] in self?.exitEditMode() }
        messagePreviewView.onClose = { [weak self] in self?.exitReplyMode() }

        // The input row: [attachment] [text stickers] [AI mic] [send] — in `.singleLine` each
        // group in its shape, `[+] [text … sticker] [mic] [send]` (ENG-57383, ENG-57724). Its
        // spacing, margins and alignment are the layout's (`applyRowGeometry`).
        inputRowStack.axis = .horizontal
        inputRowStack.translatesAutoresizingMaskIntoConstraints = false
        inputRowStack.isLayoutMarginsRelativeArrangement = true
        inputRow.addSubview(inputRowStack)
        NSLayoutConstraint.activate([
            inputRowStack.topAnchor.constraint(equalTo: inputRow.topAnchor),
            inputRowStack.leadingAnchor.constraint(equalTo: inputRow.leadingAnchor),
            inputRowStack.trailingAnchor.constraint(equalTo: inputRow.trailingAnchor),
            inputRowStack.bottomAnchor.constraint(equalTo: inputRow.bottomAnchor),
            inputRowMinHeight,
        ])

        let circle = ComposerShapeMetrics.circleSize
        secondaryButtonContainer.axis = .horizontal
        secondaryButtonContainer.alignment = .center
        configureIconButton(attachmentButton, id: "cometchat.composer.attachment", singleLine: circle)
        secondaryButtonContainer.addArrangedSubview(attachmentButton)
        separatorView.isHidden = true
        separatorView.widthAnchor.constraint(equalToConstant: 0).isActive = true

        // The input capsule's content (ENG-57724): the text, then the sticker button, a 40-pt
        // square flush with the capsule's trailing edge — both on the last line as the text grows.
        // `.multiLine` hides the button and keeps the text alone.
        inputContentStack.axis = .horizontal
        inputContentStack.alignment = .bottom
        configureIconButton(stickersButton, id: "cometchat.composer.stickers",
                            singleLine: ComposerShapeMetrics.stickerButtonSize)
        inputContentStack.addArrangedSubview(textView)
        inputContentStack.addArrangedSubview(stickersButton)
        inputContentStack.outsetButton = stickersButton
        inputContentStack.buttonHitOutset = ComposerShapeMetrics.hitOutset(for: ComposerShapeMetrics.stickerButtonSize)

        // The mic in its 40-pt circle; the AI button, when shown, 40 wide before it — the
        // circle is then a pill (ENG-57724).
        auxiliaryButtonContainer.axis = .horizontal
        auxiliaryButtonContainer.alignment = .center
        configureIconButton(aiButton, id: "cometchat.composer.ai", size: Metrics.aiButtonSize, singleLine: circle)
        configureIconButton(microphoneButton, id: "cometchat.composer.microphone", singleLine: circle)
        aiButton.isHidden = true
        for b in [aiButton, microphoneButton] { auxiliaryButtonContainer.addArrangedSubview(b) }

        sendButtonContainer.axis = .horizontal
        sendButtonContainer.alignment = .center
        configureSendButton(sendButton, id: "cometchat.composer.send", singleLine: circle)
        sendButtonContainer.addArrangedSubview(sendButton)
        configureSendButtonGlass(sendButtonGlass, behind: sendButton, in: sendButtonContainer)

        // The shapes (ENG-57383): each holds its group, so the views keep their places (D2).
        let outset = ComposerShapeMetrics.hitOutset(for: circle)
        for shape in [attachmentShape, pillShape, sendShape, inputShape] { shape.hitOutset = outset }
        attachmentShape.isInteractiveGlass = true
        pillShape.isInteractiveGlass = true
        for view in [attachmentShape, separatorView, inputShape, pillShape, sendShape] {
            inputRowStack.addArrangedSubview(view)
        }
        textView.setContentHuggingPriority(.defaultLow, for: .horizontal)
        inputShape.setContentHuggingPriority(.defaultLow, for: .horizontal)
        // A custom send view keeps its own width: it hugs it, and the input gives way.
        sendShape.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        singleLineConstraints = [
            inputShape.heightAnchor.constraint(greaterThanOrEqualToConstant: ComposerShapeMetrics.inputMinHeight),
            // The text fills the capsule's resting 40 pt, as it did before the sticker joined it.
            textView.heightAnchor.constraint(greaterThanOrEqualToConstant: ComposerShapeMetrics.inputMinHeight),
            pillShape.heightAnchor.constraint(greaterThanOrEqualToConstant: circle),
            // At least the circle round a narrow custom auxiliary view — below required, so the
            // row's collapse of a hidden mic circle never fights it.
            pillShape.widthAnchor.constraint(greaterThanOrEqualToConstant: circle).withPriority(UILayoutPriority(999)),
            sendShape.widthAnchor.constraint(greaterThanOrEqualToConstant: circle),
            sendShape.heightAnchor.constraint(equalToConstant: circle),
            toolbarShape.leadingAnchor.constraint(equalTo: toolbarRegion.leadingAnchor,
                                                  constant: ComposerShapeMetrics.sideMargin),
            toolbarShape.trailingAnchor.constraint(equalTo: toolbarRegion.trailingAnchor,
                                                   constant: -ComposerShapeMetrics.sideMargin),
            // Below required, so the stack's collapse of the hidden region never fights the capsule.
            toolbarShape.topAnchor.constraint(equalTo: toolbarRegion.topAnchor).withPriority(UILayoutPriority(999)),
            toolbarShape.bottomAnchor.constraint(equalTo: toolbarRegion.bottomAnchor,
                                                 constant: -ComposerShapeMetrics.shapeSpacing)
                .withPriority(UILayoutPriority(999)),
        ]

        // The toolbar draws its own border all round (spec 10.2): no hairline above it. In
        // `.singleLine` it sits in its capsule, in `toolbarRegion`, below the input row, and shows
        // while the input has focus (ENG-57383).
        toolbarInputSeparator.isHidden = true
        toolbarInputSeparator.heightAnchor.constraint(equalToConstant: 1).isActive = true
        richTextToolbar.accessibilityIdentifier = "cometchat.composer.toolbar"
        toolbarRegion.isHidden = true
        toolbarRegion.clipsToBounds = false
        toolbarRegion.accessibilityIdentifier = "cometchat.composer.toolbarRegion"
        toolbarRegion.addSubview(toolbarShape)

        multilineRow2Separator.isHidden = true
        multilineRow2Separator.heightAnchor.constraint(equalToConstant: 1).isActive = true
        multilineRow2.isHidden = true
        buildMultilineRow()

        attachmentTray.isHidden = true

        // `.singleLine` puts the tray above the input row, `.multiLine` below it (`placeAttachmentTray`).
        for view in [editPreviewView, messagePreviewView, attachmentTray, inputRow, toolbarInputSeparator,
                     toolbarRegion, multilineRow2Separator, multilineRow2] {
            composeBoxStack.addArrangedSubview(view)
        }
        composeBoxStack.setCustomSpacing(0, after: inputRow)
        applyRowGeometry()
    }

    /// The input row and the regions around it for the layout (ENG-57383): `.singleLine`'s
    /// shapes, 8 apart and 12 from the edges, bottom-aligned; `.multiLine`'s row as before.
    func applyRowGeometry() {
        let singleLine = layoutMode == .singleLine
        for (constraint, single, multi) in rowButtonSizes { constraint.constant = singleLine ? single : multi }
        // `.singleLine`'s shapes keep their own 12 from the edges, so the container adds none.
        containerStack.directionalLayoutMargins = singleLine
            ? .zero
            : .init(top: 0, leading: Metrics.boxInset, bottom: Metrics.boxInset, trailing: Metrics.boxInset)
        for c in regionSideConstraints { c.constant = singleLine ? Metrics.boxInset : 0 }
        if sendCircleWidthConstraint == nil {
            sendCircleWidthConstraint = sendShape.widthAnchor.constraint(equalToConstant: ComposerShapeMetrics.circleSize)
            let custom = sendShape.widthAnchor.constraint(equalToConstant: ComposerShapeMetrics.circleSize)
            custom.priority = UILayoutPriority(UILayoutPriority.defaultLow.rawValue + 10)
            sendCustomWidthConstraint = custom
        }
        // Only the default send button is the circle; a custom one keeps its own width.
        sendCircleWidthConstraint?.isActive = singleLine && sendButtonViewListener == nil
        sendCustomWidthConstraint?.isActive = singleLine && sendButtonViewListener != nil
        if singleLine {
            NSLayoutConstraint.activate(singleLineConstraints)
            inputRowStack.spacing = ComposerShapeMetrics.shapeSpacing
            inputRowStack.alignment = .bottom
            inputRowStack.directionalLayoutMargins = .init(top: ComposerShapeMetrics.shapeSpacing,
                                                           leading: ComposerShapeMetrics.sideMargin,
                                                           bottom: ComposerShapeMetrics.shapeSpacing,
                                                           trailing: ComposerShapeMetrics.sideMargin)
            auxiliaryButtonContainer.spacing = 0
            inputContentStack.spacing = ComposerShapeMetrics.inputStickerSpacing
        } else {
            NSLayoutConstraint.deactivate(singleLineConstraints)
            inputRowStack.spacing = Metrics.spacing
            inputRowStack.alignment = textView.lineCount > 1 ? .bottom : .center
            inputRowStack.directionalLayoutMargins = .init(top: 4, leading: Metrics.rowHorizontalPadding,
                                                           bottom: 4, trailing: Metrics.rowHorizontalPadding)
            auxiliaryButtonContainer.spacing = Metrics.spacing
            inputContentStack.spacing = 0
            toolbarRegion.isHidden = true
        }
        applyInputInsets()
        // The custom auxiliary view keeps 8 from the shape's ends (SwiftUI's `AuxiliarySlotCircle`).
        let slotInset: CGFloat = singleLine && auxiliaryButtonViewListener != nil ? ComposerShapeMetrics.shapeSpacing : 0
        pillShape.contentInsets = .init(top: 0, leading: slotInset, bottom: 0, trailing: slotInset)
        richTextToolbar.isInCapsule = singleLine
        richTextToolbar.isHidden = !singleLine
        for button in [attachmentButton, stickersButton, aiButton, microphoneButton] {
            button.glyphSide = singleLine ? ComposerShapeMetrics.glyphSize : nil
        }
        placeAttachmentTray()
    }

    /// The tray above the input row in `.singleLine` (ENG-57383 §3), below it in `.multiLine`.
    /// Moving it leaves the text view where it is (D2).
    func placeAttachmentTray() {
        let arranged = composeBoxStack.arrangedSubviews
        guard let row = arranged.firstIndex(of: inputRow), let tray = arranged.firstIndex(of: attachmentTray) else { return }
        let wantsAbove = layoutMode == .singleLine
        guard (tray < row) != wantsAbove else { return }
        composeBoxStack.removeArrangedSubview(attachmentTray)
        let rowIndex = composeBoxStack.arrangedSubviews.firstIndex(of: inputRow) ?? 0
        composeBoxStack.insertArrangedSubview(attachmentTray, at: wantsAbove ? rowIndex : rowIndex + 1)
    }

    /// Each shape shown with the group it holds — the containers are what the visibility rules
    /// hide, as before. No mic (and no AI button): no mic circle. The input capsule's insets
    /// follow its sticker button.
    func syncShapeVisibility() {
        attachmentShape.isHidden = secondaryButtonContainer.isHidden
        pillShape.isHidden = auxiliaryButtonContainer.isHidden
        sendShape.isHidden = sendButtonContainer.isHidden
        applyInputInsets()
    }

    /// The input capsule's content insets (ENG-57724): the text 14 from the leading edge; the
    /// sticker button flush with the trailing edge, 4 after the text (the content's spacing) —
    /// with the button hidden, the text 14 from the trailing edge. `.multiLine` draws no capsule.
    func applyInputInsets() {
        guard layoutMode == .singleLine else {
            inputShape.contentInsets = .zero
            return
        }
        inputShape.contentInsets = .init(top: 0, leading: ComposerShapeMetrics.inputLeadingInset, bottom: 0,
                                         trailing: stickersButton.isHidden ? ComposerShapeMetrics.inputTrailingInset : 0)
    }

    /// v5's regular composer's bottom row (MC5:560-605): `[attachment] [mic] [sticker] [Aa] … [send]`,
    /// 48 high, 12 at the sides, 16 between the buttons (spec 9.4), or the formatting toolbar
    /// with its close button in the same 48 (9.6). The View toolkit's row has no AI button
    /// (`cometchat_message_composer.xml:604-677`), so none is added here — a control is behaviour.
    private func buildMultilineRow() {
        multilineButtonsGroup.axis = .horizontal
        multilineButtonsGroup.alignment = .center
        multilineButtonsGroup.spacing = Metrics.multilineSpacing
        multilineButtonsGroup.translatesAutoresizingMaskIntoConstraints = false
        multilineButtonsGroup.isLayoutMarginsRelativeArrangement = true
        multilineButtonsGroup.directionalLayoutMargins = .init(top: 0, leading: Metrics.rowHorizontalPadding,
                                                               bottom: 0, trailing: Metrics.rowHorizontalPadding)
        multilineRow2.heightAnchor.constraint(equalToConstant: Metrics.multilineRowHeight).isActive = true
        configureIconButton(multilineAttachmentButton, id: "cometchat.composer.multiline.attachment")
        configureIconButton(multilineMicrophoneButton, id: "cometchat.composer.multiline.microphone")
        configureIconButton(multilineStickerButton, id: "cometchat.composer.multiline.stickers")
        configureIconButton(multilineFormattingToggle, id: "cometchat.composer.multiline.formatting")
        configureSendButton(multilineSendButton, id: "cometchat.composer.multiline.send")
        let spacer = UIView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        for v in [multilineAttachmentButton, multilineMicrophoneButton, multilineStickerButton,
                  multilineFormattingToggle, spacer, multilineSendButton] {
            multilineButtonsGroup.addArrangedSubview(v)
        }
        configureSendButtonGlass(multilineSendButtonGlass, behind: multilineSendButton,
                                 in: multilineButtonsGroup)
        multilineToolbar.translatesAutoresizingMaskIntoConstraints = false
        multilineToolbar.isHidden = true
        multilineRow2.addSubview(multilineButtonsGroup)
        multilineRow2.addSubview(multilineToolbar)
        NSLayoutConstraint.activate([
            multilineButtonsGroup.topAnchor.constraint(equalTo: multilineRow2.topAnchor),
            multilineButtonsGroup.leadingAnchor.constraint(equalTo: multilineRow2.leadingAnchor),
            multilineButtonsGroup.trailingAnchor.constraint(equalTo: multilineRow2.trailingAnchor),
            multilineButtonsGroup.bottomAnchor.constraint(equalTo: multilineRow2.bottomAnchor).withPriority(.defaultHigh),
            multilineToolbar.topAnchor.constraint(equalTo: multilineRow2.topAnchor),
            multilineToolbar.leadingAnchor.constraint(equalTo: multilineRow2.leadingAnchor),
            multilineToolbar.trailingAnchor.constraint(equalTo: multilineRow2.trailingAnchor),
            multilineToolbar.bottomAnchor.constraint(equalTo: multilineRow2.bottomAnchor).withPriority(.defaultHigh),
        ])
    }

    /// A button that draws its glyph at the glyph's own size, centred — v5 never scales them
    /// (CCMC:167-185; spec 4.2, 7.3). A single-line row button takes `singleLine` in that layout.
    private func configureIconButton(_ button: UIButton, id: String, size: CGFloat = Metrics.iconSize,
                                     singleLine: CGFloat? = nil) {
        button.translatesAutoresizingMaskIntoConstraints = false
        button.accessibilityIdentifier = id
        button.imageView?.contentMode = .center
        let width = button.widthAnchor.constraint(equalToConstant: size)
        let height = button.heightAnchor.constraint(equalToConstant: size)
        NSLayoutConstraint.activate([width, height])
        if let singleLine {
            rowButtonSizes += [(width, singleLine, size), (height, singleLine, size)]
        }
        // A 44 pt target around the 24 pt glyph.
        button.setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    /// Pins `glass` behind `button`, as a sibling: a circle the size of the disc that never
    /// takes a touch (the button does, on both paths) — the new-message indicator's arrangement
    /// (`CometChatMessageList.swift:440-446`).
    private func configureSendButtonGlass(_ glass: UIVisualEffectView, behind button: UIButton,
                                          in parent: UIView) {
        glass.translatesAutoresizingMaskIntoConstraints = false
        glass.isUserInteractionEnabled = false
        glass.isHidden = true
        glass.layer.cornerRadius = Metrics.sendSize / 2
        glass.clipsToBounds = true
        parent.addSubview(glass)
        parent.sendSubviewToBack(glass)
        NSLayoutConstraint.activate([
            glass.centerXAnchor.constraint(equalTo: button.centerXAnchor),
            glass.centerYAnchor.constraint(equalTo: button.centerYAnchor),
            glass.widthAnchor.constraint(equalTo: button.widthAnchor),
            glass.heightAnchor.constraint(equalTo: button.heightAnchor),
        ])
    }

    private func configureSendButton(_ button: UIButton, id: String, singleLine: CGFloat? = nil) {
        button.translatesAutoresizingMaskIntoConstraints = false
        button.accessibilityIdentifier = id
        button.layer.cornerRadius = Metrics.sendSize / 2
        button.clipsToBounds = true
        // `cc-send` at its own 17 × 14, unscaled (CCMC:714; spec 8.2); an image larger than the
        // button — `cc-ai-stop`'s 40-pt viewport — fitted into it, as v5's `UIButton` fits one
        // (spec 8.5: the stop square 9.6 pt).
        button.imageView?.contentMode = .scaleAspectFit
        let width = button.widthAnchor.constraint(equalToConstant: Metrics.sendSize)
        let height = button.heightAnchor.constraint(equalToConstant: Metrics.sendSize)
        NSLayoutConstraint.activate([width, height])
        if let singleLine {
            rowButtonSizes += [(width, singleLine, Metrics.sendSize), (height, singleLine, Metrics.sendSize)]
        }
        button.setContentCompressionResistancePriority(.required, for: .horizontal)
    }

    // MARK: - Style (KT:880-977)

    /// Whether the composer's chrome is Liquid Glass — **the container's own answer**, not a
    /// second call to the gate: `applyStyle` below asks
    /// `GlassRendering.isMaterial(renderPath:reduceTransparency:)` once and shows or hides
    /// `glassView` by it, so this reads that one decision back. Surfaces created after
    /// `applyStyle` has run (the inline recorder) use it, which is why they can never disagree
    /// with the container (spec §4.25).
    ///
    /// `.singleLine` has no container (ENG-57383): each shape is the surface, and this is still
    /// that one answer, which the shapes read.
    var chromeIsMaterial: Bool { isChromeMaterial }

    func applyStyle() {
        let s = style
        let t = theme
        // Container — chrome: glass on iOS 26 unless Reduce Transparency (D7). On the fallback
        // path v5's `background3`, `background2` in dark (CMCS:14-17; spec 1.1).
        let gate = GlassRendering.isMaterial(renderPath: renderPath,
                                             reduceTransparency: UIAccessibility.isReduceTransparencyEnabled)
        let material: Bool
        if #available(iOS 26.0, *) { material = gate } else { material = false }
        isChromeMaterial = material
        let singleLine = layoutMode == .singleLine
        // The regions drawn over the container's material on the glass path — the info row, the
        // suggestions, the recorder — have no container behind them in `.singleLine`, so they keep
        // their own opaque fills there (ENG-57383).
        let regionsOnGlass = material && !singleLine
        // On the fallback path the container's background runs past the composer's own bottom edge
        // into the bottom safe area (`layoutSubviews`), continued by `bottomEdgeView` — v5 reached
        // the screen's edge by being pinned to it (`MessagesVC.swift:311`, origin/master-v5). On the
        // glass path the composer is a floating card inset 8 pt left, right and bottom, and nothing
        // reaches (ENG-40950); SwiftUI's `ComposerGlassCard` is the same card.
        // `.singleLine` (ENG-57383): no container at all — the shapes float over the conversation.
        let boxRadius = Self.multilineComposeBoxRadius(s.composeBoxCornerRadius)
        if singleLine {
            glassView.effect = nil
            glassView.isHidden = true
            backgroundColor = .clear
            bottomEdgeView.backgroundColor = .clear
        } else if material, #available(iOS 26.0, *) {
            glassView.effect = UIGlassEffect()
            glassView.isHidden = false
            backgroundColor = .clear
            bottomEdgeView.backgroundColor = .clear
        } else {
            glassView.effect = nil
            glassView.isHidden = true
            backgroundColor = s.backgroundColor ?? Self.containerBackground(t)
            bottomEdgeView.backgroundColor = backgroundColor
        }
        layer.cornerRadius = singleLine ? 0 : max(s.cornerRadius, 0)
        // The card takes the compose box's corner — it stands in the box's place.
        glassView.layer.cornerRadius = boxRadius
        glassView.clipsToBounds = boxRadius > 0
        setNeedsLayout()
        layer.borderWidth = singleLine ? 0 : s.borderWidth
        layer.borderColor = (s.borderColor ?? .clear).resolvedColor(with: traitCollection).cgColor

        // Compose box — chrome since D7 was amended (Ashfaq, 2026-10-05): the whole composer is
        // glass on iOS 26. It takes no `UIGlassEffect` of its own — the composer is ONE material,
        // `glassView` above, and a second one here would be glass on glass — so on the glass path
        // the box drops its fill and that material shows through the field, which is what makes
        // the message content visible behind the text view (spec §4.25). Since §4.25a the outline
        // and the radius go with it: on device the 1-pt `strokeDefault` box read as a rounded,
        // bordered plate inset from the screen edges sitting on the composer's glass, and the
        // owner asked twice for that layer to go — the container's material is the composer's only
        // surface, edge to edge. On the fallback path, under Reduce Transparency and on iOS 18–25
        // the style's colour, v5's `background1`, its outline and its r8 are drawn exactly as before.
        // `.singleLine`: the input capsule takes the `composeBox…` values instead; the box draws nothing.
        let boxClear = material || singleLine
        composeBox.backgroundColor = boxClear ? .clear : (s.composeBoxBackgroundColor ?? t.background1)
        composeBox.layer.borderColor = (s.composeBoxBorderColor ?? t.strokeDefault).resolvedColor(with: traitCollection).cgColor
        composeBox.layer.borderWidth = boxClear ? 0 : s.composeBoxBorderWidth
        composeBox.layer.cornerRadius = boxClear ? 0 : boxRadius
        composeBox.clipsToBounds = !singleLine

        // Separators. The two rules drawn INSIDE the box — above the rich-text toolbar and above
        // the multi-line second row — are the "divider line between the input row and the
        // rich-text toolbar" the same instruction removed, so they are clear on the glass path
        // (spec §4.25a). `separatorView` is the input row's own 0-width spacer and is unaffected.
        let separator = s.composerSeparatorColor ?? t.strokeLight
        separatorView.backgroundColor = separator
        for v in [toolbarInputSeparator, multilineRow2Separator] {
            v.backgroundColor = material ? .clear : separator
        }
        // The toolbar's border is the separator colour (v5 RTTS:15-16 `borderColorLight`; spec
        // 10.2); its group dividers are v5's own `neutral400` (RTTS:34-36; 10.11). The border is
        // a full rectangle inside the box, so it drops with the box's outline (§4.25a); the group
        // dividers stay — they separate B/I/U from the link and list groups.
        richTextToolbar.borderColor = material ? .clear : separator
        multilineToolbar.borderColor = material ? .clear : separator
        richTextToolbar.separatorColor = t.neutral400
        multilineToolbar.separatorColor = t.neutral400

        // Buttons — v5's assets and SF Symbols, drawn at their own size (spec 4–7, 9).
        let secondary = t.iconTintSecondary
        // `.singleLine`'s `+` circle draws `plus`; the `.multiLine` row v5's `plus.circle`.
        attachmentButton.setImage((s.attachmentImage ?? UIImage(systemName: singleLine ? "plus" : "plus.circle"))?
            .withRenderingMode(.alwaysTemplate), for: .normal)
        attachmentButton.tintColor = s.attachmentImageTint ?? secondary
        microphoneButton.setImage((s.voiceRecordingImage ?? UIImage(systemName: "mic"))?
            .withRenderingMode(.alwaysTemplate), for: .normal)
        microphoneButton.tintColor = s.voiceRecordingImageTint ?? secondary
        aiButton.setImage((s.aiImage ?? CometChatAsset.ai.uiImage).withRenderingMode(.alwaysTemplate), for: .normal)
        aiButton.tintColor = s.aiImageTint ?? secondary
        updateStickerButtonVisualState()
        // Multi-line row: the single-line tints mirrored (KT:920-924).
        multilineAttachmentButton.setImage(attachmentButton.image(for: .normal), for: .normal)
        multilineAttachmentButton.tintColor = attachmentButton.tintColor
        multilineMicrophoneButton.setImage(microphoneButton.image(for: .normal), for: .normal)
        multilineMicrophoneButton.tintColor = microphoneButton.tintColor
        multilineFormattingToggle.setImage((s.richTextToolbarToggleIcon ?? CometChatAsset.richTextToggle.uiImage)
            .withRenderingMode(.alwaysTemplate), for: .normal)
        updateFormattingToggleTint()
        multilineToolbar.setCloseIcon(s.formattingToolbarCloseIcon ?? CometChatAsset.close.uiImage)
        multilineToolbar.closeTint = s.formattingToolbarCloseIconTint ?? secondary

        // The inactive icon is set once here; the next state change replaces it (KT:927).
        if let inactive = s.sendButtonInactiveIcon {
            sendButton.setImage(inactive.withRenderingMode(.alwaysTemplate), for: .normal)
        }

        // Previews — v5's `MessagePreviewView` (edit, MCS:23-73) and `CometChatMessagePreview`
        // (reply, MPS:12-29; CMP:31-200) (spec 12).
        // Previews (states 6–8), the info row and the recorder are surfaces inside the composer
        // too: cleared on the glass path, v5's colours on every other (spec §4.25). Their
        // borders, and the reply preview's `strokeHighlight` quote bar, stay on both paths.
        editPreviewView.applyStyle(
            background: material ? .clear : (s.editPreviewBackgroundColor ?? t.background3),
            borderColor: s.editPreviewBorderColor ?? t.strokeLight, borderWidth: s.editPreviewBorderWidth,
            cornerRadius: s.editPreviewCornerRadius, barColor: nil,
            titleColor: s.editPreviewTitleTextColor ?? t.textPrimary,
            titleFont: s.editPreviewTitleTextFont ?? t.bodyRegular,
            messageColor: s.editPreviewMessageTextColor ?? t.textSecondary,
            messageFont: s.editPreviewMessageTextFont ?? t.caption1Regular,
            closeIcon: s.editPreviewCloseIcon, closeTint: s.editPreviewCloseIconTint ?? t.iconTintHighlight,
            typeIconTint: secondary)
        messagePreviewView.applyStyle(
            background: material ? .clear : (s.previewBackgroundColor ?? t.background3),
            borderColor: s.previewBorderColor ?? t.strokeLight, borderWidth: s.previewBorderWidth,
            cornerRadius: s.previewCornerRadius, barColor: s.messagePreviewSeparatorColor ?? t.strokeHighlight,
            titleColor: s.previewTitleColor ?? t.textHighlight,
            titleFont: s.previewTitleFont ?? t.caption1Medium,
            messageColor: s.previewMessageColor ?? t.textSecondary,
            messageFont: s.previewMessageFont ?? t.caption1Regular,
            closeIcon: s.previewCloseIcon, closeTint: s.previewCloseIconTint ?? secondary,
            typeIconTint: secondary)

        // Input (KT:961-963; v5 CMCS:30-33, RTFM:176-188, CCMC:2868).
        var appearance = textView.appearance
        // The theme's token is already scaled (CometChatTypeScale); scaling it again throws.
        // Only a custom font that has not been through UIFontMetrics is scaled (spec 3.1).
        appearance.font = s.textFieldFont.map { CometChatTypeScale.scaledIfNeeded($0) } ?? t.bodyRegular
        appearance.placeholderFont = s.placeholderFont.map { CometChatTypeScale.scaledIfNeeded($0) }
        appearance.textColor = s.textFieldColor ?? t.textPrimary
        appearance.placeholderColor = s.placeholderColor ?? t.textTertiary
        appearance.inlineCodeTextColor = t.extendedPrimary700
        appearance.inlineCodeBackgroundColor = t.neutral300
        appearance.inlineCodeBorderColor = .clear
        appearance.codeBlockTextColor = t.neutral900
        appearance.codeBlockBackgroundColor = t.composerConstant(.composerCodeBlockBackground)
        appearance.codeBlockBorderColor = t.composerConstant(.composerCodeBlockBorder)
        appearance.linkColor = t.composerConstant(.composerDraftLink)
        appearance.markerColor = t.textPrimary
        appearance.blockquoteBarColor = t.primary
        appearance.isRightToLeft = effectiveUserInterfaceLayoutDirection == .rightToLeft
        textView.appearance = appearance
        textView.placeholderLabel.text = placeholderText
        textView.accessibilityLabel = placeholderText

        // Toolbar (KT:966-970; v5 RTTS:14-31).
        let toolbar = s.richTextToolbarStyle
        let icon = toolbar.iconTintColor ?? t.iconTintSecondary
        // Spec §4.25 as extended (Ashfaq, 2026-10-05): the toolbar is a surface inside the
        // composer, so on the glass path it drops its fill and `glassView`'s one material shows
        // through the glyph row. `material` is the container's own answer, computed once above —
        // never a second call to the gate. The border and the `neutral400` dividers stay, and
        // the active chip is untouched pending the owner's choice (§6.3 row 32).
        let toolbarColors = ComposerFormatToolbar.Colors(
            background: material ? .clear : (toolbar.backgroundColor ?? t.background2),
            icon: icon,
            activeIcon: toolbar.activeIconTintColor ?? t.neutral900,
            activeBackground: toolbar.activeButtonBackgroundColor ?? t.neutral300,
            // A disabled format is the normal tint at 0.3 (RTT:269-340; spec 10.10).
            disabledIcon: icon)
        richTextToolbar.colors = toolbarColors
        multilineToolbar.colors = toolbarColors
        multilineRow2.backgroundColor = .clear

        infoPanel.applyStyle(s, theme: t, chromeIsMaterial: regionsOnGlass)
        suggestionListView.theme = t
        suggestionListView.style = suggestionsStyle
        // The card is drawn inside the container, so it is a cleared cut-out on the glass path
        // rather than a second material. Set before `applyStyle()` and stored, so the two other
        // callers (`initSuggestionList`, the `suggestionsStyle` setter) keep the same answer.
        // Its border, r16 and v5's black-10 % shadow stay.
        suggestionListView.chromeIsMaterial = regionsOnGlass
        suggestionListView.applyStyle()
        // A recorder only exists while recording; `showInlineRecorder` sets this on the fresh one.
        inlineAudioRecorder?.chromeIsMaterial = regionsOnGlass
        attachmentTray.theme = t

        applyShapeSurfaces()

        updateSendButtonState(KotlinString.isNotBlank(textView.model.string))
        updateButtonVisibility()
    }

    /// `.multiLine`'s compose box corner: `-1`, the unset value, is v5's 8 (ENG-57383 keeps that
    /// layout as it was).
    static func multilineComposeBoxRadius(_ radius: CGFloat) -> CGFloat { radius < 0 ? 8 : radius }

    // MARK: - The `.singleLine` shapes (ENG-57383 §4)

    /// What the style set for the shapes, and only that — UIKit's `-1` and unset sizes are `nil`.
    var shapeStyle: ComposerShapeStyle {
        let s = style
        func set(_ field: MessageComposerStyle.SizeField, _ value: CGFloat) -> CGFloat? {
            s.setSizes.contains(field) ? value : nil
        }
        func radius(_ value: CGFloat) -> CGFloat? { value < 0 ? nil : value }
        typealias O = ComposerShapeStyle.Override
        return ComposerShapeStyle(
            backgroundColor: s.backgroundColor, strokeColor: s.borderColor,
            strokeWidth: set(.borderWidth, s.borderWidth), cornerRadius: radius(s.cornerRadius),
            separatorColor: s.composerSeparatorColor,
            overrides: [
                .input: O(fill: s.composeBoxBackgroundColor, strokeColor: s.composeBoxBorderColor,
                          strokeWidth: set(.composeBoxBorderWidth, s.composeBoxBorderWidth),
                          cornerRadius: radius(s.composeBoxCornerRadius)),
                .sendInactive: O(fill: s.inactiveSendButtonBackgroundColor),
                .sendActive: O(fill: s.activeSendButtonBackgroundColor),
                .agentSendInactive: O(fill: s.inactiveSendButtonBackgroundColor),
                .toolbar: O(fill: s.richTextToolbarStyle.backgroundColor),
            ])
    }

    /// The theme's defaults for the shapes.
    var shapeDefaults: ComposerShapeStyle.Defaults {
        let t = theme
        let scale = traitCollection.displayScale > 0 ? traitCollection.displayScale : (window?.screen.scale ?? 1)
        // v5's send button (`MessageComposerStyle.swift:24-33`, origin/dev-v5): `primaryColor` /
        // `neutralColor300` (ENG-57724).
        return .init(fill: t.background1, stroke: t.strokeDefault,
                     toolbarStroke: style.composerSeparatorColor ?? t.strokeLight, activeSendFill: t.primary,
                     inactiveSendFill: t.neutral300, hairline: ComposerShapeMetrics.hairline(scale: scale))
    }

    /// One shape's surface.
    func shapeSurface(_ shape: ComposerShapeKind) -> ComposerShapeSurface {
        shapeStyle.surface(shape, isMaterial: chromeIsMaterial, defaults: shapeDefaults)
    }

    /// A preview card's surface: its own `editPreview…` / `preview…` fill, outline and corner
    /// first, then the shapes'.
    func cardSurface(edit: Bool) -> ComposerShapeSurface {
        let s = style
        var shapes = shapeStyle
        shapes.overrides[.card] = edit
            ? .init(fill: s.editPreviewBackgroundColor, strokeColor: s.editPreviewBorderColor,
                    strokeWidth: s.setSizes.contains(.editPreviewBorderWidth) ? s.editPreviewBorderWidth : nil,
                    cornerRadius: s.setSizes.contains(.editPreviewCornerRadius) ? s.editPreviewCornerRadius : nil)
            : .init(fill: s.previewBackgroundColor, strokeColor: s.previewBorderColor,
                    strokeWidth: s.setSizes.contains(.previewBorderWidth) ? s.previewBorderWidth : nil,
                    cornerRadius: s.setSizes.contains(.previewCornerRadius) ? s.previewCornerRadius : nil)
        return shapes.surface(.card, isMaterial: chromeIsMaterial, defaults: shapeDefaults)
    }

    /// Draws every shape's surface for the layout — none in `.multiLine`. The send circle's is
    /// its state's (`updateSendButtonState`).
    func applyShapeSurfaces() {
        guard layoutMode == .singleLine else {
            for shape in [attachmentShape, inputShape, pillShape, sendShape, toolbarShape] { shape.surface = nil }
            editPreviewView.applyCard(nil)
            messagePreviewView.applyCard(nil)
            attachmentTray.applyCard(nil)
            return
        }
        // The custom secondary view replaces the circle, not only the glyph (SwiftUI draws it bare).
        attachmentShape.surface = secondaryButtonView == nil ? shapeSurface(.attachment) : nil
        inputShape.surface = shapeSurface(.input)
        pillShape.surface = shapeSurface(.pill)
        toolbarShape.surface = shapeSurface(.toolbar)
        editPreviewView.applyCard(cardSurface(edit: true))
        messagePreviewView.applyCard(cardSurface(edit: false))
        // The tray's card takes the shapes' rule alone: it has no style of its own.
        attachmentTray.applyCard(shapeSurface(.card))
    }

    /// The fallback container: v5's `background3`, and `background2` in dark (CMCS:14-17) —
    /// each a theme token, so overriding either moves it.
    static func containerBackground(_ t: CometChatUIKitTheme) -> UIColor {
        CometChatUIKitTheme.adaptive(light: t.background3, dark: t.background2)
    }

    /// `updateStickerButtonVisualState` (KT:6270-6288): the secondary tint when the keyboard is
    /// closed, primary when it is open. v5 keeps the one `sticker-image` glyph (CCMC:3802;
    /// spec 5.1, 5.2). In `.singleLine` the button sits inside the input capsule, drawn on the
    /// capsule's surface (ENG-57724); in `.multiLine` the row's button takes the same look.
    func updateStickerButtonVisualState() {
        let s = style
        let active = isStickerKeyboardVisible
        let closed = s.stickersImage ?? CometChatAsset.sticker.uiImage
        let icon = active ? (s.stickerActiveIcon ?? closed) : closed
        let tint = active ? (s.stickersActiveImageTint ?? theme.primary) : (s.stickersImageTint ?? theme.iconTintSecondary)
        let image = icon.withRenderingMode(.alwaysTemplate)
        stickersButton.setImage(image, for: .normal)
        multilineStickerButton.setImage(image, for: .normal)
        stickersButton.tintColor = tint
        multilineStickerButton.tintColor = tint
        stickersButton.accessibilityLabel = active ? CometChatStrings.composerCloseStickers : CometChatStrings.composerOpenStickers
        multilineStickerButton.accessibilityLabel = stickersButton.accessibilityLabel
    }
}

extension CometChatUIKitTheme {
    /// A spec §1.3 constant — a v5 literal both toolkits read from Core's table; not
    /// themeable, except `infoDivider`, which follows `neutral900`.
    func composerConstant(_ constant: CometChatPalette.Constant) -> UIColor {
        switch CometChatPalette.definition(of: constant) {
        case .fixed(let pair): return Self.dynamic(pair)
        case .reference(let token): return color(token)
        case .ramp: return .clear  // no constant is a ramp step
        }
    }
}

extension NSLayoutConstraint {
    func withPriority(_ priority: UILayoutPriority) -> NSLayoutConstraint {
        self.priority = priority
        return self
    }
}
