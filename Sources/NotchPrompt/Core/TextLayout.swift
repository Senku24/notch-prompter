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

    static func wordCount(_ s: String) -> Int {
        s.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
    }
}
