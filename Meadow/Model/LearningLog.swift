import Foundation

/// One screen she worked on.
struct StepRecord: Codable, Equatable {
    /// What she was doing, such as `find`, `build` or `pond`.
    let game: String
    /// The letter patterns she practised, and the word they were in, if any.
    let sounds: [String]
    var word: String?
    /// The day and time it began.
    let start: Date
    /// Sounds she didn't get right the first time.
    var missed: Set<String> = []
    var misses = 0
    /// How often she asked to hear it again or tapped a word for help.
    var replays = 0
    /// The app showed her the answer after two misses.
    var hinted = false
    /// The app recognized what she read. Only recorded when listening is on.
    var readAloud = false
    /// From the end of the question to her first answer.
    var firstAnswer: Double?
    /// From the screen opening to the end of the task.
    var seconds: Double?

    /// Leaving, or moving on early, leaves a step unfinished.
    var isFinished: Bool { seconds != nil }
    var isRightFirstTime: Bool { isFinished && misses == 0 }
}

/// One visit or meadow game, from opening it to leaving.
struct SessionRecord: Codable, Equatable {
    /// `lesson`, `practice`, `reread`, `robin`, `name`, `pond` or `hunt`.
    let kind: String
    let start: Date
    var planned = 0
    var seconds = 0.0
    var steps: [StepRecord] = []

    var isComplete: Bool { planned > 0 && steps.count >= planned && steps.last?.isFinished == true }
}

/// Notes how she learns: which games help a sound last, how long she stays
/// focused, how much repetition she needs and how much help. It is only a
/// record. Nothing in the app changes because of it, and it stays on this device.
@MainActor
final class LearningLog: ObservableObject {
    @Published private(set) var sessions: [SessionRecord] = []

    private let file: URL
    private var now: () -> Date
    private var session: SessionRecord?
    private var step: StepRecord?
    private var asked: TimeInterval?
    /// Time the app spent in the background doesn't count.
    private var awaySince: Date?
    private var away: TimeInterval = 0
    private var sessionStart: TimeInterval = 0
    private var stepStart: TimeInterval = 0

    init(file: URL = LearningLog.defaultFile, now: @escaping () -> Date = Date.init) {
        self.file = file
        self.now = now
        if let data = try? Data(contentsOf: file), let saved = try? JSONDecoder().decode([SessionRecord].self, from: data) {
            sessions = saved
        }
    }

    nonisolated static var defaultFile: URL { URL.applicationSupportDirectory.appending(path: "learning.json") }

    private var clock: TimeInterval { (awaySince ?? now()).timeIntervalSinceReferenceDate - away }

    // MARK: Recording

    func begin(_ kind: String) {
        end()
        session = SessionRecord(kind: kind, start: now())
        sessionStart = clock
    }

    func plan(_ steps: Int) { session?.planned = steps }

    func show(_ game: String, sounds: [String] = [], word: String? = nil) {
        guard session != nil else { return }
        closeStep()
        step = StepRecord(game: game, sounds: sounds, word: word, start: now())
        stepStart = clock
        asked = nil
    }

    /// The question has been said, so from here on she is thinking.
    func questionAsked() { if asked == nil { asked = clock } }

    func miss() {
        noteFirstAnswer()
        step?.misses += 1
    }

    func missed(_ sound: String) { step?.missed.insert(sound) }
    func replay() { if step?.isFinished == false { step?.replays += 1 } }
    func hint() { step?.hinted = true }
    func readAloud() { step?.readAloud = true }
    func answered() { noteFirstAnswer() }

    func finishStep() {
        guard step?.isFinished == false else { return }
        noteFirstAnswer()
        step?.seconds = Self.rounded(clock - stepStart)
    }

    func end() {
        closeStep()
        if var done = session, !done.steps.isEmpty {
            done.seconds = Self.rounded(clock - sessionStart)
            sessions.append(done)
            save(sessions)
        }
        session = nil
    }

    func setAway(_ isAway: Bool) {
        if isAway, awaySince == nil {
            awaySince = now()
            // In case the app is closed from here, keep what there is so far.
            if var soFar = session {
                soFar.steps += step.map { [$0] } ?? []
                soFar.seconds = Self.rounded(clock - sessionStart)
                if !soFar.steps.isEmpty { save(sessions + [soFar]) }
            }
        } else if !isAway, let since = awaySince {
            away += now().timeIntervalSince(since)
            awaySince = nil
        }
    }

    /// Replaces the record with the one in a saved copy.
    func restore(_ saved: [SessionRecord]) {
        erase()
        sessions = saved
        if !saved.isEmpty { save(saved) }
    }

    func erase() {
        session = nil
        step = nil
        sessions = []
        try? FileManager.default.removeItem(at: file)
    }

    private func noteFirstAnswer() {
        guard let asked, step?.firstAnswer == nil else { return }
        step?.firstAnswer = Self.rounded(clock - asked)
    }

    private func closeStep() {
        if let step { session?.steps.append(step) }
        step = nil
    }

    private func save(_ all: [SessionRecord]) {
        guard let data = try? JSONEncoder().encode(all) else { return }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    private static func rounded(_ seconds: Double) -> Double { (max(0, seconds) * 10).rounded() / 10 }
}

/// What the record adds up to so far. These are descriptions, not advice.
struct LearningSummary {
    struct Share: Equatable {
        var right = 0
        var total = 0
        mutating func add(_ isRight: Bool) {
            total += 1
            if isRight { right += 1 }
        }
    }

    /// Games that check a single sound.
    static let choosing: Set<String> = ["find", "starts", "build", "pond"]
    private static let answering = choosing.union(["match", "hunt", "first", "rhyme", "slow"])

    /// After practising a sound in each game, how often she got it right the
    /// first time she met it again on a later day.
    private(set) var lasting: [String: Share] = [:]
    /// How many tries each sound took before that first happened.
    private(set) var repetitions: [String: Int] = [:]
    /// Right first time in screens 1 to 3 of a visit, 4 to 6, and later.
    private(set) var byPosition = [Share(), Share(), Share()]
    private(set) var minutes: [Double] = []
    private(set) var completed = Share()
    /// Totals for each game.
    private(set) var help: [String: Help] = [:]

    struct Help: Equatable {
        var steps = 0
        var misses = 0
        var replays = 0
        var hints = 0
        var firstAnswers: [Double] = []
    }

    init(_ sessions: [SessionRecord], calendar: Calendar = .current) {
        struct Practice {
            var day: Date
            var games: Set<String> = []
            /// What she did with it on the last day she practised it.
            var before: Set<String> = []
            var tries = 0
            var isChecked = false
            var hasLasted = false
        }
        var sounds: [String: Practice] = [:]
        for session in sessions.sorted(by: { $0.start < $1.start }) {
            minutes.append(session.seconds / 60)
            if session.planned > 0 { completed.add(session.isComplete) }
            for (i, step) in session.steps.enumerated() where step.isFinished {
                let day = calendar.startOfDay(for: step.start)
                if Self.answering.contains(step.game) { byPosition[min(i / 3, 2)].add(step.isRightFirstTime) }
                if let first = step.firstAnswer, step.game != "seed" {
                    var total = help[step.game] ?? Help()
                    total.steps += 1
                    total.misses += step.misses
                    total.replays += step.replays
                    total.hints += step.hinted ? 1 : 0
                    total.firstAnswers.append(first)
                    help[step.game] = total
                }
                for sound in Set(step.sounds) {
                    var practice = sounds[sound] ?? Practice(day: day)
                    if practice.day < day {
                        practice.before = practice.games
                        practice.games = []
                        practice.day = day
                        practice.isChecked = false
                    }
                    if Self.choosing.contains(step.game) {
                        if !practice.isChecked, !practice.before.isEmpty {
                            let right = !step.missed.contains(sound)
                            for game in practice.before { lasting[game, default: Share()].add(right) }
                            if right, !practice.hasLasted {
                                practice.hasLasted = true
                                repetitions[sound] = practice.tries
                            }
                        }
                        practice.tries += 1
                    }
                    // Once she has heard it again today, today can't show what she remembered.
                    practice.isChecked = true
                    practice.games.insert(step.game)
                    sounds[sound] = practice
                }
            }
        }
    }

    static func middle(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let half = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[half - 1] + sorted[half]) / 2 : sorted[half]
    }

    static func name(of game: String) -> String {
        [
            "meet": "Meeting a letter", "trace": "Tracing", "find": "Picking the letter", "starts": "First sound of a picture",
            "blend": "Sliding to blend", "match": "Word to picture", "build": "Building words", "heart": "Words by heart",
            "page": "Story lines", "pond": "The pond", "hunt": "The word hunt", "name": "Her name", "beats": "Beats in words",
            "first": "First sounds by ear", "rhyme": "Rhymes", "slow": "Slow words",
        ][game] ?? game
    }
}
