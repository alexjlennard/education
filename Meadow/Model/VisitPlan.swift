import Foundation

enum Step: Hashable {
    case meet(String)
    case trace(String)
    case find(target: String, options: [String])
    case blend(Word)
    case build(Word, tray: [String])
    case heart(String)
    case page(Page)
}

/// Turns a visit into a short list of steps.
struct VisitPlan {
    let curriculum: Curriculum
    let progress: ReadingProgress

    func steps<R: RandomNumberGenerator>(for visit: Visit, using rng: inout R) -> [Step] {
        let lesson = curriculum.lessons[visit.lesson]
        switch visit.stage {
        case .sounds:
            let new = lesson.graphemes
            let review = reviewGraphemes(before: visit.lesson, count: new.isEmpty ? 5 : 2, using: &rng)
            let known = Set((curriculum.graphemes(before: visit.lesson) + new.filter { $0.count == 1 }).joined())
            // Patterns made of letters she can already write, like "ck", aren't traced again.
            var steps: [Step] = new.flatMap { g -> [Step] in
                g.count > 1 && known.isSuperset(of: g) ? [.meet(g)] : [.meet(g), .trace(g)]
            }
            steps += (new + review + new.shuffled(using: &rng)).prefix(6).map { find($0, lesson: visit.lesson, using: &rng) }
            return steps
        case .words:
            let review = reviewGraphemes(before: visit.lesson + 1, count: 2, using: &rng)
            let blends = Array(lesson.words.prefix(4))
            let builds = lesson.words.count > 4 ? Array(lesson.words.suffix(2)) : Array(lesson.words.prefix(2))
            return review.map { find($0, lesson: visit.lesson, using: &rng) }
                + blends.map { .blend($0) }
                + builds.map { .build($0, tray: tray(for: $0, lesson: visit.lesson, using: &rng)) }
        case .story:
            let warmUp = lesson.words.shuffled(using: &rng).prefix(2)
            return warmUp.map { .blend($0) }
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
        let others = distractors(avoiding: [target], lesson: lesson, count: 2, using: &rng)
        return .find(target: target, options: ([target] + others).shuffled(using: &rng))
    }

    func tray<R: RandomNumberGenerator>(for word: Word, lesson: Int, using rng: inout R) -> [String] {
        let extra = distractors(avoiding: word.graphemes, lesson: lesson, count: 2, using: &rng)
        return (word.graphemes + extra).shuffled(using: &rng)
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
