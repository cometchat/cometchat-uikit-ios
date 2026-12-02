import SwiftUI

/// The scope chip on a member's row: Owner, Admin or Moderator. A participant has none.
///
/// The look is v5's (V5:226–252): the owner's is solid; an admin's is tinted with a 1-pt
/// border; a moderator's is the admin's without the border. The word is Core's
/// (`GroupMembersText.chipText`), localised.
struct ScopeChip: View {
    enum Kind: Equatable { case owner, admin, moderator }

    let text: String
    let kind: Kind
    let style: ResolvedScopeChipStyle

    /// Owner beats scope (KA:608); a participant has no chip.
    static func kind(for member: ChatGroupMember, isOwner: Bool) -> Kind? {
        if isOwner { return .owner }
        switch member.scope {
        case .admin:       return .admin
        case .moderator:   return .moderator
        case .participant: return nil
        }
    }

    var body: some View {
        Text(text)
            .font(style.font)
            .foregroundStyle(kind == .owner ? style.ownerTextColor : style.textColor)
            .lineLimit(1)
            .padding(.horizontal, style.paddingHorizontal)
            .padding(.vertical, style.paddingVertical)
            .background(shape.fill(kind == .owner ? style.ownerBackgroundColor : style.backgroundColor))
            .overlay {
                if kind == .admin, style.strokeWidth > 0 {
                    shape.strokeBorder(style.strokeColor, lineWidth: style.strokeWidth)
                }
            }
            .accessibilityIdentifier("cometchat.groupmembers.chip")
    }

    /// v5's radius is half the label's height plus the vertical padding — a capsule.
    private var shape: AnyInsettableShape {
        if let radius = style.cornerRadius { AnyInsettableShape(RoundedRectangle(cornerRadius: radius)) }
        else { AnyInsettableShape(Capsule()) }
    }
}

/// `strokeBorder` needs an insettable shape, and the chip is one of two.
struct AnyInsettableShape: InsettableShape {
    private let make: @Sendable (CGRect, CGFloat) -> Path

    init<S: InsettableShape & Sendable>(_ shape: S) where S.InsetShape: Sendable {
        make = { rect, inset in shape.inset(by: inset).path(in: rect) }
    }

    private var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path { make(rect, inset) }

    func inset(by amount: CGFloat) -> AnyInsettableShape {
        var copy = self
        copy.inset += amount
        return copy
    }
}
