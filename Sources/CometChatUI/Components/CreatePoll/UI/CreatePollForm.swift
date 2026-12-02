import Foundation
import CoreGraphics

// The form's local state and every rule it follows — Compose's `CometChatCreatePoll`
// keeps these in `remember`ed state inside the composable ("Local state for question
// and options (no ViewModel)", CPC:103-105). They live here, as a value, so each rule
// is unit-tested without a view; the view only forwards events to it.
//
// Behaviour is Compose's, bugs included (createpoll.md §3.2; android-bugs.md #35,
// #36, #41). Citations: `chatuikit-compose/…/createpoll/ui/CometChatCreatePoll.kt`
// at ff3d94b42 (CPC).
//
// `package`, not `public`: Compose's state is private to the composable, so the
// shipped API cannot seed or read it. The storybook (same package) seeds it to render
// the filled states P2–P5.

/// The create-poll form's rows, drag state and rules, as a value.
package struct CreatePollForm: Equatable, Sendable {

    /// CPC:302 — `maxOptions = 12`.
    package static let maxOptions = 12

    /// The question, as typed.
    package var question: String
    /// Starts as two empty rows (CPC:105). Only the trailing row is blank at rest;
    /// rows 0 and 1, and the focused row, may be blank too.
    package var options: [String]

    // Drag state (CPC:108-110). `draggedIndex` is `-1` when nothing is dragged, as on
    // Android.
    /// The row being dragged, or `-1`.
    package var draggedIndex: Int
    /// The dragged row's offset since it last moved.
    package var dragOffsetY: CGFloat
    /// The first measured row's height, set once (CPC:200-204).
    package var itemHeight: CGFloat

    /// A form with the given values — two empty rows and no drag by default.
    package init(question: String = "", options: [String] = ["", ""],
                 draggedIndex: Int = -1, dragOffsetY: CGFloat = 0, itemHeight: CGFloat = 0) {
        self.question = question; self.options = options
        self.draggedIndex = draggedIndex; self.dragOffsetY = dragOffsetY; self.itemHeight = itemHeight
    }

    // MARK: - Submit

    /// CPC:113-119 — the question non-blank and **rows 0 and 1 specifically**
    /// non-blank (android-bugs #36). The host's `isSubmitting` is applied on top
    /// (CPC:271): see `isSubmitButtonEnabled(isSubmitting:)`.
    package var isSubmitEnabled: Bool {
        !question.isBlank
            && options.indices.contains(0) && !options[0].isBlank
            && options.indices.contains(1) && !options[1].isBlank
    }

    /// CPC:271 — `isSubmitEnabled && !isSubmitting`.
    package func isSubmitButtonEnabled(isSubmitting: Bool) -> Bool {
        isSubmitEnabled && !isSubmitting
    }

    /// CPC:274-282. The question trimmed; each non-blank row trimmed **at its row
    /// index**, copying `JSONArray.put(index, …)`: a blank row before a filled one
    /// leaves a `nil` gap, and trailing blank rows are not sent at all
    /// (android-bugs #35).
    package var submission: (question: String, options: [String?]) {
        var out: [String?] = []
        for (index, option) in options.enumerated() where !option.isBlank {
            while out.count < index { out.append(nil) }
            out.append(option.kotlinTrimmed)
        }
        return (question.kotlinTrimmed, out)
    }

    // MARK: - Rows

    /// CPC:303 — the drag handle, and the long-press drag, exist only on a
    /// non-blank row.
    package func showsDragHandle(at index: Int) -> Bool {
        options.indices.contains(index) && !options[index].isBlank
    }

    /// CPC:333-352 — the option's `onValueChange`.
    ///
    /// With two rows, a third is appended once both are filled; typing into row 1
    /// while row 0 is blank adds nothing. With three or more, a non-blank value in
    /// the **last** row appends an empty row, up to twelve.
    package mutating func updateOption(at index: Int, to newValue: String) {
        if index < options.count { options[index] = newValue }
        guard !newValue.isBlank else { return }
        if options.count == 2 {
            let first = options[0].kotlinTrimmed
            let second = options[1].kotlinTrimmed
            if !first.isEmpty && !second.isEmpty { options.append("") }
        } else if index == options.count - 1 && options.count < Self.maxOptions {
            options.append("")
        }
    }

    /// CPC:366-377 — a blank row that loses focus is removed when there are more
    /// than two rows and it is not the last. There is no delete button.
    package mutating func optionLostFocus(at index: Int) {
        guard index < options.count, options[index].isBlank else { return }
        if options.count > 2 && index != options.count - 1 {
            options.remove(at: index)
        }
    }

    // MARK: - Drag to reorder

    /// CPC:212-218 — only a non-blank row starts a drag.
    package mutating func beginDrag(at index: Int) {
        guard options.indices.contains(index), !options[index].isBlank else { return }
        draggedIndex = index
        dragOffsetY = 0
    }

    /// CPC:219-238. The offset accumulates; once it rounds to another row, the
    /// dragged row moves there — **only onto a non-blank row** — and the offset
    /// restarts from zero.
    package mutating func drag(by dragAmount: CGFloat) {
        guard draggedIndex != -1 else { return }
        dragOffsetY += dragAmount
        guard itemHeight > 0 else { return }
        let target = min(max(draggedIndex + (dragOffsetY / itemHeight).kotlinRoundToInt, 0),
                         options.count - 1)
        if target != draggedIndex, options.indices.contains(target), !options[target].isBlank {
            let item = options.remove(at: draggedIndex)
            options.insert(item, at: target)
            draggedIndex = target
            dragOffsetY = 0
        }
    }

    /// CPC:239-242, 320 — end and cancel both reset.
    package mutating func endDrag() {
        draggedIndex = -1
        dragOffsetY = 0
    }

    /// CPC:200-204 — the first measured height is kept.
    package mutating func measureItem(height: CGFloat) {
        if itemHeight == 0 { itemHeight = height }
    }
}

// MARK: - Kotlin semantics

extension String {
    /// Kotlin's `isBlank()`: empty or whitespace only.
    var isBlank: Bool { allSatisfy(\.isWhitespace) }

    /// Kotlin's `trim()`: strips leading and trailing whitespace.
    var kotlinTrimmed: String {
        guard let start = firstIndex(where: { !$0.isWhitespace }),
              let end = lastIndex(where: { !$0.isWhitespace }) else { return "" }
        return String(self[start...end])
    }
}

extension CGFloat {
    /// Kotlin's `roundToInt()` rounds half **up** (`-0.5` → `0`); Swift's `rounded()`
    /// rounds half away from zero (`-0.5` → `-1`). The drag's row maths needs Kotlin's.
    var kotlinRoundToInt: Int { Int((self + 0.5).rounded(.down)) }
}
