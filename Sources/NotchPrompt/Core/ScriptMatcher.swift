import Foundation

/// One spoken word of the script and where it sits on the engine's progress scale.
struct ScriptWord: Equatable {
    var key: String
    /// Engine progress at which this word starts, and how much of it the word takes ("state-of-the-art" is four words in one beat).
    var start: Double
    var length = 1.0
}

/// Finds the reader's place in the script from recognised words. Pure: it moves only on matching *words*, never on sound,
/// so silence, noise and ad-libs leave the script where it is.
struct ScriptMatcher {
    /// How many of the latest heard words are compared.
    static let tail = 8
    static let lookAhead = 40
    /// Words already read are kept in view of the matcher as context only; voice never moves the script backwards.
    static let lookBehind = 2 * tail

    let words: [ScriptWord]

    init(lines: [WrappedLine]) {
        var out: [ScriptWord] = []
        var offset = 0.0
        for line in lines {
            let parts = line.text.split(whereSeparator: \.isWhitespace)
            for (i, part) in parts.enumerated() {
                let keys = Self.tokens(String(part)), length = 1 / Double(max(keys.count, 1))
                for (k, key) in keys.enumerated() { out.append(ScriptWord(key: key, start: offset + Double(i) + Double(k) * length, length: length)) }
            }
            offset += line.weight
        }
        words = out
    }

    static func normalize(_ s: String) -> String {
        String(s.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) })
    }

    /// The script and the recognised speech are cut up the same way.
    static func tokens(_ text: String) -> [String] {
        text.split(whereSeparator: { $0.isWhitespace || "-‐‑–—/…".contains($0) }).map { normalize(String($0)) }.filter { !$0.isEmpty }
    }

    /// Index of the next word to read at `progress`. Partway through the last word that is still the last word, so saying it can finish the script.
    func cursor(at progress: Double) -> Int {
        var lo = 0, hi = words.count
        while lo < hi { let m = (lo + hi) / 2; if words[m].start + words[m].length / 2 < progress { lo = m + 1 } else { hi = m } }
        return min(lo, max(words.count - 1, 0))
    }

    /// New index of the next word to read, or nil when the heard words don't place the reader with confidence.
    /// Small steps forward need little evidence; a jump needs a run of words that fits one place clearly better than any other.
    func advance(from cursor: Int, heard: [String]) -> Int? {
        let spoken = Array(heard.suffix(Self.tail))
        guard !spoken.isEmpty, !words.isEmpty else { return nil }
        let lo = max(0, cursor - Self.lookBehind), hi = min(words.count, cursor + Self.lookAhead)
        guard lo < hi else { return nil }

        // Local alignment that must finish on the last or second-to-last heard word (the newest one may be half-recognised).
        struct Cell { var score = 0.0, hits = 0, strong = 0 }
        var prev = [Cell](repeating: Cell(), count: hi - lo + 1)
        var best: (index: Int, cell: Cell, rank: Double)?
        var runnerUp = 0.0, alreadyRead = 0.0, justRead = 0.0
        for (i, w) in spoken.enumerated() {
            var row = [Cell](repeating: Cell(), count: hi - lo + 1)
            for j in 1...(hi - lo) {
                let target = words[lo + j - 1].key
                let sim = Self.similarity(w, target)
                var c = Cell()
                if sim > 0 {
                    c = prev[j - 1]
                    c.score += sim * (target.count <= 3 ? 0.6 : 1); c.hits += 1; if target.count > 3 { c.strong += 1 }
                } else {
                    c = prev[j - 1]; c.score -= 0.7
                }
                if prev[j].score - 0.5 > c.score { c = prev[j]; c.score -= 0.5 }        // extra word spoken
                if row[j - 1].score - 0.5 > c.score { c = row[j - 1]; c.score -= 0.5 }  // script word skipped
                if c.score <= 0 { c = Cell() }
                row[j] = c
                if sim > 0, i >= spoken.count - 2, lo + j <= cursor { alreadyRead = max(alreadyRead, c.score); if lo + j == cursor { justRead = c.score } }
                if sim > 0, i >= spoken.count - 2, lo + j >= cursor {
                    let next = lo + j
                    let rank = c.score - Double(next - cursor) * 0.04
                    if let b = best {
                        if rank > b.rank {
                            if abs(b.index - next) > 3 { runnerUp = max(runnerUp, b.cell.score) }
                            best = (next, c, rank)
                        } else if abs(b.index - next) > 3 { runnerUp = max(runnerUp, c.score) }
                    } else { best = (next, c, rank) }
                }
            }
            prev = row
        }
        guard let b = best else { return nil }
        let step = b.index - cursor
        // Words that fit what was read before better than anything further on, or that end on the word just read, are no news.
        // Fitting both places about equally well, a word left out at most, they are the second reading of a sentence that comes twice.
        guard b.cell.score > alreadyRead - 0.6, b.cell.score > justRead + 1e-9 || step == 1 else { return nil }
        switch step {
        case ...0: return nil
        case 1...4: return b.cell.score >= 0.6 && (b.cell.hits >= 2 || step <= 2) ? b.index : nil
        case 5...10: return b.cell.hits >= 3 && b.cell.score >= 2.2 ? b.index : nil
        default:   // skipped ahead
            return b.cell.hits >= 4 && b.cell.strong >= 2 && b.cell.score >= 3.2 && b.cell.score - runnerUp >= 0.8 ? b.index : nil
        }
    }

    /// Engine progress for a word index; the end once every word was heard.
    func progress(of index: Int, total: Double) -> Double {
        index >= words.count ? total : words[index].start
    }

    /// Unusual words, offered to the recogniser as hints.
    var hints: [String] {
        Array(Set(words.map(\.key).filter { $0.count >= 7 })).sorted().prefix(100).map { $0 }
    }

    /// 1 when the heard word `a` is the script's word `b`, less for a near miss, 0 for a different one.
    static func similarity(_ a: String, _ b: String) -> Double {
        if a == b { return 1 }
        let n = max(a.count, b.count), m = min(a.count, b.count)
        guard m >= 4 else { return 0 }
        guard n - m <= 3 else { return b.hasPrefix(a) ? 0.5 : 0 }   // the start of a word still being said, "dash" for "dashboard": too little on its own
        let allowed = n >= 8 ? 2 : 1
        if a.hasPrefix(b) || b.hasPrefix(a) { return 0.8 }          // plurals, "-ing", half-heard words
        return editDistance(Array(a), Array(b), limit: allowed) <= allowed ? 0.8 : 0
    }

    private static func editDistance(_ a: [Character], _ b: [Character], limit: Int) -> Int {
        if abs(a.count - b.count) > limit { return limit + 1 }
        var row = Array(0...b.count)
        for i in 1...a.count {
            var diag = row[0]; row[0] = i
            for j in 1...b.count {
                let cost = min(diag + (a[i - 1] == b[j - 1] ? 0 : 1), row[j] + 1, row[j - 1] + 1)
                diag = row[j]; row[j] = cost
            }
        }
        return row[b.count]
    }
}
