import UIKit

/// **How a UIKit list applies a new set of rows** without reloading the table — v5's
/// `reloadAtIndex` / `moveRow` / `insertAtIndex` / `deleteRows` (v5 `CometChatConversations.swift:257-369`).
///
/// Conversations, Users, Groups and Group Members used to call `reloadData()` on every store change:
/// each presence, typing, unread and last-message update. A reload replaces every visible cell, so a
/// tap that landed in that instant was dropped — the row never selected. Seen live in the Sample: the
/// chats list ignored a tap on a row while presence and avatars arrived after launch (User Details
/// E2E, ENG-40525). Call Logs still reloads the same way; it is for its owner to adopt this.
///
/// Here only what changed changes: rows gone are deleted, new rows inserted, moved rows moved, all in
/// one batch; rows whose value changed are then reconfigured **in place** — the same cell, so a touch
/// on it survives. Identity is the row's `id`; "changed" is `!=`, which the frozen value types make
/// exact.
///
/// It declines, and the caller reloads, when there is nothing on screen to keep (the table has no
/// window, or was empty), when the table and the old rows disagree, when an id repeats, or when the
/// sections themselves change.
@MainActor
enum TableRowUpdates {

    /// One section's rows.
    ///
    /// - Parameters:
    ///   - reconfiguresInPlace: `false` where a row's cell is not a dequeued one (an integrator's
    ///     `listItemView`): changed rows are reloaded instead, each alone.
    ///   - commit: sets the data source to `new`, inside the batch.
    /// - Returns: `false` when nothing was applied — the caller then sets its rows and reloads.
    static func apply<Row: Identifiable & Equatable>(from old: [Row], to new: [Row], in tableView: UITableView,
                                                     reconfiguresInPlace: Bool = true,
                                                     commit: () -> Void) -> Bool {
        apply(from: [old], sectionIDs: [0], to: [new], sectionIDs: [0], in: tableView,
              reconfiguresInPlace: reconfiguresInPlace, commit: commit)
    }

    /// Several sections, each keeping its place. A section added, removed or reordered declines.
    static func apply<Row: Identifiable & Equatable, SectionID: Hashable>(
        from old: [[Row]], sectionIDs oldSections: [SectionID],
        to new: [[Row]], sectionIDs newSections: [SectionID],
        in tableView: UITableView, reconfiguresInPlace: Bool = true, commit: () -> Void
    ) -> Bool {
        guard tableView.window != nil, oldSections == newSections, old.count == new.count,
              old.contains(where: { !$0.isEmpty }),
              tableView.numberOfSections == old.count,
              old.indices.allSatisfy({ tableView.numberOfRows(inSection: $0) == old[$0].count })
        else { return false }

        var deletes: [IndexPath] = [], inserts: [IndexPath] = [], moves: [(IndexPath, IndexPath)] = []
        var changed: [IndexPath] = []
        for section in old.indices {
            let oldIDs = old[section].map(\.id), newIDs = new[section].map(\.id)
            guard Set(oldIDs).count == oldIDs.count, Set(newIDs).count == newIDs.count else { return false }
            for change in newIDs.difference(from: oldIDs).inferringMoves() {
                switch change {
                case .remove(let offset, _, let movedTo):
                    if let movedTo {
                        moves.append((IndexPath(row: offset, section: section), IndexPath(row: movedTo, section: section)))
                    } else {
                        deletes.append(IndexPath(row: offset, section: section))
                    }
                case .insert(let offset, _, let movedFrom):
                    if movedFrom == nil { inserts.append(IndexPath(row: offset, section: section)) }
                }
            }
            let before = Dictionary(uniqueKeysWithValues: old[section].map { ($0.id, $0) })
            for (row, value) in new[section].enumerated() {
                if let previous = before[value.id], previous != value {
                    changed.append(IndexPath(row: row, section: section))
                }
            }
        }

        if deletes.isEmpty && inserts.isEmpty && moves.isEmpty {
            commit()
        } else {
            tableView.performBatchUpdates {
                commit()
                tableView.deleteRows(at: deletes, with: .automatic)
                tableView.insertRows(at: inserts, with: .automatic)
                for (from, to) in moves { tableView.moveRow(at: from, to: to) }
            }
        }
        // After the batch, at the rows' new places: a moved row keeps its cell and is redrawn here.
        if !changed.isEmpty {
            if reconfiguresInPlace {
                tableView.reconfigureRows(at: changed)
            } else {
                tableView.reloadRows(at: changed, with: .none)
            }
        }
        return true
    }
}
