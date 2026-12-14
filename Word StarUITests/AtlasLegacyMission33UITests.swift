import XCTest

@MainActor
final class AtlasLegacyMission33UITests: XCTestCase {
    private func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    func testLegacyMission33ContinuesWithOldHintAndKeepsPrimaryWordInArchive() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--atlas-ui-test", "--atlas-screen", "home",
                               "--atlas-state", "legacy-mission33", "--atlas-campaign-mission", "33"]
        app.launch()

        let continueButton = element("atlas-continue", in: app)
        XCTAssertTrue(continueButton.waitForExistence(timeout: 10))
        XCTAssertTrue(continueButton.label.contains("Продолжить"))
        continueButton.tap()

        XCTAssertTrue(element("atlas-letter-field", in: app).waitForExistence(timeout: 10))
        let objective = element("atlas-tutorial-objective", in: app)
        XCTAssertTrue(objective.label.contains("Основные слова: 0/1"))
        XCTAssertTrue(objective.label.contains("Способ надолго сохранить продукты"))

        let tiles = AtlasTriangleUITest.tiles(in: app, count: 9)
        XCTAssertEqual(tiles.count, 9)
        for tile in tiles { XCTAssertTrue(tile.waitForExistence(timeout: 5)) }
        var unused = Dictionary(grouping: tiles, by: { $0.label.lowercased() })
        let path = try "заморозка".map { character -> XCUIElement in
            let key = String(character)
            let matches = try XCTUnwrap(unused[key], "Legacy board is missing tile \(key)")
            let selected = try XCTUnwrap(matches.first, "No unused tile \(key) remains")
            unused[key] = Array(matches.dropFirst())
            return selected
        }
        try AtlasTriangleUITest.trace(path, avoiding: tiles)
        XCTAssertTrue(app.staticTexts["Миссия пройдена"].waitForExistence(timeout: 10))

        let continueMission = element("atlas-tutorial-continue", in: app)
        XCTAssertTrue(continueMission.exists)
        continueMission.tap()
        XCTAssertTrue(objective.label.contains("Основные слова: 1/1"))
        element("atlas-word-list", in: app).tap()
        XCTAssertTrue(app.staticTexts["Основное"].waitForExistence(timeout: 8))
        element("atlas-word-list-close", in: app).tap()

        element("atlas-finish-tutorial-stage", in: app).tap()
        let mission34 = element("atlas-tutorial-start-34", in: app)
        XCTAssertTrue(mission34.waitForExistence(timeout: 10), "Completing mission 33 should open mission 34")
        element("atlas-tutorial-back", in: app).tap()
        element("atlas-journey-back", in: app).tap()

        let homeArchive = element("atlas-home-archive", in: app)
        XCTAssertTrue(homeArchive.waitForExistence(timeout: 10))
        homeArchive.tap()
        let legacyID = try XCTUnwrap(UUID(uuidString: "00000000-0000-0000-0000-000000000033"))
        let archiveRow = element("atlas-won-game-\(legacyID.uuidString)", in: app)
        XCTAssertTrue(archiveRow.waitForExistence(timeout: 10))
        XCTAssertTrue(archiveRow.label.contains("ЗАМОРОЗКА"))
        XCTAssertTrue(archiveRow.label.contains("155"))
        archiveRow.tap()
        element("atlas-word-list", in: app).tap()
        XCTAssertTrue(app.staticTexts["Основное"].waitForExistence(timeout: 8))
        for word in ["заморозка", "замор", "мороз", "коза", "роза", "рак", "мак", "за", "но"] {
            XCTAssertTrue(app.staticTexts[word].exists, "Archived mission is missing \(word)")
        }
        app.terminate()
    }

    func testCurrentMission33BoardStillResumesWhenCoreWordIsFilteredOut() {
        let app = XCUIApplication()
        app.launchArguments = ["--atlas-ui-test", "--atlas-screen", "home",
                               "--atlas-state", "current-mission33-filtered", "--atlas-campaign-mission", "33"]
        app.launch()

        let continueButton = element("atlas-continue", in: app)
        XCTAssertTrue(continueButton.waitForExistence(timeout: 10))
        continueButton.tap()
        XCTAssertTrue(element("atlas-letter-field", in: app).waitForExistence(timeout: 10))
        let objective = element("atlas-tutorial-objective", in: app)
        XCTAssertTrue(objective.label.range(of: "Основные слова: 0/[1-9][0-9]*", options: .regularExpression) != nil)
        XCTAssertTrue(objective.label.contains("Отделение холодильника"))
        app.terminate()
    }
}
