import SwiftUI
import UIKit

// What the composer's text attributes cannot draw — Compose's `drawWithContent` over
// the text field (MC:2581-2688): the inline-code box (a rounded background and a 1 pt
// border), the blockquote bar, and the bullet that replaces a list's `-`.
//
// The ranges come from the controller's state (plain-text offsets, UTF-16); the text
// view turns them into rects through `UITextInput`, which works on TextKit 1 and 2
// alike, and draws them on a layer behind its text.

/// One line of the composer's text, as Compose classifies it for display (MC:2737-2926).
struct ComposerLine: Equatable {
    enum Kind: Equatable {
        case plain
        /// `- ` — shown as `•  `.
        case bullet
        /// `> ` — shown as three spaces beside a bar.
        case blockquote
        /// `N. ` — the number, the dot and the space are bold; the associated value is
        /// that prefix's length.
        case ordered(prefixLength: Int)
    }

    /// UTF-16 offset of the line's first character.
    let start: Int
    /// UTF-16 length, without the newline.
    let length: Int
    let kind: Kind
}

enum ComposerLines {

    /// Compose's `^\d+\. .*`, ASCII digits as in Java's regex (MC:2912).
    static func orderedPrefixLength(_ line: String) -> Int? {
        let units = Array(line.utf16)
        var i = 0
        while i < units.count, (0x30...0x39).contains(units[i]) { i += 1 }
        guard i > 0, i + 1 < units.count, units[i] == 0x2E, units[i + 1] == 0x20 else { return nil }
        return i + 2                                  // `dotIdx + 2` (MC:2913-2918)
    }

    /// The text's lines, split on `\n` as Kotlin's `split("\n")` — an empty text is one
    /// empty line, and a trailing newline adds an empty last line.
    static func lines(of text: String) -> [ComposerLine] {
        var out: [ComposerLine] = []
        var start = 0
        for piece in text.components(separatedBy: "\n") {
            let length = piece.utf16.count
            let kind: ComposerLine.Kind
            if piece.hasPrefix("- ") {
                kind = .bullet
            } else if piece.hasPrefix("> ") {
                kind = .blockquote
            } else if let n = orderedPrefixLength(piece) {
                kind = .ordered(prefixLength: n)
            } else {
                kind = .plain
            }
            out.append(ComposerLine(start: start, length: length, kind: kind))
            start += length + 1
        }
        return out
    }
}

/// A shape drawn behind the composer's text.
enum ComposerTextDecoration: Equatable {
    /// An inline-code run: v5's character background — the run's line boxes filled, square,
    /// and stroked only when `stroke` is visible (RTFM:176-181; Compose's box, MC:2584-2625).
    case codeBox(NSRange, fill: UIColor, stroke: UIColor)
    /// A run of consecutive blockquote lines. `insetTop` / `insetBottom`: the run does not
    /// start the text / does not end it, so the bar is pulled in from the run's lines
    /// (MC:2669-2670); at the text's edge it runs to the view's, as v5's bar spans the
    /// input (CCMC:597-602).
    case quoteBar(NSRange, color: UIColor, insetTop: Bool, insetBottom: Bool)
    /// The bullet drawn over a list line's `-` (MC:2743, 2905-2909).
    case bullet(location: Int, font: UIFont, color: UIColor)
}

@MainActor
enum ComposerTextDecorations {

    /// v5 draws inline code as a character background: no padding, no corner (RTFM:176-181).
    static let codeBoxPadding = CGSize.zero
    static let codeBoxCornerRadius: CGFloat = 0
    /// v5's bar: 4 wide, radius 2, 2 in at the top and bottom, 2 outside the text view's
    /// leading edge (CCMC:68-74, 597-602).
    static let barWidth: CGFloat = 4
    static let barCornerRadius: CGFloat = 2
    static let barInset: CGFloat = 2
    static let barLeading: CGFloat = -2
    /// How far the decoration layer reaches past the text view's leading edge, for the bar.
    static let leadingOutset: CGFloat = -barLeading

    /// The decorations for `text` and its spans — none unless formats render (MC:2575).
    static func decorations(text: String, spans: [RichTextSpan],
                            appearance a: ComposerTextAppearance) -> [ComposerTextDecoration] {
        guard a.renderFormats, !text.isEmpty else { return [] }
        let length = text.utf16.count
        var out: [ComposerTextDecoration] = []

        for span in spans where span.formats.contains(.inlineCode) {
            let start = min(max(0, span.start), length)
            let end = min(max(start, span.end), length)
            guard end > start else { continue }
            out.append(.codeBox(NSRange(location: start, length: end - start),
                                fill: a.inlineCodeBackgroundColor, stroke: a.inlineCodeBorderColor))
        }

        let lines = ComposerLines.lines(of: text)
        let bold = ComposerTextRenderer.boldFont(a.font)
        var blockFirst = -1
        var blockEnd = -1
        for (index, line) in lines.enumerated() {
            let isQuote = line.kind == .blockquote
            if line.kind == .bullet {
                out.append(.bullet(location: line.start, font: bold, color: a.textColor))
            }
            if isQuote {
                if blockFirst == -1 { blockFirst = line.start }
                blockEnd = line.start + line.length
            }
            let isLast = index == lines.count - 1
            if (!isQuote || isLast) && blockFirst >= 0 {
                out.append(.quoteBar(NSRange(location: blockFirst, length: max(0, blockEnd - blockFirst)),
                                     color: a.blockquoteBarColor,
                                     insetTop: blockFirst > 0,
                                     insetBottom: !isLast || !isQuote))
                blockFirst = -1
                blockEnd = -1
            }
        }
        return out
    }
}

/// The layer behind a composer text view's text that draws its decorations.
final class ComposerTextDecorationView: UIView {
    weak var textView: ComposerUITextView?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        contentMode = .redraw
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func draw(_ rect: CGRect) {
        guard let tv = textView, let ctx = UIGraphicsGetCurrentContext() else { return }
        // The layer starts `leadingOutset` before the text view's edge (the bar sits
        // outside it); draw in the text view's coordinates.
        ctx.translateBy(x: ComposerTextDecorations.leadingOutset, y: 0)
        let textLength = (tv.text as NSString).length
        for decoration in tv.decorations {
            switch decoration {
            case let .codeBox(range, fill, stroke):
                guard let box = Self.bounds(of: range, in: tv, textLength: textLength) else { continue }
                let r = box.insetBy(dx: -ComposerTextDecorations.codeBoxPadding.width,
                                    dy: -ComposerTextDecorations.codeBoxPadding.height)
                let path = UIBezierPath(roundedRect: r, cornerRadius: ComposerTextDecorations.codeBoxCornerRadius)
                ctx.setFillColor(fill.cgColor)
                path.fill()
                if stroke.cgColor.alpha > 0 {
                    let border = UIBezierPath(roundedRect: r.insetBy(dx: 0.5, dy: 0.5),
                                              cornerRadius: ComposerTextDecorations.codeBoxCornerRadius)
                    border.lineWidth = 1
                    stroke.setStroke()
                    border.stroke()
                }
            case let .quoteBar(range, color, insetTop, insetBottom):
                let probe = range.length > 0 ? range : NSRange(location: range.location, length: 0)
                guard let box = Self.bounds(of: probe, in: tv, textLength: textLength) else { continue }
                let inset = ComposerTextDecorations.barInset
                let top = (insetTop ? box.minY : 0) + inset
                let bottom = (insetBottom ? box.maxY : bounds.height) - inset
                guard bottom > top else { continue }
                let bar = CGRect(x: ComposerTextDecorations.barLeading, y: top,
                                 width: ComposerTextDecorations.barWidth, height: bottom - top)
                color.setFill()
                UIBezierPath(roundedRect: bar, cornerRadius: ComposerTextDecorations.barCornerRadius).fill()
            case let .bullet(location, font, color):
                guard location < textLength,
                      let r = Self.bounds(of: NSRange(location: location, length: 1), in: tv, textLength: textLength)
                else { continue }
                ("•" as NSString).draw(at: CGPoint(x: r.minX, y: r.minY),
                                       withAttributes: [.font: font, .foregroundColor: color])
            }
        }
    }

    /// The union of `range`'s line rects in the text view — Compose's
    /// `getPathForRange(…).getBounds()` (MC:2590-2591).
    static func bounds(of range: NSRange, in tv: UITextView, textLength: Int) -> CGRect? {
        guard range.location >= 0, NSMaxRange(range) <= textLength,
              let start = tv.position(from: tv.beginningOfDocument, offset: range.location),
              let end = tv.position(from: start, offset: range.length),
              let textRange = tv.textRange(from: start, to: end) else { return nil }
        if range.length == 0 {
            let caret = tv.caretRect(for: start)
            return caret.isNull || caret.isInfinite ? nil : caret
        }
        let rects = tv.selectionRects(for: textRange).map(\.rect).filter { !$0.isNull && !$0.isEmpty }
        guard var union = rects.first else { return nil }
        for r in rects.dropFirst() { union = union.union(r) }
        return union
    }
}
