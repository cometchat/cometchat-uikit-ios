import SwiftUI
import CometChatSDK
#if canImport(CometChatUI)
import CometChatUI
#endif

/// **The connected flag-message dialog** — Android's `CometChatFlagMessageDialog`
/// (Compose `report/CometChatFlagMessageDialog.kt`, the Kotlin View toolkit's
/// `report/CometChatFlagMessageDialog.kt`), v5's `CometChatFlagMessage` in look.
///
/// Owns a ``CometChatFlagMessageStore`` (or is given one), fetches the app's flag reasons
/// when it appears, and renders the pure `CometChatUI.CometChatFlagMessage` with the store's
/// values. All appearance lives in the pure layer. The message list opens it from the Report
/// option; on its own, present it full screen over a clear background:
///
/// ```swift
/// .fullScreenCover(item: $reported) { message in
///     CometChatFlagMessage(message: message,
///                          onCancelClick: { reported = nil })
///         .presentationBackground(.clear)
/// }
/// ```
///
/// ## Android's behaviour, bugs included
///
/// - The dialog shows **at once with no chips**; the reasons land when the SDK answers. A failed
///   fetch draws no chips and a Report that never enables — no spinner, no text (B-1).
/// - With `onReportClick` set, the tap hands you the SDK's `FlagDetail` and **nothing else**
///   happens: you submit and drive `showProgress` / `showError`. With it `nil`, the store submits
///   itself, dismisses on success and shows the error line on failure.
/// - Report stays tappable while a submit is in flight (B-2).
/// - The error line, once shown, stays until the dialog goes away (K-10).
/// - `onCloseClick` and `onDismiss` default to `onCancelClick`, as Compose's do (C-2).
public struct CometChatFlagMessage: View {

    @State private var store: CometChatFlagMessageStore
    /// Set on the stand-alone store's `.error`, never cleared while the dialog lives (K-10).
    @State private var errorShown = false

    let message: BaseMessage
    let style: CometChatFlagMessageStyle
    let localizationMap: [String: String]
    let title: String?
    let description: String?
    let remarkHint: String?
    let cancelButtonText: String?
    let reportButtonText: String?
    let showRemarkField: Bool
    let showError: Bool
    let showProgress: Bool
    let dismissOnClickOutside: Bool
    let onReportClick: ((FlagDetail) -> Void)?
    let onCancelClick: (() -> Void)?
    let onCloseClick: (() -> Void)?
    let onDismiss: (() -> Void)?
    let onError: ((CometChatError) -> Void)?

    /// Compose's 17 parameters less `dismissOnBackPress`, plus the message, the store and
    /// `onError` (surface.md §4.1).
    ///
    /// - Parameters:
    ///   - message: the message being reported — the Kotlin dialog's constructor argument.
    ///   - store: inject one to seed state, share it or supply a subclass. By default the dialog
    ///     makes its own for `message`; it fetches the reasons when the dialog appears.
    ///   - flagReasons: the reasons, already fetched — the store fetches nothing.
    ///   - style: the dialog's appearance.
    ///   - localizationMap: reason id (lower-cased) → text, over the built-in texts.
    ///   - title: replaces "Report"; an empty string draws an empty title.
    ///   - description: replaces the line under the title.
    ///   - remarkHint: replaces the remark field's placeholder.
    ///   - cancelButtonText: replaces "Cancel".
    ///   - reportButtonText: replaces "Report".
    ///   - showRemarkField: `false` removes the "Reason (Optional)" label and the field.
    ///   - showError: shows the error line — OR-ed with the store's own error.
    ///   - showProgress: replaces Report's label with a spinner — OR-ed with the store's submit.
    ///   - dismissOnClickOutside: a tap on the scrim calls `onDismiss`. The message list passes
    ///     `true`, Kotlin's default.
    ///   - onReportClick: Report was tapped with a reason selected; you submit. `nil` — the store
    ///     submits itself.
    ///   - onCancelClick: Cancel was tapped.
    ///   - onCloseClick: the X was tapped; `nil` calls `onCancelClick`.
    ///   - onDismiss: the scrim was tapped (with `dismissOnClickOutside`), or the store's own
    ///     submit succeeded; `nil` calls `onCancelClick`.
    ///   - onError: the reasons fetch failed, or the store's own submit did.
    public init(
        message: BaseMessage,
        store: CometChatFlagMessageStore? = nil,
        flagReasons: [FlagReason]? = nil,
        style: CometChatFlagMessageStyle = .init(),
        localizationMap: [String: String] = [:],
        title: String? = nil,
        description: String? = nil,
        remarkHint: String? = nil,
        cancelButtonText: String? = nil,
        reportButtonText: String? = nil,
        showRemarkField: Bool = true,
        showError: Bool = false,
        showProgress: Bool = false,
        dismissOnClickOutside: Bool = false,
        onReportClick: ((FlagDetail) -> Void)? = nil,
        onCancelClick: (() -> Void)? = nil,
        onCloseClick: (() -> Void)? = nil,
        onDismiss: (() -> Void)? = nil,
        onError: ((CometChatError) -> Void)? = nil
    ) {
        // Never fetches here: `State(wrappedValue:)` keeps only the first initialiser's store,
        // and the store starts in `.task`.
        _store = State(wrappedValue: store ?? CometChatFlagMessageStore(
            messageID: message.id, reasons: flagReasons?.map(FlagReasonItem.init)))
        self.message = message
        self.style = style
        self.localizationMap = localizationMap
        self.title = title
        self.description = description
        self.remarkHint = remarkHint
        self.cancelButtonText = cancelButtonText
        self.reportButtonText = reportButtonText
        self.showRemarkField = showRemarkField
        self.showError = showError
        self.showProgress = showProgress
        self.dismissOnClickOutside = dismissOnClickOutside
        self.onReportClick = onReportClick
        self.onCancelClick = onCancelClick
        self.onCloseClick = onCloseClick
        self.onDismiss = onDismiss
        self.onError = onError
    }

    /// The pure dialog over the store's values. Starts the store when it appears, and handles
    /// the stand-alone submit's outcomes.
    public var body: some View {
        CometChatUI.CometChatFlagMessage(
            reasonsState: store.reasonsState,
            reasons: store.reasons,
            selectedReasonID: store.selectedReasonID,
            remark: Binding(get: { store.remark }, set: { store.remark = $0 }),
            flagState: store.flagState,
            title: title,
            description: description,
            remarkHint: remarkHint,
            cancelButtonText: cancelButtonText,
            reportButtonText: reportButtonText,
            showRemarkField: showRemarkField,
            showError: showError || errorShown,
            showProgress: showProgress,
            localizationMap: localizationMap,
            style: style,
            dismissOnClickOutside: dismissOnClickOutside,
            onReasonSelect: { store.select(reasonID: $0) },
            onReportClick: { report($0) },
            onCancelClick: { onCancelClick?() },
            onCloseClick: { resolvedOnClose() },
            onDismiss: { resolvedOnDismiss() }
        )
        .task(id: ObjectIdentifier(store)) {
            store.start()
        }
        .onChange(of: store.reasonsState, initial: true) { _, state in
            if case .failed(let error) = state { onError?(error) }
        }
        .onChange(of: store.flagState) { _, state in
            handle(state)
        }
    }

    // MARK: - Behaviour, readable by tests

    /// Report with a reason selected (KD `:244-258`): the host's `FlagDetail`, built from this
    /// message, when `onReportClick` is set; otherwise the store submits (RP-D9).
    func report(_ detail: FlagMessageDetail) {
        if let onReportClick {
            onReportClick(FlagDetail(messageId: message.id, reasonId: detail.reasonID, remark: detail.remark))
        } else {
            store.report()
        }
    }

    /// The X — `onCloseClick`, else `onCancelClick` (CD `:117`, C-2).
    func resolvedOnClose() { (onCloseClick ?? onCancelClick)?() }

    /// The scrim, or the store's own success — `onDismiss`, else `onCancelClick` (CD `:118`, C-2).
    func resolvedOnDismiss() { (onDismiss ?? onCancelClick)?() }

    /// The stand-alone submit's outcomes: success resets and dismisses, silently (B-5); an
    /// error shows the line for good (K-10), reports it and resets — the list host's shape.
    func handle(_ state: MessageFlagState) {
        switch state {
        case .success:
            store.resetFlagState()
            resolvedOnDismiss()
        case .error(let error):
            errorShown = true
            onError?(error)
            store.resetFlagState()
        case .idle, .inProgress:
            break
        }
    }
}
