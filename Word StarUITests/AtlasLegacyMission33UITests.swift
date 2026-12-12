import XCTest

@MainActor
final class AtlasLegacyMission33UITests: XCTestCase {
    private struct SavedParty: Decodable {
        let letterStrings: [String]
        let foundWords: [String]
        let score: Int
        let tutorialMission: Int?
        let activeGameID: UUID?
    }

    private func testPreferences() throws -> [String: Any] {
        let containers = URL(fileURLWithPath: NSHomeDirectory()).deletingLastPathComponent()
        for folder in try FileManager.default.contentsOfDirectory(at: containers, includingPropertiesForKeys: nil) {
            let preferences = folder.appendingPathComponent("Library/Preferences")
            guard let files = try? FileManager.default.contentsOfDirectory(at: preferences, includingPropertiesForKeys: nil) else { continue }
            for file in files where file.lastPathComponent.hasPrefix("WordStar.AtlasUITest.") && file.pathExtension == "plist" {
                guard let data = try? Data(contentsOf: file),
                      let values = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
                      values["tutorial_constellation_missions_v3_v1"] != nil else { continue }
                return values
            }
        }
        throw XCTSkip("The isolated Atlas UI test save was not found.")
    }

    private func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    func testLegacyMission33ContinuesAndKeepsPrimaryWordInArchive() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--atlas-ui-test", "--atlas-screen", "home",
                               "--atlas-state", "legacy-mission33", "--atlas-campaign-mission", "33"]
        app.launch()

        let continueButton = element("atlas-continue", in: app)
        XCTAssertTrue(continueButton.waitForExistence(timeout: 10))
        XCTAssertTrue(continueButton.label.contains("Продолжить"))
        continueButton.tap()

        let board = element("atlas-letter-field", in: app)
        XCTAssertTrue(board.waitForExistence(timeout: 10))
        let objective = element("atlas-tutorial-objective", in: app)
        XCTAssertTrue(objective.label.contains("Основные слова: 0/1"))
        let tiles = AtlasTriangleUITest.tiles(in: app, count: 9)
        var unused = Dictionary(grouping: tiles, by: { $0.label.lowercased() })
        let path = try "заморозка".map { character -> XCUIElement in
            let key = String(character)
            guard var matches = unused[key], !matches.isEmpty else {
                throw XCTSkip("Legacy board tile \(key) was not available.")
            }
            let selected = matches.removeFirst()
            unused[key] = matches
            return selected
        }
        try AtlasTriangleUITest.trace(path, avoiding: tiles)
        XCTAssertTrue(app.staticTexts["Миссия пройдена"].waitForExistence(timeout: 10))
        XCTAssertTrue(objective.label.contains("Основные слова: 1/1"))

        let continueMission = element("atlas-tutorial-continue", in: app)
        XCTAssertTrue(continueMission.exists)
        continueMission.tap()
        element("atlas-word-list", in: app).tap()
        XCTAssertTrue(app.staticTexts["Основное"].waitForExistence(timeout: 8))
        element("atlas-word-list-close", in: app).tap()

        element("atlas-finish-tutorial-stage", in: app).tap()
        XCTAssertTrue(element("atlas-tutorial-back", in: app).waitForExistence(timeout: 10))
        element("atlas-tutorial-back", in: app).tap()
        XCTAssertTrue(element("atlas-journey-back", in: app).waitForExistence(timeout: 10))
        element("atlas-journey-back", in: app).tap()

        let homeArchive = element("atlas-home-archive", in: app)
        XCTAssertTrue(homeArchive.waitForExistence(timeout: 10))
        homeArchive.tap()
        let values = try testPreferences()
        let archiveData = try XCTUnwrap(values["won_games_archive_v1"] as? Data)
        let games = try JSONDecoder().decode([SavedParty].self, from: archiveData)
        let legacyID = try XCTUnwrap(UUID(uuidString: "00000000-0000-0000-0000-000000000033"))
        let archived = try XCTUnwrap(games.first { $0.activeGameID == legacyID })
        XCTAssertEqual(archived.tutorialMission, 33)
        XCTAssertEqual(Set(archived.letterStrings), Set("заморозка".map(String.init)))
        XCTAssertEqual(archived.score, 155)
        XCTAssertEqual(archived.foundWords.count, 9)
        XCTAssertTrue(archived.foundWords.contains("заморозка"))
        XCTAssertTrue((values["tutorial_constellation_missions_v3_v1"] as? [Int] ?? []).contains(34))

        let archiveRow = element("atlas-won-game-\(legacyID.uuidString)", in: app)
        XCTAssertTrue(archiveRow.waitForExistence(timeout: 10))
        archiveRow.tap()
        element("atlas-word-list", in: app).tap()
        XCTAssertTrue(app.staticTexts["Основное"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["заморозка"].exists)
        app.terminate()
    }
}
