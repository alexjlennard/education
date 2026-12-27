import XCTest

/// Plays real visits by touch and keeps a picture of every kind of screen.
final class MeadowUITests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() { continueAfterFailure = false }

    private func launch(_ arguments: String...) {
        app.launchArguments = ["-fresh"] + arguments
        app.launch()
    }

    private func snap(_ name: String) {
        Thread.sleep(forTimeInterval: 0.8)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func next() {
        let button = app.buttons["Next"]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        button.tap()
    }

    private func waitForNewStep() { Thread.sleep(forTimeInterval: 0.8) }

    func testFirstVisitGrowsThePlant() {
        launch()
        snap("01-home-new")
        app.buttons["Next lesson"].tap()
        for i in 0..<2 {
            XCTAssertTrue(app.buttons["Letter"].waitForExistence(timeout: 5))
            if i == 0 { snap("02-meet") }
            next()
            let pad = app.descendants(matching: .any)["Trace"].firstMatch
            XCTAssertTrue(pad.waitForExistence(timeout: 5))
            pad.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.4))
                .press(forDuration: 0.1, thenDragTo: pad.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.7)))
            if i == 0 { snap("03-trace") }
            next()
        }
        for i in 0..<4 {
            waitForNewStep()
            XCTAssertTrue(app.buttons["Right tile"].waitForExistence(timeout: 5))
            if i == 0 {
                app.buttons["Other tile"].firstMatch.tap()
                snap("04-find-gentle-miss")
            }
            app.buttons["Right tile"].tap()
            next()
        }
        XCTAssertTrue(app.buttons["All done"].waitForExistence(timeout: 5))
        snap("05-end")
        app.buttons["All done"].tap()
        XCTAssertTrue(app.buttons["Next lesson"].waitForExistence(timeout: 5))
        snap("06-home-sprout")
    }

    func testWordsVisit() {
        launch("-visit", "6,1")
        for _ in 0..<2 {
            waitForNewStep()
            app.buttons["Right tile"].tap()
            next()
        }
        for i in 0..<4 {
            waitForNewStep()
            let tiles = app.descendants(matching: .any)["Sound tiles"].firstMatch
            XCTAssertTrue(tiles.waitForExistence(timeout: 5))
            tiles.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5)).press(
                forDuration: 0.1, thenDragTo: tiles.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)),
                withVelocity: .slow, thenHoldForDuration: 0.1)
            if i == 0 { snap("07-blend") }
            app.buttons["Hear the word"].tap()
            if i == 0 { snap("08-blend-revealed") }
            next()
        }
        for (i, word) in [["n", "e", "s", "t"], ["t", "e", "n", "t"]].enumerated() {
            waitForNewStep()
            if i == 0 { snap("09-build") }
            for letter in word {
                Thread.sleep(forTimeInterval: 0.6)
                let tile = app.buttons.matching(identifier: "Tray \(letter)")
                    .allElementsBoundByIndex.first { $0.isEnabled }
                if tile == nil { snap("99-missing-\(letter)") }
                XCTAssertNotNil(tile, "\(letter) in \(word); tray: \(app.buttons.allElementsBoundByIndex.map(\.identifier))")
                tile?.tap()
            }
            if i == 0 { snap("10-build-done") }
            next()
        }
        XCTAssertTrue(app.buttons["All done"].waitForExistence(timeout: 5))
    }

    func testStoryVisit() {
        launch("-visit", "8,2")
        for _ in 0..<2 {
            waitForNewStep()
            let tiles = app.descendants(matching: .any)["Sound tiles"].firstMatch
            tiles.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.5)).press(
                forDuration: 0.1, thenDragTo: tiles.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)),
                withVelocity: .slow, thenHoldForDuration: 0.1)
            app.buttons["Hear the word"].tap()
            next()
        }
        waitForNewStep()
        snap("11-heart-word")
        next()
        for i in 0..<5 {
            waitForNewStep()
            if i == 0 { snap("12-story-before") }
            app.buttons["Picture"].tap()
            if i == 0 { snap("13-story-after") }
            next()
        }
        XCTAssertTrue(app.buttons["All done"].waitForExistence(timeout: 5))
    }

    func testGrownUps() {
        launch()
        app.descendants(matching: .any)["Grown-ups"].firstMatch.press(forDuration: 2.6)
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 5))
        snap("14-grown-ups")
        app.staticTexts["Record the letter sounds"].tap()
        snap("15-record")
    }
}
