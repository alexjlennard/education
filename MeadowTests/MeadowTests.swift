import AVFoundation
import SwiftUI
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
            XCTAssertFalse(visit.isPractice)
            for g in curriculum.lessons[visit.lesson].graphemes {
                for _ in 0..<3 { progress.recordAnswer(g, firstTry: true) }
            }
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

    func testNewSoundsWaitUntilTheLastOnesAreSolid() {
        var progress = ReadingProgress()
        progress.finished = [0: 2]
        let practice = Visit(lesson: 0, stage: .sounds, isPractice: true)
        XCTAssertEqual(progress.nextVisit(in: curriculum), practice)
        var rng = SystemRandomNumberGenerator()
        var visits = 0
        while let visit = progress.nextVisit(in: curriculum), visit.isPractice {
            let steps = VisitPlan(curriculum: curriculum, progress: progress).steps(for: visit, using: &rng)
            XCTAssertLessThanOrEqual(steps.count, 12)
            for case .find(let target, _) in steps { progress.recordAnswer(target, firstTry: true) }
            for case .starts(let word, _) in steps { progress.recordAnswer(word.graphemes[0], firstTry: true) }
            progress.finish(visit, on: "day \(visits)")
            visits += 1
            XCTAssertLessThan(visits, 5)
        }
        // Practice never changes what is finished, and it counts toward the day.
        XCTAssertEqual(progress.finished, [0: 2])
        XCTAssertEqual(progress.visits.count, visits)
        XCTAssertEqual(progress.nextVisit(in: curriculum), Visit(lesson: 1, stage: .sounds))

        // One slip on a new sound brings practice back, unless a grown-up moves on.
        progress.recordAnswer("t", firstTry: false)
        XCTAssertEqual(progress.shakySounds(before: 1, in: curriculum), ["t"])
        XCTAssertEqual(progress.nextVisit(in: curriculum), practice)
        progress.movedOnTo = 1
        XCTAssertEqual(progress.nextVisit(in: curriculum), Visit(lesson: 1, stage: .sounds))
    }

    /// A child who gets everything right should go straight through.
    func testACarefulChildIsRarelyHeldBack() {
        var rng = SystemRandomNumberGenerator()
        var held = 0
        for _ in 0..<20 {
            var progress = ReadingProgress()
            while let visit = progress.nextVisit(in: curriculum) {
                if visit.isPractice { held += 1 }
                for step in VisitPlan(curriculum: curriculum, progress: progress).steps(for: visit, using: &rng) {
                    switch step {
                    case .find(let target, _): progress.recordAnswer(target, firstTry: true)
                    case .starts(let word, _): progress.recordAnswer(word.graphemes[0], firstTry: true)
                    case .build(let word, _): word.graphemes.forEach { progress.recordAnswer($0, firstTry: true) }
                    default: break
                    }
                }
                progress.finish(visit, on: "day")
                if held > 100 { return XCTFail("Held back too often") }
            }
        }
        XCTAssertLessThan(held, 40)
    }

    /// The App Store turns an upload away without these.
    func testReadyForTheAppStore() throws {
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "ITSAppUsesNonExemptEncryption") as? Bool, false)
        XCTAssertNotNil(Bundle.main.url(forResource: "pasketti-license", withExtension: "txt"))
        let url = try XCTUnwrap(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let privacy = try XCTUnwrap(NSDictionary(contentsOf: url))
        XCTAssertEqual((privacy["NSPrivacyAccessedAPITypes"] as? [Any])?.count, 1)
    }

    @MainActor
    func testACopyBringsEverythingBack() throws {
        var progress = ReadingProgress()
        progress.name = "Molly"
        progress.nameBuilt = true
        progress.finish(Visit(lesson: 0, stage: .sounds), on: "mon")
        progress.recordAnswer("a", firstTry: true)
        progress.treasures = [2: "map"]
        let voice = Voice()
        let before = voice.savedRecordings()
        defer { voice.restore(before) }
        let sound = curriculum.graphemes[0].sound
        let file = try SavedCopyFile(SavedCopy(progress: progress, sounds: [sound: Data([1, 2, 3]), "../escape": Data([4])]))
        let copy = try SavedCopy.read(file.data)
        XCTAssertEqual(copy.progress, progress)
        voice.restore(copy.sounds)
        XCTAssertEqual(voice.savedRecordings(), [sound: Data([1, 2, 3])])
        XCTAssertEqual(Voice().recordedSounds, [sound])

        XCTAssertThrowsError(try SavedCopy.read(Data("[1]".utf8)))
        XCTAssertThrowsError(try SavedCopy.read(Data(#"{"version":1}"#.utf8)))
        XCTAssertThrowsError(try SavedCopy.read(Data(#"{"version":99}"#.utf8))) {
            XCTAssertEqual($0 as? SavedCopy.Problem, .tooNew)
        }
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
        let games = ListeningGames.shared
        said += games.beats.flatMap { [$0.word] + $0.parts.map { "beat " + $0 } }
        said += games.first.flatMap(\.words) + games.rhymes.flatMap { $0 } + games.slow
        XCTAssertNotNil(Voice.recording(ofSound: "ee"))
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

    /// What she sees at the end of each visit. The pictures are for people to check.
    @MainActor
    func testPlantsGrowAtEveryVisit() throws {
        for (i, plant) in Plant.all.enumerated() {
            for part in plant.parts where part.on[0] >= 0 { XCTAssertTrue(plant.parts[Int(part.on[0])].isStem, plant.name) }
            // Watering lifts the plant by a good part of its height, not a sliver.
            let stages = Double(curriculum.lessons[i].stages.count)
            let stem = try XCTUnwrap(plant.parts.first { $0.isFromSoil })
            func height(_ growth: Double) -> Double { PlantView.stemLength(stem, growth: growth) }
            XCTAssertGreaterThan(height(1 / stages) - height(0.5 / stages), 0.2, plant.name)
        }
        for sheet in 0..<4 {
            let view = VStack(spacing: 0) {
                ForEach(sheet * 5..<sheet * 5 + 5, id: \.self) { i in
                    HStack(spacing: 0) {
                        ForEach([0.17, 0.33, 0.5, 0.67, 0.83, 1], id: \.self) { growth in
                            PlantView(plant: Plant.all[i], color: 0, growth: growth).frame(width: 150, height: 180)
                        }
                    }
                }
            }.background(Palette.paper)
            let shot = XCTAttachment(image: try XCTUnwrap(ImageRenderer(content: view).uiImage))
            shot.name = "7\(sheet)-plants-growing"
            shot.lifetime = .keepAlways
            add(shot)
        }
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

    // MARK: Listening games and the meadow

    func testListeningGamesAreFair() {
        var rng = SystemRandomNumberGenerator()
        let games = ListeningGames.shared
        for word in games.first.flatMap(\.words) + games.rhymes.flatMap({ $0 }) + games.slow + games.beats.map(\.word) {
            XCTAssertNotNil(UIImage(named: "Art/\(ListeningGames.picture(for: word))"), word)
        }
        for item in games.first { for word in item.words { XCTAssertEqual(ListeningGames.firstSound(word), item.sound, word) } }
        for visit in ListeningGames.visits.indices {
            for _ in 0..<20 {
                for case .choose(let kind, let prompt, let target, let options) in games.steps(for: visit, using: &rng) {
                    XCTAssertTrue(options.contains(target))
                    XCTAssertEqual(options.count, visit < 3 && kind != .first ? 2 : 3)
                    XCTAssertEqual(Set(options.map(ListeningGames.firstSound)).count, options.count)
                    guard kind == .rhyme else { continue }
                    let family = games.rhymes.first { $0.contains(prompt) }!
                    XCTAssertEqual(options.filter(family.contains), [target])
                }
            }
        }
    }

    func testFirstSoundHelpFollowsHowSheIsDoing() {
        var progress = ReadingProgress()
        func answer(_ tries: Bool...) { for t in tries { progress.recordListening(.first, firstTry: t) } }
        XCTAssertEqual(progress.firstSoundHelp, .three)
        answer(false, true)
        XCTAssertEqual(progress.firstSoundHelp, .three, "One miss is fine")
        answer(false)
        XCTAssertEqual(progress.firstSoundHelp, .two)
        answer(true, true)
        XCTAssertEqual(progress.firstSoundHelp, .two)
        answer(true)
        XCTAssertEqual(progress.firstSoundHelp, .three)
        answer(true, true, true)
        XCTAssertEqual(progress.firstSoundHelp, .usual)
        progress.recordListening(.rhyme, firstTry: false)
        progress.recordListening(.rhyme, firstTry: false)
        XCTAssertEqual(progress.firstSoundHelp, .usual, "Other games don't count")
        answer(false, false)
        XCTAssertEqual(progress.firstSoundHelp, .three, "The help comes back if she needs it")

        let two = ListeningGames.FirstSoundHelp.two
        XCTAssertEqual(two.trim(["dog", "map", "sun"], keeping: "sun"), ["dog", "sun"])
        XCTAssertEqual(two.trim(["sun", "map", "dog"], keeping: "sun"), ["sun", "map"])
        XCTAssertEqual(ListeningGames.FirstSoundHelp.three.trim(["dog", "map", "sun"], keeping: "sun"), ["dog", "map", "sun"])
    }

    func testListeningComesBeforeBlending() {
        var progress = ReadingProgress()
        var order: [String] = []
        while order.count < 40 {
            if let visit = progress.nextListening(in: curriculum) {
                progress.finishListening(visit, on: "day")
                order.append("L")
            } else if let visit = progress.nextVisit(in: curriculum) {
                for g in curriculum.lessons[visit.lesson].graphemes {
                    for _ in 0..<3 { progress.recordAnswer(g, firstTry: true) }
                }
                progress.finish(visit, on: "day")
                order.append(visit.stage == .words ? "w" : "s")
            }
        }
        XCTAssertEqual(order.prefix(14).joined(), "LLsLLwLsLwLsLw")
        XCTAssertEqual(progress.listened, ListeningGames.visits.count)
        progress = ReadingProgress()
        progress.gentleStart = false
        XCTAssertNil(progress.nextListening(in: curriculum))
    }

    func testNamesAreSplitIntoSounds() {
        func sounds(_ name: String) -> [String?] { NameLetter.letters(in: name).map(\.sound) }
        XCTAssertEqual(NameLetter.letters(in: "Molly").map(\.text), ["M", "o", "ll", "y"])
        XCTAssertEqual(sounds("Molly"), ["m", "o", "l", "ee"])
        XCTAssertEqual(sounds("Jane"), ["j", "a", "n", nil])
        XCTAssertEqual(sounds("Kay"), ["k", "a", "y"])
        XCTAssertEqual(NameLetter.letters(in: "Shona").first?.text, "Sh")
        XCTAssertTrue(NameLetter.letters(in: " 1 ").isEmpty)
        XCTAssertEqual(sounds("Zo\u{EB}"), ["z", "o", nil])
    }

    func testPondBringsBackMissedLettersAndSharesNoSounds() {
        var rng = SystemRandomNumberGenerator()
        var progress = ReadingProgress()
        for lesson in 0..<7 { progress.finished[lesson] = 3 }
        progress.recordAnswer("g", firstTry: false)
        let rounds = PondView.rounds(for: progress, using: &rng)
        XCTAssertEqual(rounds.first?.target, "g")
        for round in rounds {
            XCTAssertEqual(round.options.count, 4)
            XCTAssertEqual(Set(round.options.map(curriculum.sound(of:))).count, 4)
        }
    }

    func testWordHuntUsesOnlyWordsSheHasRead() {
        var rng = SystemRandomNumberGenerator()
        var progress = ReadingProgress()
        XCTAssertTrue(HuntView.rounds(for: progress, using: &rng).isEmpty)
        for lesson in 0..<5 { progress.finished[lesson] = 3 }
        progress.treasures = [0: "pan"]
        let read = Set(progress.readWords(in: curriculum).map(\.text))
        let rounds = HuntView.rounds(for: progress, using: &rng)
        XCTAssertEqual(rounds.count, 3)
        XCTAssertFalse(rounds.contains { $0.word.text == "pan" })
        for round in rounds { XCTAssertTrue(round.options.allSatisfy { read.contains($0.text) }) }
    }

    func testMasteryNeedsSeveralGoodTries() {
        var progress = ReadingProgress()
        XCTAssertEqual(progress.mastery(of: "a", in: curriculum), .notMet)
        for _ in 0..<3 { progress.recordAnswer("a", firstTry: true) }
        XCTAssertEqual(progress.mastery(of: "a", in: curriculum), .learning)
        progress.recordAnswer("a", firstTry: true)
        XCTAssertEqual(progress.mastery(of: "a", in: curriculum), .knows)
        for _ in 0..<2 { progress.recordAnswer("a", firstTry: false) }
        XCTAssertEqual(progress.mastery(of: "a", in: curriculum), .learning)
    }

    func testEveryIdeaReadsCleanly() {
        var progress = ReadingProgress()
        for done in [0, 1, 3] {
            for lesson in 0..<done { progress.finished[lesson] = 2 }
            for skip in 0..<20 {
                let text = OffScreenIdea.today(for: progress, skipping: skip).text(for: progress)
                XCTAssertFalse(text.contains("*") || text.contains("#"))
            }
        }
    }

    func testPlayRestsAfterTwoGoes() {
        var progress = ReadingProgress()
        for _ in 0..<2 {
            XCTAssertTrue(progress.canPlay(.pond, on: "mon"))
            progress.countPlay(.pond, on: "mon")
        }
        XCTAssertFalse(progress.canPlay(.pond, on: "mon"))
        XCTAssertTrue(progress.canPlay(.hunt, on: "mon"))
        XCTAssertTrue(progress.canPlay(.pond, on: "tue"))
    }

    // MARK: How she learns

    @MainActor
    func testLearningLogTimesAnswersAndSurvivesSaving() throws {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        var time = Date(timeIntervalSinceReferenceDate: 1000)
        let log = LearningLog(file: file, now: { time })
        log.show("find", sounds: ["s"])
        log.begin("lesson")
        log.plan(2)
        log.show("find", sounds: ["s"])
        time += 5
        log.questionAsked()
        time += 2
        log.miss()
        log.missed("s")
        log.setAway(true)
        time += 500
        log.setAway(false)
        time += 3
        log.finishStep()
        log.finishStep()
        log.show("trace", sounds: ["t"])
        time += 4
        log.end()
        XCTAssertEqual(log.sessions.count, 1)
        let session = log.sessions[0]
        XCTAssertEqual(session.seconds, 14)
        XCTAssertFalse(session.isComplete)
        XCTAssertEqual(session.steps.map(\.isFinished), [true, false])
        XCTAssertEqual(session.steps[0].firstAnswer, 2)
        XCTAssertEqual(session.steps[0].seconds, 10)
        XCTAssertEqual(session.steps[0].missed, ["s"])
        XCTAssertEqual(LearningLog(file: file).sessions, log.sessions)
        let copy = try SavedCopy.read(SavedCopyFile(SavedCopy(progress: ReadingProgress(), learning: log.sessions)).data)
        XCTAssertEqual(copy.learning, log.sessions)
        log.restore([])
        log.restore(copy.learning ?? [])
        XCTAssertEqual(LearningLog(file: file).sessions, copy.learning)
        log.erase()
        XCTAssertTrue(LearningLog(file: file).sessions.isEmpty)
    }

    func testLearningSummaryLooksAtTheNextDay() {
        let day = 86_400.0
        func session(_ days: Double, _ steps: [(String, String, Bool)]) -> SessionRecord {
            let start = Date(timeIntervalSinceReferenceDate: days * day + 43_200)
            return SessionRecord(kind: "lesson", start: start, planned: steps.count, seconds: 120, steps: steps.map { game, sound, right in
                StepRecord(game: game, sounds: [sound], start: start, missed: right ? [] : [sound], misses: right ? 0 : 1,
                           firstAnswer: game == "trace" ? nil : 3, seconds: 8)
            })
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let summary = LearningSummary([
            session(0, [("trace", "s", true), ("find", "s", false), ("find", "s", true)]),
            session(1, [("find", "s", false), ("pond", "s", true)]),
            session(3, [("find", "s", true)]),
        ], calendar: calendar)
        XCTAssertEqual(summary.lasting["trace"], .init(right: 0, total: 1))
        XCTAssertEqual(summary.lasting["pond"], .init(right: 1, total: 1))
        XCTAssertEqual(summary.lasting["find"], .init(right: 1, total: 2))
        XCTAssertEqual(summary.repetitions, ["s": 4])
        XCTAssertEqual(summary.completed, .init(right: 3, total: 3))
        XCTAssertEqual(summary.help["find"]?.misses, 2)
        XCTAssertEqual(LearningSummary.middle(summary.minutes), 2)
    }

    // MARK: Animals

    func testAnimalsMoveSmoothlyAndStayNearHome() {
        for (i, plant) in Plant.all.enumerated() {
            let gait = Gait.of(plant.spot.visitor.art)
            let span = i % 2 == 0 ? 140.0 : -140.0
            var last = AnimalPose.at(1000, gait: gait, span: span, seed: i)
            for frame in 1...9000 {
                let pose = AnimalPose.at(1000 + Double(frame) / 30, gait: gait, span: span, seed: i)
                XCTAssertLessThan(abs(pose.x - last.x), 3.5, plant.spot.visitor.art)
                XCTAssertLessThan(abs(pose.y - last.y), 5, plant.spot.visitor.art)
                let range = gait == .flutter ? -41.0...41 : min(0, span) - 0.01...max(0, span) + 0.01
                XCTAssertTrue(range.contains(pose.x), plant.spot.visitor.art)
                last = pose
            }
        }
    }

    func testMeadowStaysCalm() {
        // On average, fewer than half of the animals on the ground are on the move.
        let grounded = Plant.all.indices.filter { Gait.of(Plant.all[$0].spot.visitor.art) != .flutter }
        var moving = 0
        for second in 0..<600 {
            moving += grounded.filter {
                AnimalPose.at(Double(second), gait: Gait.of(Plant.all[$0].spot.visitor.art), span: 100, seed: $0).isMoving
            }.count
        }
        XCTAssertLessThan(Double(moving) / Double(600 * grounded.count), 0.5)
    }

    func testAnimalDrawingsExist() {
        for animal in Gait.steppers {
            for step in 1...2 { XCTAssertNotNil(UIImage(named: "Art/\(animal)-walk\(step)"), animal) }
        }
        for animal in Gait.sleepers { XCTAssertNotNil(UIImage(named: "Art/\(animal)-asleep"), animal) }
    }

    // MARK: Weather

    func testWeatherIsUnderstoodAndStaysCalm() {
        XCTAssertEqual(Weather(code: 0)?.kind, .clear)
        XCTAssertEqual(Weather(code: 2), .usual)
        XCTAssertEqual(Weather(code: 3)?.kind, .cloudy)
        XCTAssertEqual(Weather(code: 45)?.kind, .fog)
        XCTAssertEqual(Weather(code: 53), Weather(kind: .rain, strength: 0.5))
        XCTAssertEqual(Weather(code: 95), Weather(kind: .rain, strength: 1.5), "No thunder")
        XCTAssertEqual(Weather(code: 73)?.kind, .snow)
        XCTAssertNil(Weather(code: 42))
        let answer = #"{"latitude":40.7,"current":{"time":"2026-12-28T09:15","interval":900,"weather_code":71}}"#
        XCTAssertEqual(Weather.read(Data(answer.utf8)), Weather(kind: .snow, strength: 0.5))
        XCTAssertNil(Weather.read(Data("<html>".utf8)))
    }

    /// Only a rounded place goes out, and nothing else.
    func testOnlyARoundedPlaceIsSent() throws {
        let request = Weather.request(latitude: 40.748817, longitude: -73.985428)
        XCTAssertEqual(request.url?.absoluteString, "https://api.open-meteo.com/v1/forecast?latitude=40.7&longitude=-74.0&current=weather_code&daily=sunrise,sunset&forecast_days=1&timeformat=unixtime&timezone=auto")
        XCTAssertNil(request.httpBody)
    }

    func testNightFollowsTheSun() throws {
        func light(_ time: String, _ zone: String) throws -> Daylight {
            let zone = try XCTUnwrap(TimeZone(identifier: zone))
            let reader = DateFormatter()
            reader.locale = Locale(identifier: "en_US_POSIX")
            reader.timeZone = zone
            reader.dateFormat = "yyyy-MM-dd HH:mm"
            let date = try XCTUnwrap(reader.date(from: time))
            return SunTimes.estimated(on: date, in: zone).light(at: date)
        }
        // Dark by half past five in winter, and light until eight in summer.
        XCTAssertEqual(try light("2026-12-28 12:00", "America/New_York"), .day)
        XCTAssertEqual(try light("2026-12-28 16:00", "America/New_York"), .evening)
        XCTAssertEqual(try light("2026-12-28 17:30", "America/New_York"), .night)
        XCTAssertEqual(try light("2026-12-28 02:00", "America/New_York"), .night)
        XCTAssertEqual(try light("2026-12-28 07:30", "America/New_York"), .morning)
        XCTAssertEqual(try light("2026-06-21 17:30", "America/New_York"), .day)
        XCTAssertEqual(try light("2026-06-21 20:00", "America/New_York"), .evening)
        XCTAssertEqual(try light("2026-06-21 21:30", "America/New_York"), .night)
        // Summer in December, and a place that keeps its clocks as they are.
        XCTAssertEqual(try light("2026-12-28 17:30", "Australia/Sydney"), .day)
        XCTAssertEqual(try light("2026-12-28 19:00", "Asia/Kolkata"), .night)

        // The real times, when the weather is on: 07:20 to 16:35 in New York.
        let answer = #"{"current":{"time":1798498800,"weather_code":3},"daily":{"time":[1798434000],"sunrise":[1798460400],"sunset":[1798493700]}}"#
        let sun = try XCTUnwrap(Weather.readSun(Data(answer.utf8)))
        let sunset = Date(timeIntervalSince1970: 1798493700)
        XCTAssertEqual(sun.light(at: sunset), .evening)
        XCTAssertEqual(sun.light(at: sunset.addingTimeInterval(1860)), .night)
        XCTAssertEqual(sun.light(at: sunset.addingTimeInterval(86400 + 1860)), .night)
        XCTAssertEqual(Weather.read(Data(answer.utf8))?.kind, .cloudy)
        XCTAssertNil(Weather.readSun(Data(#"{"current":{"weather_code":3}}"#.utf8)))
    }

    func testWeatherIsOffUntilAGrownUpTurnsItOn() throws {
        XCTAssertFalse(ReadingProgress().realWeather)
        XCTAssertFalse(try JSONDecoder().decode(ReadingProgress.self, from: Data("{}".utf8)).realWeather)
    }

    // MARK: Listening to her read

    /// Frames in which the model was sure of each phone. "." is a pause.
    private func frames(_ said: String) -> PhoneFrames {
        var logits: [Float] = []
        for phone in said {
            for frame in 0..<(phone == "." ? 20 : 4) {
                var row = [Float](repeating: -12, count: PhoneFrames.phones.count)
                row[phone == "." || frame == 3 ? 0 : PhoneFrames.index[String(phone)]!] = 0
                logits += row
            }
        }
        return PhoneFrames(logits: logits)
    }

    func testReadingIsMatchedKindly() {
        XCTAssertEqual(PhoneFrames.phones.count, 55)
        XCTAssertEqual(frames(".kæt.").text, "kæt")
        func match(_ said: String, _ word: String) -> ReadingMatcher.Match {
            ReadingMatcher.word(Curriculum.shared.split(word), in: frames(said))
        }
        XCTAssertEqual(match(".kæt.", "cat"), .exact)
        XCTAssertEqual(match(".tæt.", "cat"), .exact, "Young children often say t for k")
        XCTAssertEqual(match(".wɛd.", "red"), .exact)
        XCTAssertEqual(match(".k.æ.t.kæt.", "cat"), .exact, "She may sound it out first")
        XCTAssertNotEqual(match(".kæp.", "cat"), .exact)
        XCTAssertEqual(match(".dɑg.", "cat"), .none)
        XCTAssertEqual(match("....", "cat"), .none)
        XCTAssertEqual(ReadingMatcher.sound("b", in: frames(".bʌ.")), .exact)
        XCTAssertEqual(ReadingMatcher.sound("s", in: frames(".s.s.")), .exact)
        XCTAssertEqual(ReadingMatcher.sound("s", in: frames(".mæm.")), .none)
    }

    func testStoryLinesAreFollowedInOrder() {
        let line = ["the", "dog", "sat", "on", "the", "mat"]
        func follow(_ said: String, from next: Int = 0) -> [Int] { ReadingMatcher.follow(line, from: next, in: frames(said)).found }
        XCTAssertEqual(follow(".ðʌ|dɑg|sæt|ɑn|ðʌ|mæt."), Array(0..<6))
        XCTAssertEqual(follow(".ðʌ|dɑg."), [0, 1])
        XCTAssertEqual(follow(".sæt|ɑn.", from: 2), [2, 3])
        // A repeated word and a missed one don't stop her.
        XCTAssertTrue(Set(follow(".ðʌ|dɑg|dɑg|sæt|ðʌ|mæt.")).isSuperset(of: [0, 1, 2, 4, 5]))
        XCTAssertTrue(follow(".hɛlo.").isEmpty)
    }

    func testEveryWordCanBeRecognized() {
        for lesson in Curriculum.shared.lessons {
            for word in lesson.words { XCTAssertGreaterThanOrEqual(Phonetics.word(word.graphemes).count, word.graphemes.count, word.text) }
            for page in lesson.pages {
                for word in page.text.split(separator: " ") {
                    XCTAssertFalse(Phonetics.word(word.trimmingCharacters(in: .punctuationCharacters)).isEmpty, String(word))
                }
            }
        }
        for g in Curriculum.shared.graphemes { XCTAssertNotNil(Phonetics.sounds[g.sound], g.sound) }
    }

    private func listen(to text: String) async throws -> PhoneFrames {
        let recording = await Voice.recording(of: text)
        let file = try AVAudioFile(forReading: XCTUnwrap(recording, text))
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)))
        try file.read(into: buffer)
        // A quiet room, and the pause after which the app looks at what she said.
        let quiet = (0..<Int(file.processingFormat.sampleRate * 0.45)).map { _ in Float.random(in: -0.002...0.002) }
        let samples: [Float] = quiet + UnsafeBufferPointer(start: buffer.floatChannelData![0], count: Int(buffer.frameLength)) + quiet
        let start = Date()
        let frames = await Ear.shared.listen(to: samples, at: file.processingFormat.sampleRate)
        print("EAR '\(text)' = \(frames?.text ?? "nothing") in \(Date().timeIntervalSince(start)) s")
        return try XCTUnwrap(frames)
    }

    /// The real speech model, on the app's own voice.
    func testTheSpeechModelRecognizesWords() async throws {
        let start = Date()
        let loaded = await Ear.shared.load()
        print("EAR loaded in \(Date().timeIntervalSince(start)) s")
        XCTAssertTrue(loaded)
        var words: [Word] = []
        for word in Curriculum.shared.lessons.flatMap(\.words) where await Voice.recording(of: word.text) != nil { words.append(word) }
        var missed: [String] = [], mistaken: [String] = []
        for (i, word) in words.enumerated() {
            let frames = try await listen(to: word.text)
            if ReadingMatcher.word(word.graphemes, in: frames) != .exact { missed.append("\(word.text) (\(frames.text))") }
            let other = words[(i + 7) % words.count]
            if other != word, ReadingMatcher.word(other.graphemes, in: frames) == .exact { mistaken.append("\(word.text) for \(other.text)") }
        }
        print("EAR missed \(missed) and mistook \(mistaken) of \(words.count) words")
        XCTAssertLessThanOrEqual(missed.count, words.count / 20, "\(missed)")
        XCTAssertLessThanOrEqual(mistaken.count, words.count / 50, "\(mistaken)")
        let line = ["a", "fox", "sat", "in", "a", "box"]
        let frames = try await listen(to: "A fox sat in a box.")
        XCTAssertGreaterThanOrEqual(ReadingMatcher.follow(line, from: 0, in: frames).found.count, 5)
        XCTAssertLessThan(ReadingMatcher.follow(["the", "king", "had", "a", "hen"], from: 0, in: frames).found.count, 4)
    }

    /// A stuck audio service must never freeze the screen.
    @MainActor
    func testVoiceNeverHoldsUpTheScreen() async {
        AudioWork.add { Thread.sleep(forTimeInterval: 3) }
        let start = Date()
        let voice = Voice()
        voice.say(.sound("a"))
        voice.play(.grow)
        try? await Task.sleep(for: .milliseconds(300))
        voice.stop()
        voice.stopEffect()
        XCTAssertLessThan(Date().timeIntervalSince(start), 2)
        // A test machine's own audio can stall for 15 seconds at every call.
        // Once the service is back, she hears the next thing and the app knows when it ends.
        let spoken = expectation(description: "spoken")
        voice.say(.sound("a"), .then { spoken.fulfill() })
        await fulfillment(of: [spoken], timeout: 180)
    }

    func testVoiceGateHearsSpeechButNotTheRoom() {
        var gate = VoiceGate()
        for _ in 0..<100 { gate.add(0.004, seconds: 0.02) }
        XCTAssertFalse(gate.hasSpoken)
        for _ in 0..<10 { gate.add(0.05, seconds: 0.02) }
        XCTAssertTrue(gate.hasSpoken)
        for _ in 0..<50 { gate.add(0.004, seconds: 0.02) }
        XCTAssertGreaterThan(gate.quietFor, 0.9)
        var click = VoiceGate()
        for i in 0..<100 { click.add(i == 50 ? 0.3 : 0.004, seconds: 0.02) }
        XCTAssertFalse(click.hasSpoken)
    }
}
