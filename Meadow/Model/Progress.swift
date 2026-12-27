import Foundation

struct Visit: Hashable {
    let lesson: Int
    let stage: Stage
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
            return Visit(lesson: i, stage: curriculum.lessons[i].stages[stagesDone(i)])
        }
        return nil
    }

    func isRestingToday(_ day: String) -> Bool {
        dailyVisits > 0 && lastDay == day && visitsOnLastDay >= dailyVisits
    }

    mutating func finish(_ visit: Visit, on day: String) {
        // Rereading an old story doesn't use up today's visits.
        guard visit.stage.rawValue >= stagesDone(visit.lesson) else { return }
        finished[visit.lesson] = visit.stage.rawValue + 1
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
