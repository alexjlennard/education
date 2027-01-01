import XCTest

/// Plays real visits by touch and keeps a picture of every kind of screen.
final class MeadowUITests: XCTestCase {
    private let app = XCUIApplication()
    private var pictured: Set<String> = []

    override func setUp() { continueAfterFailure = false }

    private func launch(_ arguments: String...) {
        // Most tests start after the listening games.
        let listened = arguments.contains("-listened") ? [] : ["-listened", "8"]
        app.launchArguments = ["-fresh", "-still", "-hour", "10"] + listened + arguments
        app.launch()
    }

    private func snap(_ name: String) {
        guard pictured.insert(name).inserted else { return }
        Thread.sleep(forTimeInterval: 1.3)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func element(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }

    private func drag(_ element: XCUIElement, _ from: CGVector, _ to: CGVector) {
        element.coordinate(withNormalizedOffset: from).press(
            forDuration: 0.05, thenDragTo: element.coordinate(withNormalizedOffset: to), withVelocity: .slow, thenHoldForDuration: 0.1)
    }

    /// Choices wait for the question, so the tests do too.
    private func pick(_ button: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let ready = expectation(for: NSPredicate(format: "exists == true AND isEnabled == true"), evaluatedWith: button)
        XCTAssertEqual(XCTWaiter().wait(for: [ready], timeout: 25), .completed, file: file, line: line)
        button.tap()
    }

    private var heardAWord = false

    /// Answers whatever is on screen until the watering can appears.
    private func playVisit() {
        for _ in 0..<16 {
            Thread.sleep(forTimeInterval: 0.6)
            guard app.buttons["Leave"].exists else { return }
            if app.buttons["Seed 2"].exists {
                snap("02-seed")
                pick(app.buttons["Seed 2"])
            } else if app.buttons["Letter"].exists {
                snap("03-meet")
            } else if element("Trace").exists {
                trace()
            } else if app.buttons["Right tile"].exists {
                snap(app.buttons["Hear it again"].frame.height > 170 ? "06-first-sound" : "05-find")
                pick(app.buttons["Right tile"])
            } else if app.buttons["Right picture"].exists {
                snap("08-match")
                pick(app.buttons["Right picture"])
            } else if element("Sound tiles").exists {
                snap("06-slide-hint")
                // A slow simulator sometimes drops a whole drag, so slide again if no letter was touched.
                for _ in 0..<3 {
                    drag(element("Sound tiles"), CGVector(dx: 0.04, dy: 0.5), CGVector(dx: 0.96, dy: 0.5))
                    if app.buttons["Hear the word"].isEnabled { break }
                }
                snap("07-blend-waiting")
                // The first time, wait for the word to be said without the ear being tapped.
                if heardAWord { app.buttons["Hear the word"].tap() }
                heardAWord = true
                XCTAssertTrue(app.buttons["Next"].waitForExistence(timeout: 25))
                snap("07-blend")
            } else if app.buttons["Picture"].exists {
                snap("11-page-covered")
                pick(app.buttons["Picture"])
                snap("12-page-open")
            } else if app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'Tray '")).firstMatch.exists {
                build()
            }
            XCTAssertTrue(app.buttons["Next"].waitForExistence(timeout: 25))
            app.buttons["Next"].tap()
        }
    }

    private func trace() {
        let pad = element("Trace")
        guard pad.label.hasSuffix(" t") else { return snap("04-trace") }
        let size = pad.frame.size
        let k: CGFloat = min(app.frame.width, app.frame.height) > 700 ? 1.5 : 1
        let unit = min(size.width / 144, size.height / 184, 3 * k)
        func at(_ x: CGFloat, _ y: CGFloat) -> CGVector {
            CGVector(dx: 0.5 + (x - 50) * unit / size.width, dy: 0.5 + (y - 70) * unit / size.height)
        }
        drag(pad, at(46, 12), at(47, 90))
        snap("04-trace-vine")
        drag(pad, at(47, 90), at(67, 99))
        drag(pad, at(26, 42), at(70, 42))
        snap("04-trace-done")
    }

    /// Tries the letters until the word is built.
    private func build() {
        snap("09-build")
        pick(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'Tray '")).firstMatch)
        for _ in 0..<5 where !app.buttons["Next"].exists {
            for tile in app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'Tray '")).allElementsBoundByIndex
            where !app.buttons["Next"].exists && tile.exists && tile.isEnabled {
                tile.tap()
            }
        }
        snap("10-build-done")
    }

    private func water(_ name: String) {
        XCTAssertTrue(element("Plant").waitForExistence(timeout: 25))
        snap("13-water")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.4)).press(forDuration: 8)
        XCTAssertTrue(app.buttons["All done"].waitForExistence(timeout: 25))
        Thread.sleep(forTimeInterval: 5)
        snap(name)
        app.buttons["All done"].tap()
        XCTAssertTrue(element("Grown-ups").waitForExistence(timeout: 25))
    }

    func testFirstVisitGrowsThePlant() {
        launch()
        snap("01-home-new")
        app.buttons["Next lesson"].tap()
        playVisit()
        water("14-grew")
        snap("15-home-first-plant")
    }

    func testWordsVisit() {
        launch("-visit", "6,1")
        playVisit()
        water("14-grew-words")
    }

    func testPracticeBeforeNewSounds() {
        launch("-grown", "1", "-shaky")
        XCTAssertTrue(app.buttons["Next lesson"].waitForExistence(timeout: 25))
        XCTAssertTrue(app.buttons["Next lesson"].label.hasPrefix("Practice"))
        snap("65-home-thirsty-plant")
        element("Grown-ups").press(forDuration: 2.6)
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 25))
        // Small steps, because a full swipe goes right past it in the iPad's small window.
        for _ in 0..<8 where !app.buttons["Move on to new sounds"].waitForExistence(timeout: 2) {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.42)))
        }
        XCTAssertTrue(app.buttons["Move on to new sounds"].exists)
        snap("66-practising-first")
        app.buttons["Done"].tap()
        app.buttons["Next lesson"].tap()
        XCTAssertTrue(app.buttons["Letter"].waitForExistence(timeout: 25))
        snap("67-practice-visit")
        playVisit()
        water("68-perked-up")
        XCTAssertEqual(app.buttons["Next lesson"].label, "Next lesson")
        // The visit was noted for the grown-ups.
        element("Grown-ups").press(forDuration: 2.6)
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 25))
        for _ in 0..<5 where !app.buttons["How she learns"].isHittable { app.swipeUp() }
        app.buttons["How she learns"].tap()
        XCTAssertTrue(app.staticTexts["Usual length"].waitForExistence(timeout: 10))
        snap("69-how-she-learns")
    }

    func testStoryVisitBringsAnAnimal() {
        launch("-grown", "8", "-visit", "8,2")
        playVisit()
        water("16-bloom-and-visitor")
        XCTAssertTrue(element("Visitor hen").waitForExistence(timeout: 25))
        snap("17-home-with-hen")
    }

    func testAnimalsOnTheMove() {
        for (i, moment) in ["18", "26", "34"].enumerated() {
            launch("-grown", "9", "-moment", moment)
            snap("5\(i)-animals-at-\(moment)")
        }
        app.swipeRight()
        snap("53-animals-start")
        // Movement is really on here, and everything still answers to a tap.
        app.launchArguments = ["-fresh", "-hour", "10", "-listened", "8", "-grown", "9"]
        app.launch()
        XCTAssertTrue(app.buttons["Visitor hen"].waitForExistence(timeout: 10))
        snap("54-animals-live")
        app.buttons["Next lesson"].tap()
        XCTAssertTrue(app.buttons["Leave"].waitForExistence(timeout: 10))
    }

    func testChoicesWaitForTheQuestion() {
        launch("-visit", "6,1")
        XCTAssertTrue(app.buttons["Right tile"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Right tile"].isEnabled)
        snap("60-choices-wait")
        pick(app.buttons["Right tile"])
        XCTAssertTrue(app.buttons["Next"].waitForExistence(timeout: 5))
    }

    func testStoryOpensWhenSheReadsIt() {
        launch("-visit", "8,2", "-pretend-reading")
        var listened = false
        for _ in 0..<10 {
            Thread.sleep(forTimeInterval: 0.8)
            if app.buttons["Picture"].exists {
                XCTAssertTrue(element("Listening").waitForExistence(timeout: 25))
                snap("62-listening-to-a-line")
                // Nobody taps the picture: reading the line opens it.
                XCTAssertTrue(app.buttons["Next"].waitForExistence(timeout: 25))
                snap("63-line-read")
                listened = true
                break
            } else if element("Sound tiles").exists {
                drag(element("Sound tiles"), CGVector(dx: 0.04, dy: 0.5), CGVector(dx: 0.96, dy: 0.5))
                XCTAssertTrue(element("Listening").waitForExistence(timeout: 10))
                snap("61-listening-to-a-word")
            } else if app.buttons["Right tile"].exists {
                pick(app.buttons["Right tile"])
            } else if app.buttons["Right picture"].exists {
                pick(app.buttons["Right picture"])
            }
            XCTAssertTrue(app.buttons["Next"].waitForExistence(timeout: 25))
            app.buttons["Next"].tap()
        }
        XCTAssertTrue(listened)
    }

    func testPlantsInTheBreeze() {
        launch("-grown", "8", "-visit", "8,1", "-moment", "21")
        XCTAssertTrue(app.buttons["Right tile"].waitForExistence(timeout: 10))
        snap("64-plant-in-breeze")
    }

    func testMeadowThroughTheDay() {
        launch("-grown", "13")
        snap("18-meadow-day")
        app.swipeRight()
        snap("19-meadow-scrolled")
        app.launchArguments = ["-fresh", "-still", "-listened", "8", "-grown", "9", "-hour", "18"]
        app.launch()
        snap("20-meadow-evening")
        app.launchArguments = ["-fresh", "-still", "-listened", "8", "-grown", "9", "-hour", "22"]
        app.launch()
        snap("21-meadow-night")
    }

    func testMeadowInEveryWeather() {
        for (weather, hour) in [("clear", "10"), ("cloudy", "10"), ("fog", "10"), ("rain", "10"), ("snow", "10"), ("rain", "22"), ("snow", "18")] {
            app.launchArguments = ["-fresh", "-still", "-listened", "8", "-grown", "9", "-hour", hour, "-weather", weather]
            app.launch()
            XCTAssertTrue(app.buttons["Next lesson"].waitForExistence(timeout: 25))
            // The weather is only a picture, so it never gets in the way of a tap.
            XCTAssertTrue(app.buttons["Next lesson"].isHittable)
            snap("80-weather-\(weather)-\(hour)")
        }
    }

    /// Two misses in a row, and the next question has two pictures.
    func testFirstSoundsGetEasierWhenSheIsStuck() {
        launch("-listened", "0")
        app.buttons["Robin"].tap()
        var counts: [Int] = []
        for _ in 0..<8 where counts.count < 3 {
            Thread.sleep(forTimeInterval: 0.6)
            if app.buttons["Drum"].exists {
                while !app.buttons["Next"].exists { pick(app.buttons["Drum"]) }
            } else {
                XCTAssertTrue(app.buttons["Right picture"].waitForExistence(timeout: 10))
                counts.append(1 + app.buttons.matching(identifier: "Other picture").count)
                if counts.count < 3 { pick(app.buttons.matching(identifier: "Other picture").firstMatch) } else { snap("81-two-pictures") }
                pick(app.buttons["Right picture"])
            }
            XCTAssertTrue(app.buttons["Next"].waitForExistence(timeout: 25))
            app.buttons["Next"].tap()
        }
        XCTAssertEqual(counts, [3, 3, 2])
    }

    func testHelloThenListeningWithTheRobin() {
        launch("-listened", "0", "-ask")
        XCTAssertTrue(app.textFields["First name"].waitForExistence(timeout: 25))
        app.textFields["First name"].tap()
        app.typeText("Molly")
        snap("30-hello")
        app.buttons["Save"].tap()
        snap("31-home-robin")
        app.buttons["Robin"].tap()
        for _ in 0..<8 {
            Thread.sleep(forTimeInterval: 0.6)
            if app.buttons["Drum"].exists {
                while !app.buttons["Next"].exists { pick(app.buttons["Drum"]) }
                snap("32-drum")
            } else if app.buttons["Right picture"].exists {
                snap("33-first-sound-by-ear")
                pick(app.buttons["Right picture"])
            } else {
                break
            }
            XCTAssertTrue(app.buttons["Next"].waitForExistence(timeout: 25))
            app.buttons["Next"].tap()
        }
        XCTAssertTrue(app.buttons["All done"].waitForExistence(timeout: 25))
        snap("34-blossom")
        app.buttons["All done"].tap()
        XCTAssertTrue(app.buttons["Robin"].waitForExistence(timeout: 25))
        snap("35-home-one-blossom")
    }

    func testNameSign() {
        launch("-name", "Molly")
        app.buttons["Name sign"].tap()
        XCTAssertTrue(app.buttons["Name letter"].waitForExistence(timeout: 25))
        snap("36-name-sounds")
        while app.buttons["Name letter"].exists {
            app.buttons["Name letter"].tap()
            Thread.sleep(forTimeInterval: 0.6)
        }
        snap("37-name-build")
        for letter in ["M", "o", "ll", "y"] { pick(app.buttons["Name tile \(letter)"]) }
        XCTAssertTrue(app.buttons["All done"].waitForExistence(timeout: 25))
        snap("38-name-done")
        app.buttons["All done"].tap()
        XCTAssertTrue(app.buttons["Name sign"].waitForExistence(timeout: 25))
        snap("39-home-name-sign")
    }

    func testPond() {
        launch("-grown", "9", "-busy")
        XCTAssertTrue(app.buttons["Pond"].waitForExistence(timeout: 25))
        snap("40-home-pond")
        app.buttons["Pond"].tap()
        while app.buttons["Right fish"].waitForExistence(timeout: 3) {
            snap("41-pond")
            pick(app.buttons["Right fish"])
            // The fish swim, so on a slow machine a tap can miss.
            if !app.buttons["Next"].waitForExistence(timeout: 10), app.buttons["Right fish"].exists { pick(app.buttons["Right fish"]) }
            XCTAssertTrue(app.buttons["Next"].waitForExistence(timeout: 25))
            snap("42-pond-caught")
            app.buttons["Next"].tap()
        }
        XCTAssertTrue(app.buttons["All done"].waitForExistence(timeout: 25))
        snap("43-water-lily")
        app.buttons["All done"].tap()
        XCTAssertTrue(app.buttons["Pond"].waitForExistence(timeout: 25))
    }

    func testWordHuntKeepsAThing() {
        launch("-grown", "4", "-busy", "-name", "Molly")
        XCTAssertTrue(app.buttons["Word hunt"].waitForExistence(timeout: 25))
        snap("44-home-hunt")
        app.buttons["Word hunt"].tap()
        while app.buttons["Right thing"].waitForExistence(timeout: 3) {
            snap("45-hunt")
            pick(app.buttons["Right thing"])
            XCTAssertTrue(app.buttons["Next"].waitForExistence(timeout: 25))
            snap("46-hunt-found")
            app.buttons["Next"].tap()
        }
        XCTAssertTrue(app.buttons["Keep"].firstMatch.waitForExistence(timeout: 25))
        snap("47-keep")
        pick(app.buttons["Keep"].firstMatch)
        XCTAssertTrue(app.buttons["Spot 3"].waitForExistence(timeout: 25))
        snap("48-choose-a-spot")
        app.buttons["Spot 3"].tap()
        XCTAssertFalse(app.buttons["Spot 3"].waitForExistence(timeout: 2))
        snap("49-placed")
    }

    func testGrownUps() {
        launch("-grown", "3", "-busy", "-name", "Molly")
        element("Grown-ups").press(forDuration: 2.6)
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 25))
        snap("22-grown-ups")
        app.swipeUp()
        snap("23-grown-ups-more")
        app.swipeUp()
        app.buttons["Settings"].tap()
        snap("24-settings")
        for _ in 0..<5 where !app.switches["Match the weather outside"].isHittable { app.swipeUp() }
        XCTAssertEqual(app.switches["Match the weather outside"].value as? String, "0", "Nothing is sent until a grown-up turns it on")
        snap("24-weather-setting")
        for _ in 0..<5 where !app.buttons["Restore a copy"].isHittable { app.swipeUp() }
        snap("25-save-a-copy")
        app.buttons["Save a copy"].tap()
        // The system's own save screen opens over the app.
        Thread.sleep(forTimeInterval: 4)
        snap("26-choose-where-to-save")
    }
}
