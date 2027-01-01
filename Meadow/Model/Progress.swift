import Foundation

struct Visit: Hashable {
    let lesson: Int
    let stage: Stage
    /// Goes back over sounds that aren't solid, on a plant that is already grown.
    var isPractice = false
}

struct ReadingProgress: Codable, Equatable {
    /// How many stages of each lesson are finished.
    var finished: [Int: Int] = [:]
    /// Letter patterns to bring back, with how many more times.
    var needsPractice: [String: Int] = [:]
    /// Where a grown-up chose to begin.
    var startLesson = 0
    /// New visits offered in one day. 0 means no limit.
    var dailyVisits = 2
    var lastDay = ""
    var visitsOnLastDay = 0
    /// Which of a plant's three colours she picked, by lesson.
    var seeds: [Int: Int] = [:]
    var softSounds = true
    var gentleMovement = true
    /// Whether the meadow has the weather of the place she plays in.
    var realWeather = false
    /// Her first name, typed by a grown-up. It never leaves this device.
    var name = ""
    var askedName = false
    /// Whether the app listens when it asks her to say something.
    var listens = false
    var askedListening = false
    /// Words the app has recognized her reading aloud, and how often.
    var readAloud: [String: Int] = [:]
    /// Listening games come before and between the first lessons.
    var gentleStart = true
    var listened = 0
    var nameBuilt = false
    var waterLilies = 0
    /// Things she has found and where she put them.
    var treasures: [Int: String] = [:]
    /// Found, and waiting for her to choose a spot.
    var inHand: String?
    /// The last few first tries for each letter pattern and listening game.
    var tries: [String: [Bool]] = [:]
    var listening: [String: [Bool]] = [:]
    /// How much help she gets with first sounds, and her first tries since it
    /// last changed.
    var firstSoundHelp = ListeningGames.FirstSoundHelp.three
    var firstSoundTries: [Bool] = []
    /// Finished visits by day.
    var visits: [String: Int] = [:]
    var playDay = ""
    var plays: [String: Int] = [:]
    /// The lesson a grown-up chose to open before the sounds ahead of it were solid.
    var movedOnTo: Int?

    init() {}

    /// Anything missing keeps its default, so an update never clears a meadow.
    init(from decoder: Decoder) throws {
        let saved = try decoder.container(keyedBy: CodingKeys.self)
        finished = try saved.decodeIfPresent([Int: Int].self, forKey: .finished) ?? finished
        needsPractice = try saved.decodeIfPresent([String: Int].self, forKey: .needsPractice) ?? needsPractice
        startLesson = try saved.decodeIfPresent(Int.self, forKey: .startLesson) ?? startLesson
        dailyVisits = try saved.decodeIfPresent(Int.self, forKey: .dailyVisits) ?? dailyVisits
        lastDay = try saved.decodeIfPresent(String.self, forKey: .lastDay) ?? lastDay
        visitsOnLastDay = try saved.decodeIfPresent(Int.self, forKey: .visitsOnLastDay) ?? visitsOnLastDay
        seeds = try saved.decodeIfPresent([Int: Int].self, forKey: .seeds) ?? seeds
        softSounds = try saved.decodeIfPresent(Bool.self, forKey: .softSounds) ?? softSounds
        gentleMovement = try saved.decodeIfPresent(Bool.self, forKey: .gentleMovement) ?? gentleMovement
        realWeather = try saved.decodeIfPresent(Bool.self, forKey: .realWeather) ?? realWeather
        name = try saved.decodeIfPresent(String.self, forKey: .name) ?? name
        askedName = try saved.decodeIfPresent(Bool.self, forKey: .askedName) ?? askedName
        listens = try saved.decodeIfPresent(Bool.self, forKey: .listens) ?? listens
        askedListening = try saved.decodeIfPresent(Bool.self, forKey: .askedListening) ?? askedListening
        readAloud = try saved.decodeIfPresent([String: Int].self, forKey: .readAloud) ?? readAloud
        gentleStart = try saved.decodeIfPresent(Bool.self, forKey: .gentleStart) ?? gentleStart
        listened = try saved.decodeIfPresent(Int.self, forKey: .listened) ?? listened
        nameBuilt = try saved.decodeIfPresent(Bool.self, forKey: .nameBuilt) ?? nameBuilt
        waterLilies = try saved.decodeIfPresent(Int.self, forKey: .waterLilies) ?? waterLilies
        treasures = try saved.decodeIfPresent([Int: String].self, forKey: .treasures) ?? treasures
        inHand = try saved.decodeIfPresent(String.self, forKey: .inHand)
        tries = try saved.decodeIfPresent([String: [Bool]].self, forKey: .tries) ?? tries
        listening = try saved.decodeIfPresent([String: [Bool]].self, forKey: .listening) ?? listening
        firstSoundHelp = try saved.decodeIfPresent(ListeningGames.FirstSoundHelp.self, forKey: .firstSoundHelp) ?? firstSoundHelp
        firstSoundTries = try saved.decodeIfPresent([Bool].self, forKey: .firstSoundTries) ?? firstSoundTries
        visits = try saved.decodeIfPresent([String: Int].self, forKey: .visits) ?? visits
        playDay = try saved.decodeIfPresent(String.self, forKey: .playDay) ?? playDay
        plays = try saved.decodeIfPresent([String: Int].self, forKey: .plays) ?? plays
        movedOnTo = try saved.decodeIfPresent(Int.self, forKey: .movedOnTo)
    }

    func stagesDone(_ lesson: Int) -> Int { finished[lesson] ?? 0 }

    func isComplete(_ lesson: Int, in curriculum: Curriculum) -> Bool {
        stagesDone(lesson) >= curriculum.lessons[lesson].stages.count
    }

    /// How grown a lesson's plant is, from 0 to 1.
    func growth(_ lesson: Int, in curriculum: Curriculum) -> Double {
        min(1, Double(stagesDone(lesson)) / Double(curriculum.lessons[lesson].stages.count))
    }

    func nextVisit(in curriculum: Curriculum) -> Visit? {
        for i in curriculum.lessons.indices where i >= startLesson && !isComplete(i, in: curriculum) {
            let stage = curriculum.lessons[i].stages[stagesDone(i)]
            if stage == .sounds, movedOnTo != i, !curriculum.lessons[i].graphemes.isEmpty,
               !shakySounds(before: i, in: curriculum).isEmpty {
                return Visit(lesson: i - 1, stage: .sounds, isPractice: true)
            }
            return Visit(lesson: i, stage: stage)
        }
        return nil
    }

    /// Solid means right the first time in three of the last five tries, the latest
    /// one included. It is easier to reach than the green on the grown-ups page,
    /// so a careful child isn't kept waiting.
    func isSolid(_ grapheme: String) -> Bool {
        let recent = tries[grapheme] ?? []
        return recent.last == true && recent.filter { $0 }.count >= 3
    }

    /// Sounds from the last two lessons that aren't solid yet, weakest first. New
    /// sounds wait for them. Older ones come back in ordinary visits.
    func shakySounds(before lesson: Int, in curriculum: Curriculum) -> [String] {
        let recent = max(startLesson, lesson - 2)..<max(startLesson, lesson)
        func right(_ g: String) -> Int { (tries[g] ?? []).filter { $0 }.count }
        return recent.flatMap { curriculum.lessons[$0].graphemes }
            .filter { !isSolid($0) }
            .enumerated()
            .sorted { (right($0.element), $0.offset) < (right($1.element), $1.offset) }
            .map(\.element)
    }

    func isRestingToday(_ day: String) -> Bool {
        dailyVisits > 0 && lastDay == day && visitsOnLastDay >= dailyVisits
    }

    mutating func finish(_ visit: Visit, on day: String) {
        if visit.isPractice { return countVisit(on: day) }
        // Rereading an old story doesn't use up today's visits.
        guard visit.stage.rawValue >= stagesDone(visit.lesson) else { return }
        finished[visit.lesson] = visit.stage.rawValue + 1
        countVisit(on: day)
    }

    private mutating func countVisit(on day: String) {
        visits[day, default: 0] += 1
        if lastDay != day {
            lastDay = day
            visitsOnLastDay = 0
        }
        visitsOnLastDay += 1
    }

    mutating func recordAnswer(_ grapheme: String, firstTry: Bool) {
        let need = needsPractice[grapheme] ?? 0
        let updated = firstTry ? max(0, need - 1) : min(4, need + 2)
        needsPractice[grapheme] = updated == 0 ? nil : updated
        tries[grapheme] = Array(((tries[grapheme] ?? []) + [firstTry]).suffix(5))
    }

    // MARK: Listening games

    /// The listening visit to offer before the next lesson, if one is due. She
    /// hears slow words in at least two visits before she has to blend letters.
    func nextListening(in curriculum: Curriculum) -> Int? {
        guard gentleStart, startLesson == 0, listened < ListeningGames.visits.count else { return nil }
        let due = [2, 4, 5, 6, 7, 8]
        let done = finished.values.reduce(0, +)
        return done < due.count && listened < due[done] ? listened : nil
    }

    mutating func finishListening(_ visit: Int, on day: String) {
        guard visit == listened else { return }
        listened += 1
        countVisit(on: day)
    }

    mutating func recordListening(_ game: ListeningGames.Kind, firstTry: Bool) {
        listening[game.rawValue] = Array(((listening[game.rawValue] ?? []) + [firstTry]).suffix(6))
        guard game == .first else { return }
        firstSoundTries = Array((firstSoundTries + [firstTry]).suffix(3))
        let next = firstSoundHelp.next(after: firstSoundTries)
        if next != firstSoundHelp {
            firstSoundHelp = next
            firstSoundTries = []
        }
    }

    // MARK: Practice in the meadow

    /// The pond and the word hunt rest after two goes a day.
    func canPlay(_ activity: Activity, on day: String) -> Bool {
        dailyVisits == 0 || playDay != day || (plays[activity.key] ?? 0) < 2
    }

    mutating func countPlay(_ activity: Activity, on day: String) {
        if playDay != day { plays = [:] }
        playDay = day
        plays[activity.key, default: 0] += 1
    }

    /// Letters she has met in lessons, for the pond.
    func metGraphemes(in curriculum: Curriculum) -> [String] {
        curriculum.lessons.indices.filter { stagesDone($0) > 0 }.flatMap { curriculum.lessons[$0].graphemes }
    }

    /// Words with pictures from lessons where she has read them, for the word hunt.
    func readWords(in curriculum: Curriculum) -> [Word] {
        curriculum.lessons.indices.filter { stagesDone($0) > 1 }.flatMap { curriculum.lessons[$0].words }
    }

    // MARK: For grown-ups

    enum Mastery: Int { case notMet, learning, knows }

    /// "Knows" means right the first time in at least four of the last five tries.
    func mastery(of grapheme: String, in curriculum: Curriculum) -> Mastery {
        let recent = tries[grapheme] ?? []
        if recent.filter({ $0 }).count >= 4 { return .knows }
        return recent.isEmpty && !metGraphemes(in: curriculum).contains(grapheme) ? .notMet : .learning
    }

    func visitsThisWeek(_ now: Date = Date()) -> (visits: Int, days: Int) {
        let counts = (0..<7).compactMap { back in
            Calendar.current.date(byAdding: .day, value: -back, to: now).flatMap { visits[Self.day($0)] }
        }
        return (counts.reduce(0, +), counts.count)
    }

    static func day(_ date: Date = Date()) -> String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return "\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)"
    }
}

/// Saves progress on this device only.
@MainActor
final class ProgressStore: ObservableObject {
    private static let key = "progress"

    @Published var progress: ReadingProgress {
        didSet {
            if let data = try? JSONEncoder().encode(progress) {
                UserDefaults.standard.set(data, forKey: Self.key)
            }
        }
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode(ReadingProgress.self, from: data) {
            progress = saved
        } else {
            progress = ReadingProgress()
        }
    }

    nonisolated static func eraseSaved() {
        UserDefaults.standard.removeObject(forKey: "progress")
    }
}
