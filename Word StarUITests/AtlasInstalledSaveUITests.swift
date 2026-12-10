import XCTest

/// Run on the simulator where b71ee2e was installed and the campaign played.
final class AtlasInstalledSaveUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    private struct SavedParty: Decodable {
        let letterStrings: [String]
        let foundWords: [String]
        let validWords: [String]
        let score: Int
        let isSurrendered: Bool
        let victoryRegistered: Bool
        let seedWord: String?
        let tutorialMission: Int?
        let activeGameID: UUID?
    }

    private func preferences() throws -> [String: Any] {
        let containers = URL(fileURLWithPath: NSHomeDirectory()).deletingLastPathComponent()
        for folder in try FileManager.default.contentsOfDirectory(at: containers, includingPropertiesForKeys: nil) {
            let url = folder.appendingPathComponent("Library/Preferences/CorlasnbIe.Word-Star.plist")
            if let data = try? Data(contentsOf: url),
               let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] {
                return plist
            }
        }
        throw XCTSkip("No existing Word Star installation in the simulator data containers.")
    }

    private func wonGames() throws -> [SavedParty] {
        guard let data = try preferences()["won_games_archive_v1"] as? Data else { return [] }
        return try JSONDecoder().decode([SavedParty].self, from: data)
    }

    private func ordinarySave(in preferences: [String: Any]) throws -> SavedParty? {
        guard let data = preferences["progress_snapshot_v1"] as? Data else { return nil }
        return try JSONDecoder().decode(SavedParty.self, from: data)
    }

    private func waitForSave<Value>(_ read: () throws -> Value?,
                                    file: StaticString = #filePath, line: UInt = #line) throws -> Value {
        let deadline = Date().addingTimeInterval(10)
        repeat {
            if let value = try read() { return value }
            // UserDefaults updates in the app before the simulator's preferences
            // service has written the plist inspected by this independent test.
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        } while Date() < deadline
        return try XCTUnwrap(nil as Value?, "The persisted snapshot did not arrive", file: file, line: line)
    }

    @MainActor private func element(_ id: String, _ app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @MainActor private func capture(_ name: String, _ app: XCUIApplication) {
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = name
        screenshot.lifetime = .keepAlways
        add(screenshot)
    }

    @MainActor private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<4 where !element.isHittable { app.swipeUp() }
        XCTAssertTrue(element.isHittable)
    }

    @MainActor func testInPlaceUpgradeAndGeneratedFreeFlightArchive() throws {
        let beforeLaunch = try wonGames()
        let previousFlightID = try ordinarySave(in: preferences())?.activeGameID
        let campaignIDs = Set(beforeLaunch.filter { $0.tutorialMission != nil }.compactMap(\.activeGameID))
        try XCTSkipUnless(campaignIDs.count >= 5, "Play at least the first constellation on the baseline, and install the new app in place.")
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
        app.launch()

        element("atlas-home-archive", app).tap()
        let all = element("atlas-archive-size-0", app)
        XCTAssertTrue(all.waitForExistence(timeout: 10))
        XCTAssertTrue(all.isSelected)
        XCTAssertEqual(try Set(wonGames().filter { $0.tutorialMission != nil }.compactMap(\.activeGameID)), campaignIDs)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "atlas-won-game-")).firstMatch.exists)
        capture("ws011-compact-archive-migrated-real-campaign", app)
        element("atlas-archive-back", app).tap()

        element("atlas-journey", app).tap()
        element("atlas-tutorial-chapter-1", app).tap()
        let flight = element("atlas-constellation-flight-3", app)
        XCTAssertTrue(flight.waitForExistence(timeout: 8))
        reveal(flight, in: app)
        flight.tap()
        let replace = app.alerts.buttons["Заменить"]
        if replace.waitForExistence(timeout: 2) { replace.tap() }

        let board = element("atlas-letter-field", app)
        XCTAssertTrue(board.waitForExistence(timeout: 45))
        // Read the generated board from the persisted snapshot to choose swipes.
        // Neither the user's words nor the win is seeded into the running app.
        let generated = try waitForSave {
            guard let save = try ordinarySave(in: preferences()), save.activeGameID != previousFlightID else { return nil as SavedParty? }
            return save
        }
        let id = try XCTUnwrap(generated.activeGameID)
        XCTAssertTrue(generated.foundWords.isEmpty)
        XCTAssertFalse(generated.victoryRegistered)
        XCTAssertEqual(generated.letterStrings.count, 3)
        let seed = try XCTUnwrap(generated.seedWord)
        let candidates = [seed] + generated.validWords.filter { $0 != seed }
        let continueWin = element("atlas-play-remaining", app)
        for word in candidates {
            try AtlasTriangleUITest.trace(word, in: app)
            let accepted = try waitForSave {
                guard let save = try ordinarySave(in: preferences()), save.foundWords.contains(word) else { return nil as SavedParty? }
                return save
            }
            if accepted.victoryRegistered { break }
        }
        XCTAssertTrue(continueWin.waitForExistence(timeout: 10))
        let archived = try waitForSave { try wonGames().first { $0.activeGameID == id } }
        XCTAssertTrue(archived.victoryRegistered)
        XCTAssertGreaterThan(archived.score, 0)
        continueWin.tap()
        element("atlas-back", app).tap()
        element("atlas-tutorial-back", app).tap()
        element("atlas-journey-back", app).tap()
        app.terminate()
        app.launch()

        element("atlas-home-archive", app).tap()
        element("atlas-archive-size-3", app).tap()
        let row = element("atlas-won-game-\(id.uuidString)", app)
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        reveal(row, in: app)
        XCTAssertTrue(row.label.contains(seed.uppercased()))
        capture("ws011-compact-archive-real-flight-and-campaign", app)
        row.tap()
        XCTAssertTrue(board.waitForExistence(timeout: 8))
        let extra = try XCTUnwrap(candidates.first { !archived.foundWords.contains($0) })
        try AtlasTriangleUITest.trace(extra, in: app)
        let updated = try waitForSave { try wonGames().first { $0.activeGameID == id && $0.score > archived.score } }
        XCTAssertTrue(updated.foundWords.contains(extra))
        XCTAssertEqual(try wonGames().filter { $0.activeGameID == id }.count, 1)
        XCTAssertEqual(try ordinarySave(in: preferences())?.activeGameID, id)

        let unavailableWord = try XCTUnwrap(candidates.first { !updated.foundWords.contains($0) })
        let tiles = AtlasTriangleUITest.tiles(in: app)
        let positions = tiles.map { ($0.label.lowercased(), CGPoint(x: $0.frame.midX, y: $0.frame.midY)) }
        let unavailablePath = try unavailableWord.map { letter in
            try XCTUnwrap(positions.first { $0.0 == String(letter) }?.1)
        }
        element("atlas-game-menu", app).tap()
        app.buttons["Сдаться / Открыть все слова"].tap()
        app.alerts.buttons["Сдаться и открыть все слова"].tap()
        let revealText = app.staticTexts["Партия завершена. Все ответы раскрыты."]
        XCTAssertTrue(revealText.waitForExistence(timeout: 8))
        let close = element("atlas-word-list-close", app)
        close.tap()
        element("atlas-back", app).tap()
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        XCTAssertTrue(element("atlas-archive-size-3", app).isSelected)
        row.tap()
        XCTAssertTrue(board.waitForExistence(timeout: 8))
        XCTAssertFalse(element("atlas-game-menu", app).exists)
        let score = element("atlas-score", app)
        let beforeUnavailableSwipe = score.label
        try AtlasSimulatorTouchPath.send(unavailablePath)
        XCTAssertEqual(score.label, beforeUnavailableSwipe)
        XCTAssertEqual(try wonGames().first { $0.activeGameID == id }?.score, updated.score)
        element("atlas-word-list", app).tap()
        XCTAssertTrue(revealText.waitForExistence(timeout: 8))
        _ = try waitForSave { try wonGames().first { $0.activeGameID == id && $0.isSurrendered } }
        capture("ws011-compact-archived-flight-read-only", app)
    }

    @MainActor func testOlderInstallationRecoversOnlyRetainedCampaignBoard() throws {
        let before = try preferences()
        guard let data = before["tutorial_progress_snapshot_v1"] as? Data,
              let completed = before["tutorial_constellation_missions_v3_v1"] as? [Int] else {
            throw XCTSkip("Set up the retained campaign snapshot from the build before WS-009.")
        }
        let retained = try JSONDecoder().decode(SavedParty.self, from: data)
        try XCTSkipUnless(retained.activeGameID == nil && completed.count > 1 && (try wonGames()).isEmpty,
                          "This scenario requires a pre-archive campaign installation with one retained win.")
        let mission = try XCTUnwrap(retained.tutorialMission)
        XCTAssertTrue(completed.contains(mission))

        let app = XCUIApplication()
        app.launch()
        element("atlas-home-archive", app).tap()
        let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "atlas-won-game-")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        let recovered = try waitForSave { try wonGames().first }
        let id = try XCTUnwrap(recovered.activeGameID)
        XCTAssertEqual(recovered.score, retained.score)
        XCTAssertEqual(recovered.letterStrings, retained.letterStrings)
        XCTAssertEqual(recovered.foundWords, retained.foundWords)
        XCTAssertEqual(recovered.tutorialMission, mission)
        XCTAssertEqual(try wonGames().count, 1)
        XCTAssertEqual(try preferences()["tutorial_constellation_missions_v3_v1"] as? [Int], completed)
        capture("ws011-compact-archive-retained-legacy-win", app)
        app.terminate()
        app.launch()
        element("atlas-home-archive", app).tap()
        XCTAssertTrue(element("atlas-won-game-\(id.uuidString)", app).waitForExistence(timeout: 10))
        XCTAssertEqual(try wonGames().count, 1)
    }

}
