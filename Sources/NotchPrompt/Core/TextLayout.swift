import AppKit

struct WrappedLine: Equatable {
    var text: String
    var words: Int
    /// Reading weight: blank lines count as one beat.
    var weight: Double { Double(max(words, 1)) }
}

struct WrappedScript: Equatable {
    var lines: [WrappedLine]
    var lineHeight: CGFloat
}

enum TextLayout {
    static func font(size: CGFloat) -> NSFont { .systemFont(ofSize: size, weight: .semibold) }

    /// Wraps `text` exactly as a centered, word-wrapping label of `width` would, via TextKit.
    static func wrap(_ text: String, fontSize: CGFloat, width: CGFloat) -> WrappedScript {
        let font = font(size: fontSize)
        let storage = NSTextStorage(string: text, attributes: [.font: font])
        let manager = NSLayoutManager()
        let container = NSTextContainer(size: NSSize(width: max(width, 1), height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        manager.ensureLayout(for: container)

        let ns = text as NSString
        var lines: [WrappedLine] = []
        manager.enumerateLineFragments(forGlyphRange: manager.glyphRange(for: container)) { _, _, _, glyphRange, _ in
            let chars = manager.characterRange(forGlyphRange: glyphRange, actualGlyphRange: nil)
            let s = ns.substring(with: chars).trimmingCharacters(in: .whitespacesAndNewlines)
            lines.append(WrappedLine(text: s, words: wordCount(s)))
        }
        return WrappedScript(lines: lines, lineHeight: ceil(manager.defaultLineHeight(for: font)))
    }

    /// The script as reading beats: every word, and one empty beat per blank line. Same scale as the engine's progress.
    static func beats(_ s: String) -> [Substring] {
        var paragraphs = s.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        if paragraphs.last?.isEmpty == true { paragraphs.removeLast() }
        return paragraphs.flatMap { p -> [Substring] in
            let words = p.split(whereSeparator: \.isWhitespace)
            return words.isEmpty ? [""] : words
        }
    }

    /// Where a reading position ends up after an edit: the reader stays on the same word.
    static func carry(_ position: Double, from old: String, to new: String) -> Double {
        guard position > 0 else { return 0 }                                        // not started: new opening words count too
        let a = beats(old), b = beats(new), here = Int(position)
        let same = zip(a, b).prefix { $0 == $1 }.count
        if same > here || same == a.count { return position }                       // the edit is further on
        let tail = zip(a.dropFirst(same).reversed(), b.dropFirst(same).reversed()).prefix { $0 == $1 }.count
        if a.count - tail <= here { return position + Double(b.count - a.count) }   // the edit is behind
        return Double(same)                                                         // the word itself was edited
    }

    static func wordCount(_ s: String) -> Int {
        s.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
    }
}
