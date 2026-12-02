import Foundation

// The View toolkit's composer edits an Android `Editable` — a `SpannableStringBuilder`
// whose spans are objects with a start, an end and point/mark flags, and which moves
// every span, and the selection, when its text is replaced. Its whole rich-text engine
// (`FormatSpanWatcher`, `RichTextSpanManager`, `MarkdownConverter`, the mention helpers)
// is written against those rules, and its bugs come from them. So the UIKit composer
// keeps its text in this port of that class instead of in `NSTextStorage`, whose
// attribute runs have no identity and no flags: the composer's text view shows it
// (`ComposerTextView`) and reports its edits back to it.
//
// Offsets are UTF-16 code units, as Kotlin's `CharSequence` indices are.

/// How a span's ends behave when text is inserted at them — Android's `Spanned` flags.
/// A start that is inclusive is a MARK (it stays before text inserted at it); an end that
/// is inclusive is a POINT (it moves after it).
enum SpanFlag: Hashable, Sendable {
    /// `SPAN_EXCLUSIVE_EXCLUSIVE` — POINT start, MARK end.
    case exclusiveExclusive
    /// `SPAN_INCLUSIVE_INCLUSIVE` — MARK start, POINT end.
    case inclusiveInclusive
    /// `SPAN_INCLUSIVE_EXCLUSIVE` — MARK start, MARK end.
    case inclusiveExclusive
    /// `SPAN_EXCLUSIVE_INCLUSIVE` — POINT start, POINT end (the selection's flags).
    case exclusiveInclusive

    var startIsPoint: Bool { self == .exclusiveExclusive || self == .exclusiveInclusive }
    var endIsPoint: Bool { self == .inclusiveInclusive || self == .exclusiveInclusive }
}

/// Android's `TextWatcher`, called around every change to a ``ComposerEditable``.
@MainActor
protocol ComposerTextWatcher: AnyObject {
    func beforeTextChanged(_ s: ComposerEditable, start: Int, count: Int, after: Int)
    func onTextChanged(_ s: ComposerEditable, start: Int, before: Int, count: Int)
    func afterTextChanged(_ s: ComposerEditable)
}

/// A port of Android's `SpannableStringBuilder` as an `Editable`, with the selection an
/// `EditText` keeps on it.
@MainActor
final class ComposerEditable {

    struct Entry {
        let span: AnyObject
        var start: Int
        var end: Int
        var flags: SpanFlag
    }

    private let storage: NSMutableString
    private(set) var entries: [Entry] = []
    /// The text watchers, in the order they were added — `addTextChangedListener`.
    private(set) var watchers: [ComposerTextWatcher] = []
    /// Nesting depth of changes in progress; a watcher that edits the text re-enters.
    private(set) var changeDepth = 0

    /// The selection — Android keeps it as two POINT spans (`Selection.SELECTION_START`
    /// / `SELECTION_END`), so it moves with the text as they do.
    private(set) var selectionStart = 0
    private(set) var selectionEnd = 0

    /// Called after the selection moved, with the new bounds — `EditText.onSelectionChanged`.
    var onSelectionChanged: ((_ start: Int, _ end: Int) -> Void)?
    /// Called when an outermost change — with every change its watchers made — is done.
    var onChangeCompleted: (() -> Void)?

    init(_ text: String = "") {
        storage = NSMutableString(string: text)
        selectionStart = storage.length
        selectionEnd = storage.length
    }

    /// A copy with the same text and spans (the span objects are shared, as
    /// `SpannableStringBuilder(CharSequence)` shares them) — no watchers, no selection.
    init(copying other: ComposerEditable) {
        storage = NSMutableString(string: other.string)
        entries = other.entries
        selectionStart = storage.length
        selectionEnd = storage.length
    }

    // MARK: - CharSequence

    var string: String { storage as String }
    var length: Int { storage.length }
    var isEmpty: Bool { storage.length == 0 }

    /// The UTF-16 unit at `index` — Kotlin's `text[index]`.
    func unit(at index: Int) -> UInt16 { storage.character(at: index) }

    /// Whether the unit at `index` is `character` (a single UTF-16 unit).
    func isChar(_ index: Int, _ character: Character) -> Bool {
        guard index >= 0, index < storage.length, let u = character.utf16.first else { return false }
        return storage.character(at: index) == u
    }

    func substring(_ start: Int, _ end: Int) -> String {
        storage.substring(with: NSRange(location: start, length: end - start))
    }

    // MARK: - Watchers

    func addTextChangedListener(_ watcher: ComposerTextWatcher) { watchers.append(watcher) }

    func removeTextChangedListener(_ watcher: ComposerTextWatcher) {
        watchers.removeAll { $0 === watcher }
    }

    // MARK: - Editing

    /// `replace(start, end, text)` — replaces `[start, end)` and moves every span as
    /// `SpannableStringBuilder.change` does; the watchers see the change.
    func replace(_ start: Int, _ end: Int, _ text: String) {
        replace(start, end, ComposerEditable(text), copySpans: false)
    }

    /// `replace(start, end, spanned)` — the source's spans are copied in, offset.
    func replace(_ start: Int, _ end: Int, _ source: ComposerEditable, copySpans: Bool = true) {
        precondition(start >= 0 && start <= end && end <= length, "replace(\(start), \(end)) on length \(length)")
        let before = end - start
        let count = source.length
        let snapshot = watchers
        for w in snapshot { w.beforeTextChanged(self, start: start, count: before, after: count) }
        changeDepth += 1
        let oldSelection = (selectionStart, selectionEnd)
        change(start, end, source.string)
        if copySpans {
            for e in source.entries where !entries.contains(where: { $0.span === e.span }) {
                entries.append(Entry(span: e.span, start: e.start + start, end: e.end + start, flags: e.flags))
            }
        }
        for w in snapshot { w.onTextChanged(self, start: start, before: before, count: count) }
        for w in snapshot { w.afterTextChanged(self) }
        changeDepth -= 1
        // The selection spans are span watchers' business, told after the text watchers.
        if (selectionStart, selectionEnd) != oldSelection {
            onSelectionChanged?(selectionStart, selectionEnd)
        }
        if changeDepth == 0 { onChangeCompleted?() }
    }

    /// `EditText.setText(text)`: the text is replaced by a fresh `Editable` built from
    /// `source` — the old spans go, the source's come — the watchers see `(0, old, new)`,
    /// and the selection goes to the start, as `ArrowKeyMovementMethod.initialize` puts it.
    func setText(_ source: ComposerEditable) {
        let before = length
        let count = source.length
        let snapshot = watchers
        for w in snapshot { w.beforeTextChanged(self, start: 0, count: before, after: count) }
        changeDepth += 1
        storage.setString(source.string)
        entries = source.entries
        // The movement method places the selection before the text watchers run.
        selectionStart = 0
        selectionEnd = 0
        onSelectionChanged?(0, 0)
        for w in snapshot { w.onTextChanged(self, start: 0, before: before, count: count) }
        for w in snapshot { w.afterTextChanged(self) }
        changeDepth -= 1
        if changeDepth == 0 { onChangeCompleted?() }
    }

    func setText(_ text: String) { setText(ComposerEditable(text)) }

    func insert(_ index: Int, _ text: String) { replace(index, index, text) }

    func delete(_ start: Int, _ end: Int) { replace(start, end, "") }

    /// `append(text)`.
    func append(_ text: String) { replace(length, length, text) }

    /// `clear()` — all text removed; spans with it.
    func clear() { replace(0, length, "") }

    /// The span and selection arithmetic of `SpannableStringBuilder.change`.
    private func change(_ start: Int, _ end: Int, _ text: String) {
        let newLength = (text as NSString).length
        let replaced = end - start
        let delta = newLength - replaced
        storage.replaceCharacters(in: NSRange(location: start, length: replaced), with: text)

        func pure(_ pos: Int, point: Bool) -> Int {
            // Pure insertion: a MARK at the point stays before the new text, a POINT moves after.
            if pos < start { return pos }
            if pos > start { return pos + newLength }
            return point ? pos + newLength : pos
        }

        func bound(_ pos: Int, point: Bool) -> Int {
            if pos < start { return pos }
            if pos == end { return start + newLength }
            if pos > end { return pos + delta }
            if pos == start { return start }
            // Strictly inside the replaced range.
            return point ? start + newLength : start
        }

        if replaced == 0 {
            for i in entries.indices {
                entries[i].start = pure(entries[i].start, point: entries[i].flags.startIsPoint)
                entries[i].end = pure(entries[i].end, point: entries[i].flags.endIsPoint)
            }
            selectionStart = pure(selectionStart, point: true)
            selectionEnd = pure(selectionEnd, point: true)
            return
        }

        // Exclusive-exclusive spans that the change leaves empty are removed first.
        let textIsRemoved = newLength == 0
        entries.removeAll { e in
            e.flags == .exclusiveExclusive
                && e.start >= start && e.start < end
                && e.end >= start && e.end <= end
                && (textIsRemoved || e.start > start || e.end < end)
        }
        for i in entries.indices {
            entries[i].start = bound(entries[i].start, point: entries[i].flags.startIsPoint)
            entries[i].end = bound(entries[i].end, point: entries[i].flags.endIsPoint)
        }
        selectionStart = bound(selectionStart, point: true)
        selectionEnd = bound(selectionEnd, point: true)
    }

    // MARK: - Spans

    /// `setSpan(what, start, end, flags)`. An existing span is moved in place, keeping its
    /// order; a zero-length exclusive-exclusive span is refused, as Android logs and ignores it.
    func setSpan(_ span: AnyObject, _ start: Int, _ end: Int, _ flags: SpanFlag) {
        precondition(start >= 0 && start <= end && end <= length, "setSpan(\(start), \(end)) on length \(length)")
        if flags == .exclusiveExclusive && start == end { return }
        if let i = entries.firstIndex(where: { $0.span === span }) {
            entries[i].start = start
            entries[i].end = end
            entries[i].flags = flags
        } else {
            entries.append(Entry(span: span, start: start, end: end, flags: flags))
        }
    }

    func removeSpan(_ span: AnyObject) {
        entries.removeAll { $0.span === span }
    }

    /// `getSpanStart` — -1 when the span is not attached.
    func spanStart(_ span: AnyObject) -> Int { entries.first { $0.span === span }?.start ?? -1 }
    func spanEnd(_ span: AnyObject) -> Int { entries.first { $0.span === span }?.end ?? -1 }
    func spanFlags(_ span: AnyObject) -> SpanFlag? { entries.first { $0.span === span }?.flags }

    /// `getSpans(queryStart, queryEnd, kind)` — spans touching the range, in insertion
    /// order. A non-empty span only touching a non-empty range at an edge is left out.
    func spans<T>(_ queryStart: Int, _ queryEnd: Int, _ kind: T.Type) -> [T] {
        entries.compactMap { e -> T? in
            guard let s = e.span as? T else { return nil }
            if e.start > queryEnd || e.end < queryStart { return nil }
            if e.start != e.end && queryStart != queryEnd {
                if e.start == queryEnd || e.end == queryStart { return nil }
            }
            return s
        }
    }

    /// Every attached span of `kind`.
    func allSpans<T>(_ kind: T.Type) -> [T] { spans(0, length, kind) }

    // MARK: - Selection

    /// `setSelection(index)` / `setSelection(start, stop)`.
    func setSelection(_ start: Int, _ end: Int? = nil) {
        let s = min(max(0, start), length)
        let e = min(max(0, end ?? start), length)
        guard (s, e) != (selectionStart, selectionEnd) else { return }
        selectionStart = s
        selectionEnd = e
        onSelectionChanged?(s, e)
    }

    /// Sets the selection without telling anyone — used when mirroring the text view's own.
    func adoptSelection(_ start: Int, _ end: Int) {
        selectionStart = min(max(0, start), length)
        selectionEnd = min(max(0, end), length)
    }
}
