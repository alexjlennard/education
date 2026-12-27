import XCTest
@testable import Meadow

final class MeadowTests: XCTestCase {
    private let curriculum = Curriculum.shared

    func testEveryWordUsesOnlyTaughtLetters() {
        for (i, lesson) in curriculum.lessons.enumerated() {
            let known = Set(curriculum.graphemes(through: i))
            let hearts = curriculum.heartWords(through: i)
            for word in lesson.words {
                XCTAssertEqual(word.graphemes, curriculum.split(word.text))
                XCTAssertTrue(known.isSuperset(of: word.graphemes), "\(word.text) in lesson \(i + 1)")
            }
            for page in lesson.pages {
                XCTAssertFalse(page.picture.isEmpty, page.text)
                for raw in page.text.split(separator: " ") {
                    let word = raw.trimmingCharacters(in: .punctuationCharacters).lowercased()
                    XCTAssertTrue(hearts.contains(word) || known.isSuperset(of: curriculum.split(word)),
                                  "\(word) in lesson \(i + 1)")
                }
            }
        }
    }

    func testChoicesNeverShareASound() {
        var rng = SystemRandomNumberGenerator()
        let plan = VisitPlan(curriculum: curriculum, progress: ReadingProgress())
        for i in curriculum.lessons.indices {
            for stage in curriculum.lessons[i].stages {
                let steps = plan.steps(for: Visit(lesson: i, stage: stage), using: &rng)
                XCTAssertFalse(steps.isEmpty)
                XCTAssertLessThanOrEqual(steps.count, 12)
                for case .find(let target, let options) in steps {
                    XCTAssertTrue(options.contains(target))
                    XCTAssertGreaterThan(options.count, 1)
                    XCTAssertEqual(Set(options.map(curriculum.sound(of:))).count, options.count)
                }
            }
        }
    }

    func testVisitsRunInOrderAndReachTheEnd() {
        var progress = ReadingProgress()
        var visits = 0
        while let visit = progress.nextVisit(in: curriculum) {
            progress.finish(visit, on: "day")
            visits += 1
            XCTAssertLessThan(visits, 100)
        }
        XCTAssertEqual(visits, curriculum.lessons.map(\.stages.count).reduce(0, +))
    }

    func testDailyLimitRestsAndResetsAndIgnoresRereading() {
        var progress = ReadingProgress()
        let first = Visit(lesson: 0, stage: .sounds)
        progress.finish(first, on: "mon")
        progress.finish(first, on: "mon")
        XCTAssertFalse(progress.isRestingToday("mon"))
        progress.finish(Visit(lesson: 0, stage: .words), on: "mon")
        XCTAssertTrue(progress.isRestingToday("mon"))
        XCTAssertFalse(progress.isRestingToday("tue"))
        progress.dailyVisits = 0
        XCTAssertFalse(progress.isRestingToday("mon"))
    }

    func testMissedLettersComeBackFirst() {
        var progress = ReadingProgress()
        progress.recordAnswer("p", firstTry: false)
        var rng = SystemRandomNumberGenerator()
        let plan = VisitPlan(curriculum: curriculum, progress: progress)
        XCTAssertEqual(plan.reviewGraphemes(before: 6, count: 2, using: &rng).first, "p")
        progress.recordAnswer("p", firstTry: true)
        progress.recordAnswer("p", firstTry: true)
        XCTAssertNil(progress.needsPractice["p"])
    }

    func testStartLessonSkipsAhead() {
        var progress = ReadingProgress()
        progress.startLesson = 5
        XCTAssertEqual(progress.nextVisit(in: curriculum), Visit(lesson: 5, stage: .sounds))
    }

    func testProgressSurvivesSaving() throws {
        var progress = ReadingProgress()
        progress.finish(Visit(lesson: 3, stage: .sounds), on: "mon")
        progress.recordAnswer("m", firstTry: false)
        let data = try JSONEncoder().encode(progress)
        XCTAssertEqual(try JSONDecoder().decode(ReadingProgress.self, from: data), progress)
    }
}
