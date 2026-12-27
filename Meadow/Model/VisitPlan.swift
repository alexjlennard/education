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
        if visit.isPractice { return practice(after: i, using: &rng) }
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
            let review = reviewGraphemes(before: i + 1, count: 2, using: &rng)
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
            let unsure = lesson.graphemes.filter { !progress.isSolid($0) }.prefix(2)
            return warmUp.prefix(1).map { .blend($0) }
                + unsure.map { find($0, lesson: i, using: &rng) }
                + pictured.prefix(1).compactMap { match($0, lesson: i, using: &rng) }
                + lesson.heartWords.map { .heart($0) }
                + lesson.pages.map { .page($0) }
        }
    }

    /// Hears up to three shaky sounds again, then picks each one out twice with
    /// something different in between.
    private func practice<R: RandomNumberGenerator>(after i: Int, using rng: inout R) -> [Step] {
        let shaky = Array(progress.shakySounds(before: i + 1, in: curriculum).prefix(3))
        let words = curriculum.lessons.prefix(i + 1).flatMap(\.words).shuffled(using: &rng)
        var steps: [Step] = shaky.map { .meet($0) }
        steps += shaky.shuffled(using: &rng).map { find($0, lesson: i, using: &rng) }
        steps += shaky.prefix(1).filter { $0.count == 1 }.map { .trace($0) }
        let named = curriculum.pictureWords(through: i).contains { shaky.contains($0.graphemes[0]) }
        steps += named ? starts(lesson: i, preferring: shaky, using: &rng) : shaky.prefix(1).map { find($0, lesson: i, using: &rng) }
        steps += shaky.shuffled(using: &rng).map { find($0, lesson: i, using: &rng) }
        // She ends by using a sound she has just practised.
        steps += words.filter { !Set($0.graphemes).isDisjoint(with: shaky) }.prefix(1).map { .blend($0) }
        return steps
    }

    /// Letters she has missed come first, then any that aren't solid, then a mix.
    func reviewGraphemes<R: RandomNumberGenerator>(before lesson: Int, count: Int, using rng: inout R) -> [String] {
        let taught = curriculum.graphemes(before: lesson).shuffled(using: &rng)
        let ranked = taught.enumerated().sorted {
            let a = progress.needsPractice[$0.element] ?? 0
            let b = progress.needsPractice[$1.element] ?? 0
            if a != b { return a > b }
            let solid = (progress.isSolid($0.element), progress.isSolid($1.element))
            return solid.0 != solid.1 ? solid.1 : $0.offset < $1.offset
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
