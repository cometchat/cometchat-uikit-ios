import SwiftUI

/// The scope sheet's content — iOS v5's `CometChatScopeChange`.
///
/// **Layout** (v5 `CometChatScopeChange.swift`, `buildUI`): an 80-pt disc holding the change
/// glyph, the title, a two-line subtitle, a bordered list of 48-pt rows with a 24-pt radio
/// trailing, then **Save above Cancel**; 24-pt side insets.
///
/// **Content**: all three scopes, with **the member's current one selected**; the ones the
/// viewer may not give are disabled. Save sends whatever is selected.
public struct CometChatScopeChange: View {
    private let member: ChatGroupMember
    private let scopes: [GroupMemberScope]
    private let enabledScopes: [GroupMemberScope]
    private let style: ScopeChangeStyle
    private let providedStyle: ResolvedScopeChangeStyle?
    private let onScopeSelected: (GroupMemberScope) -> Void
    private let onDismiss: () -> Void
    @State private var selected: GroupMemberScope

    /// - Parameters:
    ///   - scopes: the scopes listed — all three, on Android and here.
    ///   - current: the member's scope, which starts selected. Save sends whatever is
    ///     selected, the unchanged scope included.
    ///   - enabledScopes: the scopes the viewer may pick; `nil` enables all of `scopes`.
    public init(member: ChatGroupMember, scopes: [GroupMemberScope] = GroupMembersPermissions.scopeOptions,
                current: GroupMemberScope? = nil, enabledScopes: [GroupMemberScope]? = nil,
                style: ScopeChangeStyle = .init(),
                onScopeSelected: @escaping (GroupMemberScope) -> Void, onDismiss: @escaping () -> Void) {
        self.member = member; self.scopes = scopes; self.enabledScopes = enabledScopes ?? scopes
        self.style = style; self.providedStyle = nil
        self.onScopeSelected = onScopeSelected; self.onDismiss = onDismiss
        _selected = State(initialValue: current ?? member.scope)
    }

    init(member: ChatGroupMember, scopes: [GroupMemberScope], current: GroupMemberScope,
         enabledScopes: [GroupMemberScope], style: ResolvedScopeChangeStyle,
         onScopeSelected: @escaping (GroupMemberScope) -> Void, onDismiss: @escaping () -> Void) {
        self.member = member; self.scopes = scopes; self.enabledScopes = enabledScopes
        self.style = .init(); self.providedStyle = style
        self.onScopeSelected = onScopeSelected; self.onDismiss = onDismiss
        _selected = State(initialValue: current)
    }

    @Environment(\.cometChatTheme) private var theme
    @Environment(\.colorScheme) private var colorScheme

    /// v5's sheet height: 345 plus 48 a row.
    public static func height(options: Int) -> CGFloat { 345 + 48 * CGFloat(options) }

    public var body: some View {
        let s = providedStyle ?? ResolvedScopeChangeStyle(style, theme: theme, colorScheme: colorScheme)
        VStack(spacing: 0) {
            s.changeIcon.resizable().scaledToFit()
                .foregroundStyle(s.changeIconTint)
                .frame(width: 48, height: 48)
                .frame(width: 80, height: 80)
                .background(Circle().fill(s.iconDiscColor))
                .accessibilityHidden(true)
                .padding(.top, 20)
            Text(CometChatStrings.scopeChange)
                .font(s.titleFont).foregroundStyle(s.titleColor)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 8)
            Text(CometChatStrings.changeScopeSubtitle)
                .font(s.subtitleFont).foregroundStyle(s.subtitleColor)
                .lineLimit(2).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)

            VStack(spacing: 0) {
                ForEach(scopes, id: \.self) { scope in option(scope, s) }
            }
            .clipShape(RoundedRectangle(cornerRadius: s.optionContainerCornerRadius))
            .overlay(RoundedRectangle(cornerRadius: s.optionContainerCornerRadius)
                .strokeBorder(s.optionContainerStrokeColor, lineWidth: s.optionContainerStrokeWidth))
            .padding(.top, 24)

            Spacer(minLength: 16)

            Button {
                onScopeSelected(selected)
            } label: {
                Text(CometChatStrings.optionSave).font(s.buttonFont).foregroundStyle(s.saveButtonTextColor)
                .frame(maxWidth: .infinity).frame(height: 48)
                .background(RoundedRectangle(cornerRadius: 8).fill(s.saveButtonBackgroundColor))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(CometChatStrings.optionSave)
            .accessibilityIdentifier("cometchat.scopechange.save")

            Button(action: onDismiss) {
                Text(CometChatStrings.cancel)
                    .font(s.buttonFont).foregroundStyle(s.cancelButtonTextColor)
                    .frame(maxWidth: .infinity).frame(height: 48)
                    .background(RoundedRectangle(cornerRadius: 8).fill(s.cancelButtonBackgroundColor))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(s.cancelButtonStrokeColor, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("cometchat.scopechange.cancel")
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(s.backgroundColor)
        .overlay(RoundedRectangle(cornerRadius: s.cornerRadius).strokeBorder(s.strokeColor, lineWidth: s.strokeWidth))
        .accessibilityLabel(CometChatStrings.a11yChangeScope)
        .accessibilityElement(children: .contain)
    }

    private func option(_ scope: GroupMemberScope, _ s: ResolvedScopeChangeStyle) -> some View {
        let isSelected = scope == selected
        let isEnabled = enabledScopes.contains(scope)
        return Button { selected = scope } label: {
            HStack(spacing: 8) {
                Text(GroupMembersText.scopeName(scope))
                    .font(s.optionFont)
                    .foregroundStyle(isSelected ? s.selectedOptionTextColor : s.optionTextColor)
                Spacer(minLength: 8)
                Group {
                    if isSelected { s.selectedOptionIcon.resizable() }
                    else { s.optionIcon.resizable().foregroundStyle(s.optionIconTint) }
                }
                .scaledToFit().frame(width: 24, height: 24)
                .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .frame(height: 48)
            .background(isSelected ? s.selectedOptionBackgroundColor : s.optionBackgroundColor)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityIdentifier("cometchat.scopechange.option.\(scope.rawValue)")
    }

    /// What Save would send — a test seam.
    var selectedScopeForTesting: GroupMemberScope? { selected }
}

#Preview("Scope sheet") {
    Color.gray.sheet(isPresented: .constant(true)) {
        CometChatScopeChange(member: ChatGroupMember.samples[2], scopes: [.admin, .participant],
                                  onScopeSelected: { _ in }, onDismiss: {})
            .presentationDetents([.height(CometChatScopeChange.height(options: 2))])
            .presentationDragIndicator(.visible)
    }
}
