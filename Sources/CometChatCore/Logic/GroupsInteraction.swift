import Foundation

/// The groups list's two tap rules — in Core so both toolkits apply the same ones.
public enum GroupsInteraction {

    /// What a tap on a row does outside selection mode.
    public enum Tap: Equatable, Sendable {
        /// The click handler is called: the user is in the group, or it is a password group
        /// (the app asks for the password).
        case open
        /// A public group the user is not in: it is joined, then opened (iOS v5).
        case join
        /// A private group the user is not in: nothing.
        case nothing
    }

    public static func tap(on group: ChatGroup) -> Tap {
        if group.hasJoined { return .open }
        switch group.type {
        case .public:   return .join
        case .password: return .open
        case .private:  return .nothing
        }
    }

    /// A tap in selection mode: a selected row is deselected — in single mode too; an
    /// unselected one is selected, replacing the other in single mode.
    public static func tapped(_ current: Set<String>, id: String, mode: SelectionMode) -> Set<String> {
        guard mode != .disabled else { return current }
        var next = current
        if next.contains(id) {
            next.remove(id)
        } else if mode == .single {
            next = [id]
        } else {
            next.insert(id)
        }
        return next
    }
}
