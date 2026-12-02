import Foundation

/// The members list's selection: the mode, what is selected (in the order it was picked), and
/// whether more may be picked.
///
/// The bar is up whenever a mode is on, with a count from 0 (Android's Kotlin toolkit). A tap
/// on a selected row deselects it, in single mode too. With `furtherSelectionEnabled` off, a
/// tap can only deselect. Discard clears the selection **and leaves selection mode**.
public struct GroupMembersSelection: Equatable, Sendable {
    public private(set) var mode: SelectionMode
    public private(set) var order: [String]
    public var furtherSelectionEnabled: Bool

    public var ids: Set<String> { Set(order) }

    public init(mode: SelectionMode = .disabled, ids: [String] = [], furtherSelectionEnabled: Bool = true) {
        self.mode = mode
        self.order = mode == .disabled ? [] : ids
        self.furtherSelectionEnabled = furtherSelectionEnabled
    }

    /// The bar with the count, the discard and the submit.
    public var isToolbarVisible: Bool { mode != .disabled }

    public mutating func setMode(_ next: SelectionMode) {
        guard next != mode else { return }
        mode = next
        order = []
    }

    public mutating func tap(_ id: String) {
        order = Self.tapped(order, id: id, mode: mode, furtherSelectionEnabled: furtherSelectionEnabled)
    }

    public mutating func replace(_ next: Set<String>) {
        guard mode != .disabled else { return }
        order = order.filter(next.contains) + next.subtracting(order).sorted()
    }

    public mutating func keep(only listed: Set<String>) {
        order.removeAll { !listed.contains($0) }
    }

    /// The bar's discard: nothing selected, and selection mode off.
    public mutating func discard() {
        order = []
        mode = .disabled
    }

    public mutating func clear() { order = [] }

    public static func tapped(_ current: [String], id: String, mode: SelectionMode,
                              furtherSelectionEnabled: Bool = true) -> [String] {
        guard mode != .disabled else { return current }
        if current.contains(id) { return current.filter { $0 != id } }
        guard furtherSelectionEnabled else { return current }
        return mode == .single ? [id] : current + [id]
    }

    public static func tapped(_ current: Set<String>, id: String, mode: SelectionMode,
                              furtherSelectionEnabled: Bool = true) -> Set<String> {
        guard mode != .disabled else { return current }
        var next = current
        if next.contains(id) {
            next.remove(id)
        } else if furtherSelectionEnabled {
            if mode == .single { next = [id] } else { next.insert(id) }
        }
        return next
    }
}
