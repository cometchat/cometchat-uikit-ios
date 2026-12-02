import SwiftUI
import CometChatCore

// Modifier-based slot injection for the flag-message dialog (report/CometChatUI.md §4),
// namespaced `cometChatFlagMessage*`. Android has no slots on this dialog (neither toolkit);
// these are the blueprint's shape (exception E3) over the four regions the plan names, and
// change nothing unless used. They cascade, so they reach the dialog the message list opens.
//
// Each closure is handed the resolved values the default region renders from, so a custom
// region can never show a reason the store does not hold or enable a Report it would reject.

extension EnvironmentValues {
    /// The view `.cometChatFlagMessageTitleView(_:)` sets; replaces the title line, X included.
    @Entry public var cometChatFlagMessageTitleView: ((String, @escaping () -> Void) -> AnyView)?
    /// The view `.cometChatFlagMessageReasonsView(_:)` sets; replaces the chip list.
    @Entry public var cometChatFlagMessageReasonsView:
        (([FlagReasonItem], String?, @escaping (String) -> Void) -> AnyView)?
    /// The view `.cometChatFlagMessageRemarkView(_:)` sets; replaces the label and the field.
    @Entry public var cometChatFlagMessageRemarkView: ((Binding<String>) -> AnyView)?
    /// The view `.cometChatFlagMessageFooterView(_:)` sets; replaces Cancel and Report.
    @Entry public var cometChatFlagMessageFooterView:
        ((Bool, Bool, @escaping () -> Void, @escaping () -> Void) -> AnyView)?
}

extension View {

    /// Replaces the title line — the title and the X. Call `onClose` from your close control.
    public func cometChatFlagMessageTitleView<V: View>(
        @ViewBuilder _ content: @escaping (_ title: String, _ onClose: @escaping () -> Void) -> V
    ) -> some View {
        environment(\.cometChatFlagMessageTitleView) { title, onClose in AnyView(content(title, onClose)) }
    }

    /// Replaces the reason chips. `selectedID` is the selected reason's id; call `onSelect`
    /// with a reason's id to select it — Report stays disabled until something is selected.
    public func cometChatFlagMessageReasonsView<V: View>(
        @ViewBuilder _ content: @escaping (_ reasons: [FlagReasonItem], _ selectedID: String?,
                                           _ onSelect: @escaping (String) -> Void) -> V
    ) -> some View {
        environment(\.cometChatFlagMessageReasonsView) { reasons, selected, onSelect in
            AnyView(content(reasons, selected, onSelect))
        }
    }

    /// Replaces the "Reason (Optional)" label and the remark field. Hidden with them by
    /// `showRemarkField: false`, whatever it draws.
    public func cometChatFlagMessageRemarkView<V: View>(
        @ViewBuilder _ content: @escaping (_ remark: Binding<String>) -> V
    ) -> some View {
        environment(\.cometChatFlagMessageRemarkView) { remark in AnyView(content(remark)) }
    }

    /// Replaces Cancel and Report. `onReport` does nothing while `isReportEnabled` is false.
    public func cometChatFlagMessageFooterView<V: View>(
        @ViewBuilder _ content: @escaping (_ isReportEnabled: Bool, _ showProgress: Bool,
                                           _ onCancel: @escaping () -> Void,
                                           _ onReport: @escaping () -> Void) -> V
    ) -> some View {
        environment(\.cometChatFlagMessageFooterView) { enabled, progress, onCancel, onReport in
            AnyView(content(enabled, progress, onCancel, onReport))
        }
    }
}
