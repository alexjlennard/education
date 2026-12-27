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
                if !word.picture.isEmpty { XCTAssertNotNil(UIImage(named: "Art/\(word.picture)"), word.picture) }
            }
            for page in lesson.pages {
                for art in [page.scene.background] + page.scene.sprites.map(\.art) {
                    XCTAssertNotNil(UIImage(named: "Art/\(art)"), art)
                }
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
                for case .match(let word, let options) in steps {
                    XCTAssertTrue(options.contains(word))
                    XCTAssertGreaterThan(options.count, 1)
                    XCTAssertEqual(Set(options.map(\.picture)).count, options.count)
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

    @MainActor
    func testEverythingSaidHasARecording() {
        var said = Line.allCases.map(\.rawValue) + Plant.all.map(\.introduction) + Plant.all.map(\.spot.visitor.art)
        for lesson in curriculum.lessons {
            said += lesson.words.map(\.text) + lesson.heartWords + lesson.pages.map(\.text)
            for page in lesson.pages {
                said += page.text.split(separator: " ").map { $0.trimmingCharacters(in: .punctuationCharacters) }
            }
        }
        for grapheme in curriculum.graphemes {
            said.append(Voice.example(for: grapheme.text))
            XCTAssertNotNil(Voice.recording(ofSound: grapheme.sound), grapheme.sound)
            XCTAssertNotNil(UIImage(named: "Art/\(grapheme.picture)"), grapheme.picture)
        }
        for text in Set(said) { XCTAssertNotNil(Voice.recording(of: text), text) }
    }

    func testEveryLetterCanBeTracedAndScribblesDoNot() {
        for grapheme in curriculum.graphemes {
            var tracer = Tracer(grapheme.text)
            XCTAssertFalse(tracer.isDone, grapheme.text)
            for stroke in tracer.strokes {
                // A small, wobbly finger.
                for (i, point) in stroke.enumerated() {
                    let wobble: CGFloat = i % 4 < 2 ? 5 : -5
                    _ = tracer.move(to: CGPoint(x: point.x + wobble, y: point.y + wobble))
                }
                tracer.lift()
            }
            XCTAssertTrue(tracer.isDone, grapheme.text)
        }
        var scribble = Tracer("a")
        for i in 0..<40 { _ = scribble.move(to: CGPoint(x: i % 2 == 0 ? 0 : 100, y: CGFloat(i) * 3)) }
        XCTAssertFalse(scribble.isDone)
    }

    func testEveryLessonHasAPlantAndAnimal() {
        XCTAssertEqual(Plant.all.count, curriculum.lessons.count)
        for (plant, lesson) in zip(Plant.all, curriculum.lessons) {
            XCTAssertEqual(plant.spot.visitor.art, lesson.visitor)
            XCTAssertEqual(plant.colors.count, 3)
        }
    }

    func testProgressFromTheFirstVersionStillLoads() throws {
        let old = #"{"finished":{"0":2,"1":1},"needsPractice":{"s":2},"startLesson":0,"dailyVisits":3,"lastDay":"x","visitsOnLastDay":1}"#
        let progress = try JSONDecoder().decode(ReadingProgress.self, from: Data(old.utf8))
        XCTAssertEqual(progress.stagesDone(0), 2)
        XCTAssertEqual(progress.dailyVisits, 3)
        XCTAssertTrue(progress.softSounds)
    }
}
