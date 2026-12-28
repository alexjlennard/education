import Foundation

/// What a stretch of sound was like, as told by the speech model: for every
/// 20 ms, how much less likely each phone was than the likeliest one.
struct PhoneFrames: Sendable {
    static let phones = Array("·|bcdefghijklmnoprstuvwxzæçðŋɐɑɔəɚɛɟɪɫɬɹɾʁʃʊʌʒʔʝʤʧː").map(String.init) + ["\u{303}", "\u{361}", "θ", "χ"]
    static let index = Dictionary(uniqueKeysWithValues: phones.enumerated().map { ($1, $0) })
    static let secondsPerFrame = 0.02
    /// Silence, the gap between words, and marks that only lengthen a phone.
    static let quiet = [0, 1, 50, 51, 52]

    private(set) var costs: [Float]
    /// How many frames there are before the sound itself starts.
    let before: Int
    var count: Int { costs.count / Self.phones.count }

    init(logits: [Float], before: Int = 0) {
        costs = logits
        self.before = before
        let width = Self.phones.count
        for start in stride(from: 0, to: costs.count - width + 1, by: width) {
            let best = costs[start..<start + width].max() ?? 0
            for i in start..<start + width { costs[i] -= best }
        }
    }

    subscript(frame: Int, phone: Int) -> Float { costs[frame * Self.phones.count + phone] }

    func rest(_ frame: Int) -> Float { Self.quiet.map { self[frame, $0] }.max() ?? 0 }

    /// The parts with speech in them, split where she paused.
    func utterances(pause: Int = 14) -> [Range<Int>] {
        var parts: [Range<Int>] = []
        for frame in 0..<count where rest(frame) < 0 {
            if let last = parts.last, frame - last.upperBound < pause {
                parts[parts.count - 1] = last.lowerBound..<frame + 1
            } else {
                parts.append(frame..<frame + 1)
            }
        }
        return parts.map { max(0, $0.lowerBound - 5)..<min(count, $0.upperBound + 5) }
    }

    /// The phones it heard, for tests and debugging.
    var text: String {
        var result = "", last = 0
        for frame in 0..<count {
            let phone = (0..<Self.phones.count).first { self[frame, $0] == 0 } ?? 0
            if phone != last, phone != 0 { result += Self.phones[phone] }
            last = phone
        }
        return result
    }
}

/// One place in a word and the phones that count there. The usual ways young
/// children say a sound ("wed" for "red", "fin" for "thin") cost a little.
struct PhoneSlot: Sendable {
    var phones: [(phone: Int, cost: Float)]
    /// The cost of leaving it out, if it can be.
    var skip: Float?

    init(_ exact: String, _ usual: String = "", skip: Float? = nil) {
        phones = exact.compactMap { PhoneFrames.index[String($0)] }.map { ($0, 0) }
            + usual.compactMap { PhoneFrames.index[String($0)] }.map { ($0, -1.6) }
        self.skip = skip
    }
}

enum Phonetics {
    /// The sounds taught in the app.
    static let sounds: [String: [PhoneSlot]] = [
        "a": [PhoneSlot("æ", "ɛ")], "t": [PhoneSlot("tʔɾ", "d")], "s": [PhoneSlot("s", "θzʃ")], "p": [PhoneSlot("p", "b")],
        "i": [PhoneSlot("ɪi", "ɛə")], "n": [PhoneSlot("n")], "m": [PhoneSlot("m")], "d": [PhoneSlot("dɾ", "t")],
        "g": [PhoneSlot("g", "dk")], "o": [PhoneSlot("ɑɔ", "ʌ")], "k": [PhoneSlot("k", "tg")], "e": [PhoneSlot("ɛ", "ɪæe")],
        "u": [PhoneSlot("ʌə", "ɑʊ")], "r": [PhoneSlot("ɹɚ", "w")], "h": [PhoneSlot("h")], "b": [PhoneSlot("b", "p")],
        "f": [PhoneSlot("f", "θ")], "l": [PhoneSlot("lɫ", "woʊ")], "j": [PhoneSlot("ʤ", "dʒ")], "v": [PhoneSlot("v", "bf")],
        "w": [PhoneSlot("w")], "x": [PhoneSlot("k", "t"), PhoneSlot("s", "θ")], "y": [PhoneSlot("j", "l")], "z": [PhoneSlot("z", "s")],
        "qu": [PhoneSlot("k", "t"), PhoneSlot("w", skip: -1.6)], "sh": [PhoneSlot("ʃ", "s")], "ch": [PhoneSlot("ʧ", "tʃ")],
        "th": [PhoneSlot("θð", "fds")], "ng": [PhoneSlot("ŋ", "n")],
    ]

    /// Words that aren't said the way they are spelled.
    private static let hearts: [String: [PhoneSlot]] = {
        let the = PhoneSlot("ðdθ", "v"), short = PhoneSlot("ʌəɑ", "ɪæe"), z = PhoneSlot("zs"), i = PhoneSlot("iɪ")
        let o = PhoneSlot("o", "ɔʊə"), my = [PhoneSlot("ɑ", "æʌ"), PhoneSlot("ɪi", skip: -1.6)]
        let mine = [PhoneSlot("m")] + my
        return [
            "a": [short], "the": [the, short], "is": [PhoneSlot("ɪi", "ɛ"), z], "i": my, "my": mine,
            "to": [PhoneSlot("t", "d"), PhoneSlot("uəʊ")], "go": [PhoneSlot("g", "dk"), o], "no": [PhoneSlot("n"), o],
            "has": [PhoneSlot("h"), PhoneSlot("æ", "ɛ"), z], "we": [PhoneSlot("w"), i], "he": [PhoneSlot("h"), i], "she": [PhoneSlot("ʃ", "s"), i],
            "was": [PhoneSlot("w"), PhoneSlot("ʌəɑ", "ɔ"), z], "of": [short, PhoneSlot("v", "f", skip: -1.6)],
            "said": [PhoneSlot("s", "θ"), PhoneSlot("ɛ", "ɪe"), PhoneSlot("dɾ", "t")],
        ]
    }()

    static func word(_ text: String) -> [PhoneSlot] {
        let text = text.lowercased()
        return hearts[text] ?? word(Curriculum.shared.split(text))
    }

    static func word(_ graphemes: [String]) -> [PhoneSlot] {
        var slots = graphemes.flatMap { sounds[Curriculum.shared.sound(of: $0)] ?? [] }
        // "Sits" ends in an s, "dogs" in a z.
        if graphemes.count > 1, graphemes.last == "s" { slots[slots.count - 1] = PhoneSlot("sz", "θʃ") }
        return slots
    }

    /// A letter sound on its own: perhaps with a short "uh" after it, and
    /// perhaps said twice.
    static func alone(_ sound: String) -> [PhoneSlot] {
        let own = sounds[sound] ?? []
        let after = ["a", "i", "o", "e", "u"].contains(sound) ? [] : [PhoneSlot("ʌəʊɪɛæɑ", skip: 0)]
        let again = own.map { slot in
            var slot = slot
            slot.skip = 0
            return slot
        }
        return own + after + again + after
    }

    /// How well the sound fits the slots, per slot. 0 is perfect. With
    /// `anywhere`, other speech may come before and after.
    static func fit(_ slots: [PhoneSlot], in frames: PhoneFrames, _ range: Range<Int>, anywhere: Bool = false, per: Int? = nil) -> (score: Float, end: Int) {
        let never: Float = -1e9
        let count = slots.count
        guard count > 0, !range.isEmpty else { return (never, range.lowerBound) }
        var inside = slots.map { [Float](repeating: never, count: $0.phones.count) }
        var after = [Float](repeating: never, count: count + 1)
        after[0] = 0
        var best = (score: never, end: range.lowerBound)
        for frame in range {
            if anywhere { after[0] = 0 }
            var next = inside
            for i in 0..<count {
                for (k, choice) in slots[i].phones.enumerated() {
                    // Come from the gap before, or straight from another phone.
                    var from = after[i], j = i - 1, cost: Float = 0
                    while j >= 0 {
                        for (m, other) in slots[j].phones.enumerated() where other.phone != choice.phone { from = max(from, inside[j][m] + cost) }
                        guard let skip = slots[j].skip else { break }
                        cost += skip
                        from = max(from, after[j] + cost)
                        j -= 1
                    }
                    next[i][k] = max(inside[i][k], from + choice.cost) + frames[frame, choice.phone]
                }
            }
            let rest = frames.rest(frame)
            for i in (0...count).reversed() { after[i] = max(after[i], i > 0 ? inside[i - 1].max() ?? never : never) + rest }
            inside = next
            guard anywhere || frame == range.upperBound - 1 else { continue }
            var i = count, cost: Float = 0
            while i > 0 {
                let score = max(after[i], inside[i - 1].max() ?? never) + cost
                if score > best.score { best = (score, frame + 1) }
                guard let skip = slots[i - 1].skip else { break }
                cost += skip
                i -= 1
            }
        }
        return (best.score / Float(per ?? count), best.end)
    }
}

/// Decides what she read. It leans towards believing her.
enum ReadingMatcher {
    enum Match: Int, Sendable { case none, near, exact }

    static func word(_ graphemes: [String], in frames: PhoneFrames) -> Match {
        match(Phonetics.word(graphemes), in: frames, exact: -1.5, near: -3)
    }

    /// Single sounds are much harder to tell apart than words.
    static func sound(_ sound: String, in frames: PhoneFrames) -> Match {
        match(Phonetics.alone(sound), in: frames, per: Phonetics.sounds[sound]?.count, exact: -2, near: -4)
    }

    private static func match(_ slots: [PhoneSlot], in frames: PhoneFrames, per: Int? = nil, exact: Float, near: Float) -> Match {
        // She may sound it out first and then say it, so each part counts.
        let parts = frames.utterances()
        guard let first = parts.first, let last = parts.last else { return .none }
        let whole = first.lowerBound..<last.upperBound
        let score = (parts + [whole]).map { Phonetics.fit(slots, in: frames, $0, per: per).score }.max() ?? -.infinity
        return score > exact ? .exact : score > near ? .near : .none
    }

    /// Which words of a line were read, in order, starting at `next`. She may
    /// repeat herself, and a word or two may be missed along the way. `end` is
    /// the frame after the last of them.
    static func follow(_ line: [String], from next: Int, in frames: PhoneFrames) -> (found: [Int], end: Int) {
        var found: [Int] = [], next = next, at = 0
        while next < line.count, at < frames.count {
            var hit: (word: Int, end: Int)?
            for i in next..<min(next + 3, line.count) {
                let fit = Phonetics.fit(Phonetics.word(line[i]), in: frames, at..<frames.count, anywhere: true)
                if fit.score > -1.5 {
                    hit = (i, fit.end)
                    break
                }
            }
            guard let hit else { break }
            found.append(hit.word)
            next = hit.word + 1
            at = hit.end
        }
        return (found, at)
    }
}
