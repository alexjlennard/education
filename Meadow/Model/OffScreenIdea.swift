import Foundation

/// Short games to play together without a screen, matched to how far she has got.
struct OffScreenIdea {
    enum Level { case listening, letters, words }

    let level: Level
    let title: String
    /// `*` stands for a letter she is learning, or a word she has practised, and
    /// `#` for the two or three letters she is working on.
    let text: String

    static let all: [OffScreenIdea] = [
        .init(level: .listening, title: "Slow-motion words", text: "At the table, ask for things very slowly: \u{201C}Can you pass the c-u-p?\u{201D} Stretch the sounds and let her guess."),
        .init(level: .listening, title: "Clap your names", text: "Clap once for each part of everyone's name. Whose name has the most claps?"),
        .init(level: .listening, title: "Silly rhymes", text: "In the bath, take turns rhyming with one word: duck, truck, muck. Made-up words count."),
        .init(level: .listening, title: "I spy with sounds", text: "\u{201C}I spy something that starts with mmm.\u{201D} Say the sound, not the letter's name, and pick things she can see."),
        .init(level: .listening, title: "Finish the rhyme", text: "Read a rhyming book she knows and stop before the rhyming word. Let her fill it in."),
        .init(level: .listening, title: "Robot walk", text: "Give robot orders in slow sounds: \u{201C}Touch your l-e-g. Now h-o-p.\u{201D} Then let her be the robot's boss."),
        .init(level: .listening, title: "Stretchy words", text: "Say a short word slowly while you both stretch your arms wide: \u{201C}sss-uuu-nnn\u{201D}. Then clap and say it fast: \u{201C}sun!\u{201D}"),
        .init(level: .listening, title: "Sound statues", text: "Dance around while you call out words. When she hears one that starts with sss, she freezes like a statue."),
        .init(level: .letters, title: "Letter hunt", text: "On your next walk or shop, look for the letter *. Each time you find one, say its sound together."),
        .init(level: .letters, title: "Write it big", text: "Draw a big * in sand, flour or bath foam with one finger, saying its sound as you go."),
        .init(level: .letters, title: "Sound bag", text: "Put three things in a bag. She pulls one out, says what it is, then says the sound it starts with."),
        .init(level: .letters, title: "Jump to it", text: "Write # on big pieces of paper and spread them on the floor. Call out a sound and let her jump on its letter."),
        .init(level: .letters, title: "Say it and throw it", text: "Tape # to a wall. She says a letter's sound, then throws a soft ball or rolled-up sock at it."),
        .init(level: .letters, title: "Sound delivery", text: "Put # at the far end of the room. Ask for one by its sound, and let her run and bring it back to you."),
        .init(level: .letters, title: "Name labels", text: "Write everyone's name on paper and put them on chairs. Talk about the sound each one starts with."),
        .init(level: .words, title: "Build it with magnets", text: "Make * with fridge letters or paper squares. Swap one letter and read the new word together."),
        .init(level: .words, title: "Word hop", text: "Write each letter of * on its own piece of paper and lay them in a row. She hops along saying each sound, then shouts the whole word at the end."),
        .init(level: .words, title: "Read it and do it", text: "Write hop, sit or jump on scraps of paper. She pulls one out, sounds it out with you, then does it."),
        .init(level: .words, title: "Treasure note", text: "Write * on a scrap of paper and leave it where she'll find it. Let her sound it out."),
        .init(level: .words, title: "Read to me", text: "Pick a story she has finished here and ask her to read you one page. Wait a few seconds before helping."),
        .init(level: .words, title: "Your turn, my turn", text: "In a book you're reading aloud, stop at a short word she can sound out and let her read just that one."),
    ]

    static func level(for progress: ReadingProgress) -> Level {
        let done = progress.finished.values.reduce(0, +)
        if progress.startLesson > 2 || done >= 5 { return .words }
        return done >= 1 ? .letters : .listening
    }

    /// The same idea all day, a new one tomorrow. Listening games suit every level.
    static func today(for progress: ReadingProgress, skipping: Int = 0, now: Date = Date()) -> OffScreenIdea {
        let level = level(for: progress)
        let fitting = all.filter { $0.level == level }
        let ideas = level == .listening ? fitting : fitting + all.filter { $0.level == .listening }.prefix(4)
        let day = Calendar.current.ordinality(of: .day, in: .era, for: now) ?? 0
        return ideas[(day + skipping) % ideas.count]
    }

    func text(for progress: ReadingProgress) -> String {
        let curriculum = Curriculum.shared
        func quoted(_ text: String) -> String { "\u{201C}\(text)\u{201D}" }
        switch level {
        case .listening: return text
        case .letters:
            let working = Self.working(on: progress, in: curriculum)
            return text.replacingOccurrences(of: "*", with: quoted(working[0]))
                .replacingOccurrences(of: "#", with: working.map(quoted).formatted(.list(type: .and).locale(Locale(identifier: "en_US"))))
        case .words:
            return text.replacingOccurrences(of: "*", with: quoted(progress.readWords(in: curriculum).last?.text ?? "sat"))
        }
    }

    /// The letters to play with: any that aren't solid, weakest first, topped up
    /// with others she has met so there are always two to tell apart.
    private static func working(on progress: ReadingProgress, in curriculum: Curriculum) -> [String] {
        let met = Array(progress.metGraphemes(in: curriculum).reversed())
        guard met.count > 1 else { return curriculum.lessons[0].graphemes }
        let shaky = met.filter { !progress.isSolid($0) }
            .sorted { (progress.needsPractice[$0] ?? 0) > (progress.needsPractice[$1] ?? 0) }
        return Array((shaky + met.filter(progress.isSolid)).prefix(max(2, min(3, shaky.count))))
    }
}
