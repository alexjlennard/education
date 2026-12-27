import XCTest

/// Plays real visits by touch and keeps a picture of every kind of screen.
final class MeadowUITests: XCTestCase {
    private let app = XCUIApplication()
    private var pictured: Set<String> = []

    override func setUp() { continueAfterFailure = false }

    private func launch(_ arguments: String...) {
        app.launchArguments = ["-fresh", "-still", "-hour", "10"] + arguments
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

    /// Answers whatever is on screen until the watering can appears.
    private var heardAWord = false

    private func playVisit() {
        for _ in 0..<16 {
            Thread.sleep(forTimeInterval: 0.6)
            guard app.buttons["Leave"].exists else { return }
            if app.buttons["Seed 2"].exists {
                snap("02-seed")
                app.buttons["Seed 2"].tap()
            } else if app.buttons["Letter"].exists {
                snap("03-meet")
            } else if element("Trace").exists {
                trace()
            } else if app.buttons["Right tile"].exists {
                snap(app.buttons["Hear it again"].frame.height > 170 ? "06-first-sound" : "05-find")
                app.buttons["Right tile"].tap()
            } else if app.buttons["Right picture"].exists {
                snap("08-match")
                app.buttons["Right picture"].tap()
            } else if element("Sound tiles").exists {
                snap("06-slide-hint")
                drag(element("Sound tiles"), CGVector(dx: 0.04, dy: 0.5), CGVector(dx: 0.96, dy: 0.5))
                snap("07-blend-waiting")
                // The first time, wait for the word to be said without the ear being tapped.
                if heardAWord { app.buttons["Hear the word"].tap() }
                heardAWord = true
                XCTAssertTrue(app.buttons["Next"].waitForExistence(timeout: 12))
                snap("07-blend")
            } else if app.buttons["Picture"].exists {
                snap("11-page-covered")
                app.buttons["Picture"].tap()
                snap("12-page-open")
            } else if app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'Tray '")).firstMatch.exists {
                build()
            }
            XCTAssertTrue(app.buttons["Next"].waitForExistence(timeout: 5))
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
        for _ in 0..<5 where !app.buttons["Next"].exists {
            for tile in app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'Tray '")).allElementsBoundByIndex
            where !app.buttons["Next"].exists && tile.exists && tile.isEnabled {
                tile.tap()
            }
        }
        snap("10-build-done")
    }

    private func water(_ name: String) {
        XCTAssertTrue(element("Plant").waitForExistence(timeout: 5))
        snap("13-water")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.4)).press(forDuration: 5)
        XCTAssertTrue(app.buttons["All done"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 5)
        snap(name)
        app.buttons["All done"].tap()
        XCTAssertTrue(element("Grown-ups").waitForExistence(timeout: 5))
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

    func testStoryVisitBringsAnAnimal() {
        launch("-grown", "8", "-visit", "8,2")
        playVisit()
        water("16-bloom-and-visitor")
        XCTAssertTrue(element("Visitor hen").waitForExistence(timeout: 5))
        snap("17-home-with-hen")
    }

    func testMeadowThroughTheDay() {
        launch("-grown", "13")
        snap("18-meadow-day")
        app.swipeRight()
        snap("19-meadow-scrolled")
        app.launchArguments = ["-fresh", "-still", "-grown", "9", "-hour", "18"]
        app.launch()
        snap("20-meadow-evening")
        app.launchArguments = ["-fresh", "-still", "-grown", "9", "-hour", "22"]
        app.launch()
        snap("21-meadow-night")
    }

    func testGrownUps() {
        launch()
        element("Grown-ups").press(forDuration: 2.6)
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 5))
        snap("22-grown-ups")
    }
}
