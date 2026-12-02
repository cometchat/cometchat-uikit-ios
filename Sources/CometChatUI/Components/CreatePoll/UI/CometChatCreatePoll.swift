import SwiftUI

// The create-poll form. Behaviour is Compose's `CometChatCreatePoll`
// (`chatuikit-compose/…/createpoll/ui/CometChatCreatePoll.kt` at ff3d94b42, "CPC"):
// a form with no view model — it keeps the question and options itself and hands
// them back through `onSubmitClick`; the host makes the call and feeds
// `isSubmitting` and `errorMessage` back in (createpoll.md §1, §3). Every rule lives
// in `CreatePollForm`; this view only draws it and forwards events.
//
// Appearance is exactly v5's (`Extensions/Polls/CometChatCreatePoll.swift` at
// origin/master-v5, "V5P"; createpoll.md §5): a navigation bar with Cancel on the
// left, the title in the middle and Send on the right, then v5's inset-grouped
// QUESTION and OPTIONS sections, v5's inline error banner under them, and v5's
// "Creating Poll…" progress alert while submitting. Nothing v5-only that Android
// lacks: no delete ✕, no exit confirmation, no "fill in all fields" banner, no Try
// Again dialog.
//
// There is no connected layer: Compose's form has none, so `CometChatSwiftUI`
// re-exports this view unchanged.

/// The create-poll form: a question and up to twelve answers, in v5's layout —
/// Cancel, the title and Send in a navigation bar over QUESTION and OPTIONS
/// sections.
///
/// A form, not a connected component: it keeps its rows itself and hands the
/// question and options to `onSubmitClick`. The host creates the poll and feeds
/// `isSubmitting` and `errorMessage` back in; the form never resets, dismisses
/// or retries on its own.
///
/// - Rows start as two empty options. With two rows, a third is added once both
///   are filled; after that, typing into the last row adds one, up to twelve.
/// - A blank row that loses focus is removed when there are more than two rows
///   and it is not the last. There is no delete button.
/// - Long-press a filled row to drag it; it moves only onto a filled row.
/// - Send is enabled when the question and rows 0 and 1 are non-blank and
///   nothing is submitting.
///
/// ```swift
/// CometChatCreatePoll(isSubmitting: submitting,
///                     errorMessage: error,
///                     onSubmitClick: { question, options in create(question, options) },
///                     onBackPress: { dismiss() })
/// ```
public struct CometChatCreatePoll: View {

    // Style
    let style: CometChatCreatePollStyle
    // Toolbar
    let title: String?
    let hideToolbar: Bool
    // State — controlled by the host (CPC:96-98)
    let isSubmitting: Bool
    let errorMessage: String?
    // Callbacks — the host creates the poll (CPC:99-101)
    let onSubmitClick: ((_ question: String, _ options: [String?]) -> Void)?
    let onBackPress: (() -> Void)?

    /// Compose's local state (CPC:103-110).
    @State var form: CreatePollForm
    /// Whether the form opened with more than two rows — only the storybook's seeded
    /// states do. Compose scrolls to the bottom on its first row count too (CPC:147-156).
    private let opensScrolledToBottom: Bool

    @FocusState private var focusedField: Field?
    @GestureState private var dragGestureLive = false
    @State private var dragStarted = false
    @State private var lastDragTranslation: CGFloat = 0

    enum Field: Hashable {
        case question
        /// Positional, as Compose's un-keyed `forEachIndexed` rows are (CPC:188).
        case option(Int)
    }

    /// Creates an empty form — a question and two empty options.
    ///
    /// - Parameters:
    ///   - style: Sparse overrides; anything unset follows the theme.
    ///   - title: The navigation bar's title; `nil` shows `cometchat_poll`.
    ///   - hideToolbar: Hides the title and Cancel — Android's title row. Send stays:
    ///     it is the form's submit, not part of that row.
    ///   - isSubmitting: Disables Send and shows v5's "Creating Poll…" alert, which
    ///     also keeps the sheet from being dismissed.
    ///   - errorMessage: Shown in v5's error banner under the form.
    ///   - onSubmitClick: The question trimmed, and each non-blank option trimmed at
    ///     its row index — a blank row before a filled one leaves a `nil` gap.
    ///   - onBackPress: Cancel. Cancel can be tapped only when this is set.
    public init(
        style: CometChatCreatePollStyle = .init(),
        title: String? = nil,
        hideToolbar: Bool = false,
        isSubmitting: Bool = false,
        errorMessage: String? = nil,
        onSubmitClick: ((_ question: String, _ options: [String?]) -> Void)? = nil,
        onBackPress: (() -> Void)? = nil
    ) {
        self.init(style: style, title: title, hideToolbar: hideToolbar,
                  isSubmitting: isSubmitting, errorMessage: errorMessage,
                  onSubmitClick: onSubmitClick, onBackPress: onBackPress,
                  form: CreatePollForm())
    }

    /// Seeds the form's local state — for the storybook's filled states only.
    package init(
        style: CometChatCreatePollStyle = .init(),
        title: String? = nil,
        hideToolbar: Bool = false,
        isSubmitting: Bool = false,
        errorMessage: String? = nil,
        onSubmitClick: ((_ question: String, _ options: [String?]) -> Void)? = nil,
        onBackPress: (() -> Void)? = nil,
        form: CreatePollForm
    ) {
        self.style = style; self.title = title; self.hideToolbar = hideToolbar
        self.isSubmitting = isSubmitting; self.errorMessage = errorMessage
        self.onSubmitClick = onSubmitClick; self.onBackPress = onBackPress
        self._form = State(initialValue: form)
        self.opensScrolledToBottom = form.options.count > 2
    }

    @Environment(\.cometChatTheme) var theme
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.cometChatRenderPath) var renderPath
    @Environment(\.displayScale) private var displayScale
    /// Reduce Transparency is half of Core's one glass gate, so the style cannot resolve
    /// without it (`GlassRendering.isMaterial`).
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var resolved: ResolvedCreatePollStyle {
        .init(style, theme: theme, colorScheme: colorScheme, renderPath: renderPath,
              reduceTransparency: reduceTransparency)
    }

    private static let bottomAnchor = "cometchat.createPoll.bottom"

    /// The navigation bar, the scrolling sections, the error banner when there is
    /// a message, and the progress alert while submitting.
    public var body: some View {
        let s = resolved
        VStack(spacing: 0) {
            navigationBar(s)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        sectionHeader(CometChatStrings.question,
                                      font: s.questionTitleTextStyle, color: s.questionTitleTextColor)
                        questionBox(s)
                        // Compose's `cometchat_set_the_answers` in v5's OPTIONS header.
                        sectionHeader(CometChatStrings.setTheAnswers,
                                      font: s.optionTitleTextStyle, color: s.optionTitleTextColor)
                            .padding(.top, 24)
                        optionRows(s)
                        Color.clear.frame(height: 1).id(Self.bottomAnchor)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 16)
                }
                .defaultScrollAnchor(opensScrolledToBottom ? .bottom : .top, for: .initialOffset)
                // CPC:147-156 — scroll to the bottom whenever the row count changes
                // while above two, removals included.
                .onChange(of: form.options.count) { _, count in
                    if count > 2 {
                        withAnimation { proxy.scrollTo(Self.bottomAnchor, anchor: .bottom) }
                    }
                }
            }
            if let errorMessage { errorBanner(errorMessage, s) }
        }
        .background(s.backgroundColor.ignoresSafeArea())
        // v5 rounds and strokes its view (V5P:189-192; spec §5). Nothing by default.
        .modifier(FormFrame(cornerRadius: s.cornerRadius, strokeWidth: s.strokeWidth,
                            strokeColor: s.strokeColor))
        .overlay { if isSubmitting { progressAlert(s) } }
        // v5's alert is modal: the sheet cannot be dismissed under it — Compose's
        // host rule too (MC:2031-2036).
        .interactiveDismissDisabled(isSubmitting)
        // CPC:366-377 — a row's focus loss is what removes a blank row.
        .onChange(of: focusedField) { old, new in
            if case .option(let index)? = old, old != new {
                form.optionLostFocus(at: index)
            }
        }
        .onChange(of: dragGestureLive) { _, live in
            if !live { endDrag() }
        }
    }

    // MARK: - Navigation bar (V5P:220-226)

    @ViewBuilder
    private func navigationBar(_ s: ResolvedCreatePollStyle) -> some View {
        let bar = ZStack {
            if !hideToolbar {
                Text(title ?? CometChatStrings.poll)
                    .font(s.titleTextStyle)
                    .foregroundStyle(s.titleTextColor)
                    .lineLimit(1)
                    .padding(.horizontal, 88)
                    .accessibilityAddTraits(.isHeader)
            }
            HStack(spacing: 0) {
                if !hideToolbar { cancelButton(s) }
                Spacer(minLength: 8)
                sendButton(s)
            }
            .padding(.horizontal, 16)
        }
        .frame(maxWidth: .infinity, minHeight: 44)
        .overlay(alignment: .bottom) {
            // Compose's separator under the title row (CPC:137-140) — hidden with it.
            if !hideToolbar {
                Rectangle().fill(s.separatorColor).frame(height: 1 / displayScale)
            }
        }

        if s.chromeBackgroundIsMaterial {
            // The modifier re-reads the same gate from the environment, so its own opaque
            // branch is unreachable from here; it is handed this style's colour all the same,
            // so the two can never disagree about what the opaque path paints.
            bar.cometChatGlassChrome(opaqueColor: s.backgroundColor)
        } else {
            bar.background(s.backgroundColor)
        }
    }

    private func cancelButton(_ s: ResolvedCreatePollStyle) -> some View {
        Button { onBackPress?() } label: {
            Text(CometChatStrings.cancel)
                .font(s.cancelTextStyle)
                .foregroundStyle(s.backIconTint)
                // A 44-pt target round v5's 16-pt title (the accessibility audit found the
                // title's own 19 pt once the type scale became v5's).
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        // CPC:441 — `clickable(enabled = onBackPress != null)`.
        .disabled(onBackPress == nil)
        .accessibilityLabel(CometChatStrings.a11yGoBackFromCreatePoll)
        .accessibilityIdentifier(CreatePollAccessibilityID.cancel)
    }

    private func sendButton(_ s: ResolvedCreatePollStyle) -> some View {
        let enabled = form.isSubmitButtonEnabled(isSubmitting: isSubmitting)
        let shape = RoundedRectangle(cornerRadius: s.submitButtonCornerRadius)
        return Button { submit() } label: {
            Text(CometChatStrings.send)
                .font(s.submitButtonTextStyle)
                // v5's enabled and disabled title colours (V5P:319-327).
                .foregroundStyle(enabled ? s.submitButtonTextColor : s.submitButtonDisabledTextColor)
                .frame(minHeight: 34)
                .background(shape.fill(enabled ? s.submitButtonBackgroundColor
                                               : s.submitButtonDisabledBackgroundColor))
                .overlay(shape.strokeBorder(s.submitButtonStrokeColor, lineWidth: s.submitButtonStrokeWidth))
        }
        .disabled(!enabled)
        // CPC:514-520.
        .accessibilityLabel(isSubmitting ? CometChatStrings.a11yCreatingPoll
                            : enabled ? CometChatStrings.a11ySendPoll
                            : CometChatStrings.a11ySendPollDisabled)
        .accessibilityIdentifier(CreatePollAccessibilityID.send)
    }

    /// CPC:274-282.
    func submit() {
        let payload = form.submission
        onSubmitClick?(payload.question, payload.options)
    }

    // MARK: - Sections (V5P:420-447)

    private func sectionHeader(_ text: String, font: Font, color: Color) -> some View {
        Text(text)
            .font(font)
            .foregroundStyle(color)
            .padding(.vertical, 8)
            .accessibilityAddTraits(.isHeader)
    }

    /// v5's question box (`CometChatCreatePollQuestions.swift:48-60`), multi-line as
    /// both Android toolkits' question is.
    private func questionBox(_ s: ResolvedCreatePollStyle) -> some View {
        let shape = RoundedRectangle(cornerRadius: s.questionCornerRadius)
        return TextField("", text: $form.question,
                         prompt: Text(CometChatStrings.askQuestion)
                            .font(s.questionTextStyle)
                            .foregroundStyle(s.questionHintColor),
                         axis: .vertical)
            .font(s.questionTextStyle)
            .foregroundStyle(s.questionTextColor)
            .focused($focusedField, equals: .question)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .background(shape.fill(s.questionBackgroundColor))
            .overlay(shape.strokeBorder(s.questionStrokeColor, lineWidth: s.questionStrokeWidth))
            // The whole box is the field's target and its accessibility element, not the
            // 17-pt line of v5's `bodyMedium` (the audit's "hit area is too small"): a
            // vertical-axis field reports its text's own frame whatever frame wraps it.
            .contentShape([.interaction, .accessibility], shape)
            .onTapGesture { focusedField = .question }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(CometChatStrings.a11yPollQuestionInput)
            .accessibilityIdentifier(CreatePollAccessibilityID.question)
    }

    private func optionRows(_ s: ResolvedCreatePollStyle) -> some View {
        VStack(spacing: 0) {
            // Positional identity, as Compose's un-keyed rows (CPC:188).
            ForEach(Array(form.options.indices), id: \.self) { index in
                optionRow(index, s)
            }
        }
    }

    /// v5's option cell (`CometChatCreatePollOptions.swift:43-94`) with the drag
    /// handle on the left, shown only on a filled row (CPC:303, 399-412). The
    /// handle's space is kept on a blank row, as v5's cell keeps it, so the text does
    /// not jump when the first character is typed.
    ///
    /// The rows are v5's inset-grouped section (V5P:34-40): one card — the corner radius on
    /// the first row's top and the last row's bottom only — with a hairline divider from 16 in
    /// to the card's trailing edge between rows (spec 20.5). A dragged row is a card of its own.
    private func optionRow(_ index: Int, _ s: ResolvedCreatePollStyle) -> some View {
        let showHandle = form.showsDragHandle(at: index)
        let isDragging = form.draggedIndex == index
        let isLast = index == form.options.count - 1
        let shape = Self.optionShape(index: index, count: form.options.count, isDragging: isDragging,
                                     radius: s.optionCornerRadius)
        return VStack(spacing: 0) {
          HStack(spacing: 8) {
            // v5's `drag-options-icon` in its 24-pt button (V5P:556-557; spec 20.1).
            s.dragIcon
                .renderingMode(.template)
                .foregroundStyle(s.dragIconTint)
                .frame(width: 24, height: 24)
                .opacity(showHandle ? 1 : 0)
                .accessibilityHidden(!showHandle)
                .accessibilityLabel(CometChatStrings.a11yDragHandleForOption(index + 1))
            TextField("", text: optionBinding(index),
                      prompt: Text(CometChatStrings.add)
                        .font(s.optionTextStyle)
                        .foregroundStyle(s.optionHintColor))
                .font(s.optionTextStyle)
                .foregroundStyle(s.optionTextColor)
                .lineLimit(1)
                .focused($focusedField, equals: .option(index))
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                // The row's field area is the target and the accessibility frame (see the
                // question box).
                .contentShape([.interaction, .accessibility], Rectangle())
                .accessibilityLabel(CometChatStrings.a11yPollOption(index + 1))
                .accessibilityIdentifier(CreatePollAccessibilityID.option(index))
          }
          .padding(.top, 8)
          .padding(.bottom, 4)
          .padding(.horizontal, 16)
          // v5's table separator between the option cells — below the 48-pt row, taking its
          // hairline of height as a table's separator does (spec 20.5).
          if !isLast {
              Rectangle().fill(s.optionDividerColor).frame(height: 1 / displayScale)
                  .padding(.leading, 16)
                  .opacity(isDragging ? 0 : 1)
          }
        }
        .background(shape.fill(s.optionBackgroundColor))
        .overlay(shape.strokeBorder(s.optionStrokeColor, lineWidth: s.optionStrokeWidth))
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
            form.measureItem(height: height)
        }
        // CPC:193-199 — the dragged row rides above the others at its drag offset.
        .shadow(color: .black.opacity(isDragging ? 0.18 : 0), radius: 8, y: 2)
        .offset(y: isDragging ? form.dragOffsetY : 0)
        .zIndex(isDragging ? 1 : 0)
        // CPC:310-326 — long-press anywhere on a non-blank row, then drag.
        .gesture(dragGesture(from: index), including: showHandle ? .all : .subviews)
    }

    /// Row `index` of `count` as a part of the one card: rounded at the card's top and bottom
    /// only; a row being dragged is rounded all round.
    static func optionShape(index: Int, count: Int, isDragging: Bool, radius: CGFloat) -> UnevenRoundedRectangle {
        let top: CGFloat = isDragging || index == 0 ? radius : 0
        let bottom: CGFloat = isDragging || index == count - 1 ? radius : 0
        return UnevenRoundedRectangle(topLeadingRadius: top, bottomLeadingRadius: bottom,
                                      bottomTrailingRadius: bottom, topTrailingRadius: top, style: .circular)
    }

    private func optionBinding(_ index: Int) -> Binding<String> {
        Binding(
            get: { form.options.indices.contains(index) ? form.options[index] : "" },
            set: { form.updateOption(at: index, to: $0) })
    }

    private func dragGesture(from index: Int) -> some Gesture {
        LongPressGesture(minimumDuration: 0.5)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
            .updating($dragGestureLive) { value, live, _ in
                if case .second(true, _) = value { live = true }
            }
            .onChanged { value in
                guard case .second(true, let drag) = value else { return }
                if !dragStarted {
                    dragStarted = true
                    lastDragTranslation = 0
                    form.beginDrag(at: index)
                }
                if let drag {
                    let dy = drag.translation.height - lastDragTranslation
                    lastDragTranslation = drag.translation.height
                    form.drag(by: dy)
                }
            }
            .onEnded { _ in endDrag() }
    }

    private func endDrag() {
        dragStarted = false
        lastDragTranslation = 0
        form.endDrag()
    }

    // MARK: - Error banner (V5P:44-68, 176-186, 209-217)

    private func errorBanner(_ message: String, _ s: ResolvedCreatePollStyle) -> some View {
        HStack(alignment: .top, spacing: 4) {
            Image(systemName: "exclamationmark.circle")
                .resizable()
                .scaledToFit()
                .frame(width: 16, height: 16)
                .foregroundStyle(s.errorIconTint)
                .accessibilityHidden(true)
            Text(message)
                .font(s.errorTextStyle)
                .foregroundStyle(s.errorTextColor)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 8)
        .background(RoundedRectangle(cornerRadius: s.errorBannerCornerRadius)
            .fill(s.errorBannerBackgroundColor))
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(CreatePollAccessibilityID.error)
    }

    // MARK: - "Creating Poll…" (V5P:263-272)

    /// v5's progress alert: a message-only alert with a spinner on its leading side.
    /// Drawn rather than presented so it snapshots, and modal so nothing under it
    /// can be touched.
    private func progressAlert(_ s: ResolvedCreatePollStyle) -> some View {
        let c = theme.colors(for: colorScheme)
        let shape = RoundedRectangle(cornerRadius: 14)
        return ZStack {
            Color.black.opacity(0.2).ignoresSafeArea()
            ZStack(alignment: .leading) {
                Text(CometChatStrings.creatingPoll)
                    .font(.footnote)
                    .foregroundStyle(c.textPrimary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 56)
                    .padding(.vertical, 20)
                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(s.progressIndicatorColor)
                    .frame(width: 50, height: 50)
                    .padding(.leading, 10)
            }
            .frame(width: 270)
            .frame(minHeight: 60)
            .background {
                // `chromeBackgroundIsMaterial` is Core's one gate — the `.glass` path, iOS 26
                // or later, Reduce Transparency off. Before that it was `renderPath == .glass`
                // alone, which frosted this dialog on every iOS 18–25 device and for anyone who
                // asked for less transparency; `background2` is v5's and is what they get now.
                // The radius is the same on both paths — the shape the material is cut to.
                if s.chromeBackgroundIsMaterial { shape.fill(.regularMaterial) }
                else { shape.fill(c.background2) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(CometChatStrings.creatingPoll)
            .accessibilityAddTraits(.isModal)
            .accessibilityIdentifier(CreatePollAccessibilityID.progress)
        }
        .contentShape(.rect)
        .onTapGesture {}
    }
}

// MARK: - The form's corner and stroke

/// ``CometChatCreatePollStyle/cornerRadius``, ``CometChatCreatePollStyle/strokeWidth`` and
/// ``CometChatCreatePollStyle/strokeColor`` on the whole form, as v5's `setupStyle` applies
/// them to its view. Unset, the radius clips nothing — the background keeps running under
/// the safe area. The branch changes only with the style, never with the form's state.
private struct FormFrame: ViewModifier {
    let cornerRadius: CGFloat?
    let strokeWidth: CGFloat
    let strokeColor: Color

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius ?? 0)
        if cornerRadius != nil {
            content
                .clipShape(shape)
                .overlay(shape.strokeBorder(strokeColor, lineWidth: strokeWidth).allowsHitTesting(false))
        } else {
            content
                .overlay(shape.strokeBorder(strokeColor, lineWidth: strokeWidth).allowsHitTesting(false))
        }
    }
}

// MARK: - Previews

#Preview("Create poll — empty") {
    CometChatCreatePoll(onSubmitClick: { _, _ in }, onBackPress: {})
}

#Preview("Create poll — filled, error") {
    CometChatCreatePoll(errorMessage: "Something went wrong.",
                        onSubmitClick: { _, _ in }, onBackPress: {},
                        form: CreatePollForm(question: "Lunch?", options: ["Pizza", "Sushi", ""]))
}

#Preview("Create poll — submitting, dark") {
    CometChatCreatePoll(isSubmitting: true, onBackPress: {},
                        form: CreatePollForm(question: "Lunch?", options: ["Pizza", "Sushi", ""]))
        .environment(\.colorScheme, .dark)
}
