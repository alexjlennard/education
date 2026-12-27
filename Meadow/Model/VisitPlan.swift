import Foundation

enum Step: Hashable {
    case seed
    case meet(String)
    case trace(String)
    case find(target: String, options: [String])
    case starts(Word, options: [String])
    case blend(Word)
    case match(Word, options: [Word])
    case build(Word, tray: [String])
    case heart(String)
    case page(Page)
}

/// Turns a visit into a short list of steps.
struct VisitPlan {
    let curriculum: Curriculum
    let progress: ReadingProgress

    func steps<R: RandomNumberGenerator>(for visit: Visit, using rng: inout R) -> [Step] {
        let i = visit.lesson
        let lesson = curriculum.lessons[i]
        switch visit.stage {
        case .sounds:
            let new = lesson.graphemes
            let known = Set((curriculum.graphemes(before: i) + new.filter { $0.count == 1 }).joined())
            // Patterns made of letters she can already write, like "ck", aren't traced again.
            var steps: [Step] = new.flatMap { g -> [Step] in
                g.count > 1 && known.isSuperset(of: g) ? [.meet(g)] : [.meet(g), .trace(g)]
            }
            let review = reviewGraphemes(before: i, count: new.isEmpty ? 4 : 1, using: &rng)
            steps += (new + review).map { find($0, lesson: i, using: &rng) }
            steps += starts(lesson: i, preferring: new, using: &rng)
            return (progress.seeds[i] == nil ? [.seed] : []) + steps
        case .words:
            let review = reviewGraphemes(before: i + 1, count: 1, using: &rng)
            let pictured = lesson.words.filter { !$0.picture.isEmpty }
            let builds = lesson.words.count > 4 ? Array(lesson.words.suffix(2)) : Array(lesson.words.prefix(2))
            return review.map { find($0, lesson: i, using: &rng) }
                + starts(lesson: i, preferring: lesson.graphemes, using: &rng)
                + lesson.words.prefix(3).map { .blend($0) }
                + pictured.suffix(2).compactMap { match($0, lesson: i, using: &rng) }
                + builds.map { .build($0, tray: tray(for: $0, lesson: i, using: &rng)) }
        case .story:
            let warmUp = lesson.words.shuffled(using: &rng)
            let pictured = warmUp.filter { !$0.picture.isEmpty }
            return warmUp.prefix(1).map { .blend($0) }
                + pictured.prefix(1).compactMap { match($0, lesson: i, using: &rng) }
                + lesson.heartWords.map { .heart($0) }
                + lesson.pages.map { .page($0) }
        }
    }

    /// Letters she has missed come first, then a random mix of older ones.
    func reviewGraphemes<R: RandomNumberGenerator>(before lesson: Int, count: Int, using rng: inout R) -> [String] {
        let taught = curriculum.graphemes(before: lesson).shuffled(using: &rng)
        let ranked = taught.enumerated().sorted {
            let a = progress.needsPractice[$0.element] ?? 0
            let b = progress.needsPractice[$1.element] ?? 0
            return a != b ? a > b : $0.offset < $1.offset
        }
        return ranked.prefix(count).map(\.element)
    }

    /// The choices never share a sound, so "c" and "k" are never offered together.
    func find<R: RandomNumberGenerator>(_ target: String, lesson: Int, using rng: inout R) -> Step {
        .find(target: target, options: choices(for: target, lesson: lesson, using: &rng))
    }

    /// Hear a picture's name and choose its first sound.
    private func starts<R: RandomNumberGenerator>(lesson: Int, preferring new: [String], using rng: inout R) -> [Step] {
        let words = curriculum.pictureWords(through: lesson).shuffled(using: &rng)
        guard let word = words.first(where: { new.contains($0.graphemes[0]) }) ?? words.first else { return [] }
        return [.starts(word, options: choices(for: word.graphemes[0], lesson: lesson, using: &rng))]
    }

    /// Read a word, then choose its picture from two or three.
    func match<R: RandomNumberGenerator>(_ word: Word, lesson: Int, using rng: inout R) -> Step? {
        var used = [word]
        for other in curriculum.pictureWords(through: lesson).shuffled(using: &rng) where used.count < 3 {
            if used.allSatisfy({ !Self.lookAlike($0.text, other.text) }) { used.append(other) }
        }
        return used.count > 1 ? .match(word, options: used.shuffled(using: &rng)) : nil
    }

    /// Pictures that could fairly answer to each other's names.
    static func lookAlike(_ a: String, _ b: String) -> Bool {
        let groups: [Set<String>] = [
            ["duck", "quack"], ["cat", "nap"], ["dad", "man", "king"], ["kid", "sad", "doll"], ["camp", "tent"],
            ["fog", "puff"], ["cap", "hat"], ["six", "ten"], ["buzz", "bug"], ["bed", "quilt"], ["jug", "cup"],
            ["hill", "path"], ["hen", "chick"], ["bus", "van", "truck"], ["pot", "pan"], ["log", "bench"],
        ]
        return a == b || groups.contains { $0.contains(a) && $0.contains(b) }
    }

    func tray<R: RandomNumberGenerator>(for word: Word, lesson: Int, using rng: inout R) -> [String] {
        let extra = distractors(avoiding: word.graphemes, lesson: lesson, count: 2, using: &rng)
        return (word.graphemes + extra).shuffled(using: &rng)
    }

    private func choices<R: RandomNumberGenerator>(for target: String, lesson: Int, using rng: inout R) -> [String] {
        ([target] + distractors(avoiding: [target], lesson: lesson, count: 2, using: &rng)).shuffled(using: &rng)
    }

    private func distractors<R: RandomNumberGenerator>(
        avoiding used: [String], lesson: Int, count: Int, using rng: inout R
    ) -> [String] {
        var sounds = Set(used.map(curriculum.sound(of:)))
        var result: [String] = []
        for g in curriculum.graphemes(through: lesson).shuffled(using: &rng) where result.count < count {
            if sounds.insert(curriculum.sound(of: g)).inserted { result.append(g) }
        }
        return result
    }
}
