import Foundation

/// Games played by ear, before any letters: beats in words, first sounds,
/// rhymes and slow words. The words are in `Resources/listening.json`.
struct ListeningGames: Decodable {
    enum Kind: String, CaseIterable { case beats, first, rhyme, slow }

    struct Beats: Decodable, Hashable { let word: String; let parts: [String] }
    struct FirstSound: Decodable { let sound: String; let words: [String] }

    enum Step: Hashable {
        case beats(Beats)
        /// `prompt` is a sound, or the word to rhyme with.
        case choose(Kind, prompt: String, target: String, options: [String])
    }

    /// How much help she gets with "Which one starts with sss?".
    enum FirstSoundHelp: String, Codable {
        /// Two pictures, and the sound is said before each word.
        case two
        /// Three pictures, and the sound is said before each word.
        case three
        /// Three words in a row, then the sound.
        case usual

        var pictures: Int { self == .two ? 2 : 3 }
        var saysSoundFirst: Bool { self != .usual }

        /// Three right in a row is getting the hang of it. Two misses in the
        /// last three is not. `tries` are the first tries since this began.
        func next(after tries: [Bool]) -> FirstSoundHelp {
            let recent = tries.suffix(3)
            if recent.count == 3, !recent.contains(false) { return self == .two ? .three : .usual }
            if recent.filter({ !$0 }).count >= 2 { return self == .usual ? .three : .two }
            return self
        }

        /// Leaves out a wrong picture or more, if there should be fewer.
        func trim(_ options: [String], keeping target: String) -> [String] {
            let others = options.filter { $0 != target }.prefix(pictures - 1)
            return options.filter { $0 == target || others.contains($0) }
        }
    }

    let beats: [Beats]
    let first: [FirstSound]
    let rhymes: [[String]]
    let slow: [String]

    static let shared: ListeningGames = loadResource("listening")

    /// What each visit plays. Tapping beats comes first because it is the easiest.
    static let visits: [[Kind]] = [
        [.beats, .first], [.beats, .rhyme], [.beats, .slow], [.first, .slow],
        [.rhyme, .slow], [.first, .rhyme], [.first, .slow], [.rhyme, .slow],
    ]

    func steps<R: RandomNumberGenerator>(for visit: Int, using rng: inout R) -> [Step] {
        let kinds = Self.visits[visit % Self.visits.count]
        // Two pictures to begin with, then three.
        let count = visit < 3 ? 2 : 3
        return kinds.flatMap { kind -> [Step] in
            switch kind {
            case .beats: return beats.shuffled(using: &rng).prefix(2).map { .beats($0) }
            // Always three here. How many she sees depends on how she is doing.
            case .first: return firstSounds(visit: visit, options: 3, using: &rng)
            case .rhyme: return rhymeSteps(options: count, using: &rng)
            case .slow: return slowSteps(options: count, using: &rng)
            }
        }
    }

    /// The first visit keeps to sounds that can be stretched: sss, mmm, fff.
    private func firstSounds<R: RandomNumberGenerator>(visit: Int, options: Int, using rng: inout R) -> [Step] {
        let pool = visit < 1 ? Array(first.prefix(3)) : first
        return pool.shuffled(using: &rng).prefix(3).map { item in
            let target = item.words.randomElement(using: &rng)!
            let others = first.filter { $0.sound != item.sound }.flatMap(\.words)
            return choice(.first, prompt: item.sound, target: target, from: others, count: options, using: &rng)
        }
    }

    private func rhymeSteps<R: RandomNumberGenerator>(options: Int, using rng: inout R) -> [Step] {
        rhymes.shuffled(using: &rng).prefix(3).map { family in
            let pair = family.shuffled(using: &rng)
            let others = rhymes.filter { $0 != family }.flatMap { $0 }
            return choice(.rhyme, prompt: pair[0], target: pair[1], from: others, count: options, using: &rng)
        }
    }

    private func slowSteps<R: RandomNumberGenerator>(options: Int, using rng: inout R) -> [Step] {
        slow.shuffled(using: &rng).prefix(3).map {
            choice(.slow, prompt: $0, target: $0, from: slow, count: options, using: &rng)
        }
    }

    private func choice<R: RandomNumberGenerator>(
        _ kind: Kind, prompt: String, target: String, from others: [String], count: Int, using rng: inout R
    ) -> Step {
        var options = [target]
        for other in others.shuffled(using: &rng) where options.count < count {
            let clear = options.allSatisfy { !VisitPlan.lookAlike($0, other) && Self.firstSound($0) != Self.firstSound(other) }
            // Words that end in the same letter nearly rhyme, which isn't fair.
            if clear, kind != .rhyme || (!VisitPlan.lookAlike(prompt, other) && prompt.last != other.last) { options.append(other) }
        }
        return .choose(kind, prompt: prompt, target: target, options: options.shuffled(using: &rng))
    }

    static func firstSound(_ word: String) -> String {
        let curriculum = Curriculum.shared
        return curriculum.sound(of: curriculum.split(word)[0])
    }

    /// The drawing for a word. Most have the same name.
    static func picture(for word: String) -> String {
        Curriculum.shared.lessons.flatMap(\.words).first { $0.text == word && !$0.picture.isEmpty }?.picture ?? word
    }
}

/// Things to do in the meadow besides the lessons. Each one practises reading.
enum Activity: Hashable {
    case listening(Int)
    case name
    case pond
    case hunt

    var key: String {
        switch self {
        case .listening: return "listening"
        case .name: return "name"
        case .pond: return "pond"
        case .hunt: return "hunt"
        }
    }
}

/// One tile of her name, with the sound it makes there.
struct NameLetter: Hashable {
    let text: String
    /// Nil when the letter is silent, like the e in "Jane".
    let sound: String?

    static func letters(in name: String) -> [NameLetter] {
        let curriculum = Curriculum.shared
        let vowels: Set<Character> = ["a", "e", "i", "o", "u"]
        let clean = name.filter(\.isLetter)
        var parts: [String] = []
        for part in curriculum.split(clean.lowercased()) {
            if part == "e", parts.last == "e" { parts[parts.count - 1] = "ee" } else { parts.append(part) }
        }
        return parts.enumerated().map { i, part in
            var sound = curriculum.grapheme(part)?.sound
            let isLast = i == parts.count - 1 && i > 0
            let afterVowel = isLast && parts[i - 1].last.map(vowels.contains) == true
            if part == "ee" || (part == "y" && isLast && !afterVowel) { sound = "ee" }
            if part == "e", isLast, i > 1, !afterVowel { sound = nil }
            return NameLetter(text: i == 0 ? part.prefix(1).uppercased() + part.dropFirst() : part, sound: sound)
        }
    }
}
