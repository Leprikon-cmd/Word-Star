import XCTest

final class AtlasRedesignUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor private func launch(_ arguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments = ["--atlas-ui-test"] + arguments
        app.launch()
        return app
    }
    @MainActor private func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }
    @MainActor private func appElement(_ label: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
    }
    @MainActor private func capture(_ name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor func testCampaignChapterPickerOpensItsOwnListAndGameBackReturnsThere() {
        let app = launch(["--atlas-screen", "home", "--atlas-campaign-mission", "6"])
        let path = element("atlas-journey", in: app)
        XCTAssertTrue(path.waitForExistence(timeout: 20))
        path.tap()

        let secondChapter = element("atlas-tutorial-chapter-2", in: app)
        XCTAssertTrue(secondChapter.waitForExistence(timeout: 10))
        XCTAssertTrue(element("atlas-tutorial-chapter-1", in: app).label.contains("5 из 5"))
        XCTAssertTrue(element("atlas-tutorial-chapter-2", in: app).label.contains("0 из 10"))
        XCTAssertFalse(element("atlas-tutorial-free-flight", in: app).exists)
        secondChapter.tap()

        XCTAssertTrue(element("atlas-mission-list-title", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(element("atlas-tutorial-start-6", in: app).exists)
        XCTAssertTrue(element("atlas-mission-card-15", in: app).exists)
        XCTAssertFalse(element("atlas-mission-card-16", in: app).exists)
        XCTAssertEqual(app.buttons.matching(identifier: "atlas-tutorial-back").count, 1,
                       "The mission list has one top back control")
        let listBack = element("atlas-tutorial-back", in: app)
        XCTAssertTrue(listBack.label.contains("К созвездиям"))
        listBack.tap()
        XCTAssertTrue(element("atlas-tutorial-chapter-4", in: app).waitForExistence(timeout: 5))

        secondChapter.tap()
        element("atlas-tutorial-start-6", in: app).tap()
        XCTAssertTrue(element("atlas-back", in: app).waitForExistence(timeout: 20))
        element("atlas-back", in: app).tap()
        XCTAssertTrue(element("atlas-mission-list-title", in: app).waitForExistence(timeout: 10),
                      "Leaving a campaign game should return to that chapter's mission list")
        XCTAssertTrue(element("atlas-tutorial-resume-6", in: app).exists,
                       "Returning to the list exposes the saved mission for resumption")
        XCTAssertFalse(element("atlas-tutorial-chapter-2", in: app).exists)
    }

    @MainActor func testSevenAndNineLetterSavedLayoutsUsePhysicalRingOrder() {
        for (count, answer) in [(7, "деревня"), (9, "мороженое")] {
            let app = launch(["--atlas-screen", "game", "--atlas-state", "layout-answer",
                              "--atlas-count", "\(count)", "--atlas-journey"])
            let field = element("atlas-letter-field", in: app)
            XCTAssertTrue(field.waitForExistence(timeout: 40))
            let tiles = AtlasTriangleUITest.tiles(in: app, count: count)
            XCTAssertTrue(tiles.allSatisfy(\.exists))
            let frames = tiles.map(\.frame)
            let centers = frames.map { CGPoint(x: $0.midX, y: $0.midY) }
            let distances = centers.indices.map { index in
                let next = centers[(index + 1) % count]
                return hypot(centers[index].x - next.x, centers[index].y - next.y)
            }
            XCTContext.runActivity(named: "WS005 geometry count=\(count) field=\(field.frame) neighbor=\(distances.min()!) frames=\(frames)") { _ in }
            XCTAssertTrue(frames.allSatisfy { field.frame.contains($0) }, "Letter targets must fit inside the field")
            let chapterTitle = count == 7 ? "Большое небо · 7 букв" : "Дальний свет · 9 букв"
            let title = app.staticTexts[chapterTitle]
            let objective = element("atlas-chapter-objective", in: app)
            XCTAssertTrue(title.waitForExistence(timeout: 5))
            XCTAssertTrue(objective.exists)
            XCTAssertTrue(app.frame.contains(title.frame), "Chapter title must not be clipped")
            XCTAssertTrue(app.frame.contains(objective.frame), "Chapter text must not be clipped")
            XCTAssertGreaterThanOrEqual(distances.min()!, 59)
            let clockwise = tiles.sorted {
                atan2($0.frame.midY - field.frame.midY, $0.frame.midX - field.frame.midX)
                    < atan2($1.frame.midY - field.frame.midY, $1.frame.midX - field.frame.midX)
            }
            XCTAssertEqual(clockwise.map { $0.label.lowercased() }.sorted(), Array(answer).map(String.init).sorted())
            for direction in [clockwise, Array(clockwise.reversed())] {
                let spelling = direction.map { $0.label.lowercased() }
                let rotations = spelling.indices.map { offset in
                    (Array(spelling[offset...]) + Array(spelling[..<offset])).joined()
                }
                XCTAssertFalse(rotations.contains(answer), "Visible \(count)-letter board exposed \(answer)")
            }
            capture("ws074-visible-\(count)-letter-layout", app: app)
            app.terminate()
        }
    }

    @MainActor func testDenseTargetsAcceptEdgeStartAndCollectSevenAndNineLetterWords() throws {
        for (count, answer) in [(7, "деревня"), (9, "мороженое")] {
            let app = launch(["--atlas-screen", "game", "--atlas-state", "layout-answer",
                              "--atlas-count", "\(count)", "--atlas-trace-diagnostic", "--atlas-journey"])
            let field = element("atlas-letter-field", in: app)
            XCTAssertTrue(field.waitForExistence(timeout: 40))
            let tiles = AtlasTriangleUITest.tiles(in: app, count: count)
            XCTAssertTrue(tiles.allSatisfy(\.exists))
            for tile in tiles {
                XCTAssertEqual(tile.frame.width, 59, accuracy: 1)
                XCTAssertEqual(tile.frame.height, 59, accuracy: 1)
            }
            capture("ws005-" + String(count) + "-letter-targets", app: app)

            var used = Set<Int>()
            let ordered = try answer.map { letter -> XCUIElement in
                let match = tiles.enumerated().first { index, tile in
                    !used.contains(index) && tile.label.lowercased() == String(letter)
                }
                let pair = try XCTUnwrap(match, "Missing tile for \(letter)")
                used.insert(pair.offset)
                return pair.element
            }
            let first = ordered[0].frame
            let boardCenter = CGPoint(x: field.frame.midX, y: field.frame.midY)
            let center = CGPoint(x: first.midX, y: first.midY)
            let dx = center.x - boardCenter.x
            let dy = center.y - boardCenter.y
            let length = hypot(dx, dy)
            let edgeStart = CGPoint(x: center.x + dx / length * 24,
                                    y: center.y + dy / length * 24)
            var route = [edgeStart, center]
            for tile in ordered.dropFirst() {
                route.append(boardCenter)
                route.append(CGPoint(x: tile.frame.midX, y: tile.frame.midY))
            }
            try AtlasSimulatorTouchPath.send(route)

            let words = element("atlas-word-list", in: app)
            XCTAssertTrue(words.waitForExistence(timeout: 5))
            XCTAssertTrue(words.label.contains("Найдено 1 из"), String(count) + "-letter edge-start swipe did not collect " + answer + ": " + words.label)
            capture("ws005-" + String(count) + "-letter-word-collected", app: app)
            app.terminate()
        }
    }

    @MainActor func testMissionTwoDoesNotOpenWithClockwiseReadyAnswer() {
        let app = launch(["--atlas-screen", "campaign-mission", "--atlas-campaign-mission", "2", "--atlas-no-save"])
        let field = element("atlas-letter-field", in: app)
        XCTAssertTrue(field.waitForExistence(timeout: 40))
        XCTAssertTrue(app.staticTexts["Первые звёзды · миссия 2"].waitForExistence(timeout: 10))
        let tiles = AtlasTriangleUITest.tiles(in: app)
        XCTAssertTrue(tiles.allSatisfy(\.exists))
        let clockwise = tiles.sorted {
            atan2($0.frame.midY - field.frame.midY, $0.frame.midX - field.frame.midX)
                < atan2($1.frame.midY - field.frame.midY, $1.frame.midX - field.frame.midX)
        }.map { $0.label.lowercased() }
        let answer = Array("арка").map(String.init)
        let exposesAnswer = clockwise.indices.contains { start in
            answer.indices.allSatisfy { offset in
                clockwise[(start + offset) % clockwise.count] == answer[offset]
            }
        }
        XCTAssertFalse(exposesAnswer, "Mission 2 must not open with АРКА readable clockwise")
        capture("ws074-mission-2-physical-clockwise-order", app: app)
    }

    @MainActor private func scrollPageTo(_ target: XCUIElement, in app: XCUIApplication,
                                         file: StaticString = #filePath, line: UInt = #line) {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.81))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.37))
        for _ in 0..<6 where !target.isHittable {
            start.press(forDuration: 0.05, thenDragTo: end)
        }
        XCTAssertTrue(target.isHittable, "Expected a reachable item in the scroll view: \(target)", file: file, line: line)
    }

    @MainActor func testHomeHelpProjectRulesAndSettingsRoutes() {
        let app = launch(["--atlas-screen", "home", "--atlas-no-save"])
        let newGame = element("atlas-new-game", in: app)
        XCTAssertTrue(newGame.waitForExistence(timeout: 40))
        XCTAssertFalse(element("atlas-continue", in: app).exists)
        XCTAssertFalse(app.staticTexts["WORD STAR"].exists)
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label IN %@", ["А", "С", "Л"])).firstMatch.exists)
        XCTAssertFalse(element("atlas-rules", in: app).exists)
        XCTAssertFalse(element("atlas-stats", in: app).exists)
        capture("atlas-home", app: app)

        XCTAssertEqual(app.tabBars.buttons.allElementsBoundByIndex.map(\.label), ["Игра", "Мои слова", "Справка"])
        app.tabBars.buttons["Справка"].tap()
        XCTAssertTrue(app.navigationBars.staticTexts["Справка"].waitForExistence(timeout: 5))
        let helpRules = element("atlas-help-rules", in: app)
        XCTAssertTrue(helpRules.waitForExistence(timeout: 5))
        XCTAssertTrue(element("atlas-help-project", in: app).exists)
        capture("atlas-help", app: app)

        helpRules.tap()
        let close = element("atlas-rules-close", in: app)
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        capture("atlas-rules", app: app)
        close.tap()
        XCTAssertTrue(helpRules.waitForExistence(timeout: 5))
        element("atlas-help-project", in: app).tap()
        XCTAssertTrue(app.navigationBars.staticTexts["О проекте"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "А. П. Евгеньева")).firstMatch.exists)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "В. И. Даль")).firstMatch.exists)
        capture("atlas-project", app: app)

        app.tabBars.buttons["Игра"].tap()
        element("atlas-settings", in: app).tap()
        XCTAssertTrue(app.staticTexts["Толковый словарь"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["С. И. Ожегов"].exists)
    }

    @MainActor func testHomeContinueOpensExistingSavedParty() {
        let app = launch(["--atlas-screen", "home", "--atlas-state", "progress"])
        let resume = element("atlas-continue", in: app)
        XCTAssertTrue(resume.waitForExistence(timeout: 40))
        XCTAssertTrue(resume.label.contains("Найдено 1 из 4"), resume.label)
        XCTAssertTrue(element("atlas-new-game", in: app).exists)
        capture("atlas-home-saved", app: app)
        resume.tap()
        XCTAssertTrue(element("atlas-letter-0", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(element("atlas-word-list", in: app).label.contains("Найдено 1 из 4"))
    }

    @MainActor func testHomeAndHelpStayReachableWithLargeText() {
        let app = launch(["--atlas-screen", "home", "--atlas-no-save", "--atlas-large-text"])
        XCTAssertTrue(element("atlas-journey", in: app).waitForExistence(timeout: 40))
        scrollPageTo(element("atlas-journey", in: app), in: app)
        let newGame = element("atlas-new-game", in: app)
        let tabBar = app.tabBars.firstMatch
        let swipeStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.81))
        let swipeEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.37))
        for _ in 0..<8 where newGame.frame.maxY > tabBar.frame.minY {
            swipeStart.press(forDuration: 0.05, thenDragTo: swipeEnd)
        }
        XCTAssertLessThanOrEqual(newGame.frame.maxY, tabBar.frame.minY,
                                 "The last home action must scroll fully above the tab bar")
        XCTAssertTrue(newGame.isHittable)
        capture("atlas-home-large-type", app: app)
        app.tabBars.buttons["Справка"].tap()
        XCTAssertTrue(element("atlas-help-rules", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(element("atlas-help-project", in: app).isHittable)
        capture("atlas-help-large-type", app: app)
    }

    @MainActor func testHomeJourneyOpensCampaignAndFirstMission() {
        let app = launch(["--atlas-screen", "home"])
        let training = element("atlas-journey", in: app)
        XCTAssertTrue(training.waitForExistence(timeout: 40))
        XCTAssertTrue(training.label.contains("Путь созвездий"))
        XCTAssertTrue(training.label.contains("35 миссий"))
        training.tap()
        XCTAssertTrue(element("atlas-campaign-title", in: app).waitForExistence(timeout: 5))
        element("atlas-tutorial-chapter-1", in: app).tap()
        element("atlas-tutorial-start-1", in: app).tap()
        XCTAssertTrue(element("atlas-letter-0", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "С → О → Н")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(element("atlas-tutorial-start-1", in: app).exists)
        AtlasTriangleUITest.assertLayout(in: app)
        for tile in AtlasTriangleUITest.tiles(in: app) { XCTAssertEqual(tile.value as? String, "Подсказка") }
        capture("atlas-campaign-first-triangle", app: app)
    }

    @MainActor func testFreshInstallStartsOnFirstBoardWithSkipAndWordHint() {
        let app = launch(["--atlas-screen", "home", "--atlas-first-launch", "--atlas-no-save"])
        let firstLetter = element("atlas-letter-0", in: app)
        XCTAssertTrue(firstLetter.waitForExistence(timeout: 40))
        XCTAssertEqual(Set(AtlasTriangleUITest.tiles(in: app).map { $0.label.uppercased() }), ["С", "О", "Н"])
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "С → О → Н")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(element("atlas-skip-tutorial", in: app).exists)
        XCTAssertFalse(app.staticTexts["Путь созвездий"].exists)
    }

    @MainActor func testCampaignSurrenderRevealsWordsWithoutOpeningNextMission() {
        let app = launch(["--atlas-screen", "home"])
        let campaign = element("atlas-journey", in: app)
        XCTAssertTrue(campaign.waitForExistence(timeout: 40))
        campaign.tap()
        element("atlas-tutorial-chapter-1", in: app).tap()
        element("atlas-tutorial-start-1", in: app).tap()
        let wordList = element("atlas-word-list", in: app)
        XCTAssertTrue(wordList.waitForExistence(timeout: 10))
        wordList.tap()
        XCTAssertFalse(app.staticTexts["сон"].exists)
        element("atlas-word-list-close", in: app).tap()
        element("atlas-game-menu", in: app).tap()
        app.buttons["Открыть все слова"].tap()
        app.alerts.buttons["Сдаюсь"].tap()
        XCTAssertTrue(app.staticTexts["сон"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Основное"].firstMatch.exists)
        element("atlas-word-list-close", in: app).tap()
        XCTAssertFalse(element("atlas-tutorial-next", in: app).exists)
        element("atlas-surrendered-campaign-map", in: app).tap()
        XCTAssertTrue(element("atlas-campaign-title", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(element("atlas-tutorial-resume-1", in: app).exists)
        XCTAssertFalse(element("atlas-tutorial-start-2", in: app).exists)
    }

    @MainActor func testOpeningAllWordsAfterGoalKeepsTheCampaignCredit() throws {
        let app = launch(["--atlas-screen", "home", "--atlas-first-launch", "--atlas-no-save"])
        let tile = element("atlas-letter-0", in: app)
        XCTAssertTrue(tile.waitForExistence(timeout: 40))
        try AtlasTriangleUITest.trace("сон", in: app)
        try AtlasTriangleUITest.trace("нос", in: app)
        let finish = element("atlas-tutorial-finish", in: app)
        XCTAssertTrue(finish.waitForExistence(timeout: 10))
        element("atlas-campaign-open-words", in: app).tap()
        app.alerts.buttons["Открыть и зачесть миссию"].tap()
        let closeList = element("atlas-word-list-close", in: app)
        XCTAssertTrue(closeList.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Партия завершена. Все ответы раскрыты."].exists)
        closeList.tap()
        XCTAssertTrue(app.staticTexts["Миссия зачтена. Ответы раскрыты."].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Первые звёзды · миссия 2"].exists)
        element("atlas-tutorial-next", in: app).tap()
        XCTAssertTrue(app.staticTexts["Первые звёзды · миссия 2"].waitForExistence(timeout: 10))
    }

    @MainActor func testFirstMissionTriangleKeepsProgressAndHintAfterResume() throws {
        let app = launch(["--atlas-screen", "home", "--atlas-first-launch", "--atlas-no-save", "--atlas-trace-diagnostic"])
        let first = element("atlas-letter-0", in: app)
        XCTAssertTrue(first.waitForExistence(timeout: 40))
        XCTAssertEqual(Set(AtlasTriangleUITest.tiles(in: app).map { $0.label.uppercased() }), ["С", "О", "Н"])
        AtlasTriangleUITest.assertLayout(in: app)
        XCTAssertEqual(first.value as? String, "Подсказка")

        let words = element("atlas-word-list", in: app)
        let score = element("atlas-score", in: app)
        let hint = element("atlas-tutorial-objective", in: app)
        let field = element("atlas-letter-field", in: app)
        XCTAssertLessThanOrEqual(field.frame.minY - hint.frame.maxY, 160,
                                 "The first-move hint should sit beside the letter board")

        try AtlasTriangleUITest.trace("со", in: app)
        XCTAssertTrue(words.label.contains("Найдено 0 из"), "СО must not score before СОН")
        XCTAssertEqual(score.label, "Очки: 0")
        XCTAssertEqual(first.value as? String, "Подсказка")

        try AtlasTriangleUITest.trace("сон", in: app)
        XCTAssertTrue(words.label.contains("Найдено 1 из"))
        XCTAssertEqual(score.label, "Очки: 5")
        XCTAssertTrue(hint.label.contains("Теперь собери другое слово"))
        XCTAssertFalse(app.buttons["Завершить миссию"].exists)
        XCTAssertFalse(app.staticTexts["Миссия пройдена"].exists)

        element("atlas-back", in: app).tap()
        let campaignTitle = element("atlas-campaign-title", in: app)
        XCTAssertTrue(campaignTitle.waitForExistence(timeout: 5),
                      "Back from the automatic first mission opens the campaign map")
        XCTAssertFalse(element("atlas-journey", in: app).exists,
                        "The campaign map is already open; Back must not route through home")
        element("atlas-tutorial-chapter-1", in: app).tap()
        let resume = element("atlas-tutorial-resume-1", in: app)
        XCTAssertTrue(resume.waitForExistence(timeout: 5))
        resume.tap()
        AtlasTriangleUITest.assertLayout(in: app)
        XCTAssertTrue(words.label.contains("Найдено 1 из"))
        XCTAssertEqual(score.label, "Очки: 5")
        for tile in AtlasTriangleUITest.tiles(in: app) { XCTAssertNotEqual(tile.value as? String, "Подсказка") }
        capture("atlas-first-triangle-resumed-no-hint", app: app)

        try AtlasTriangleUITest.trace("нос", in: app)
        let continueAfterGoal = element("atlas-tutorial-continue", in: app)
        XCTAssertTrue(continueAfterGoal.waitForExistence(timeout: 5),
                      "The second word reaches the goal and offers continuing on this board")
        continueAfterGoal.tap()
        XCTAssertTrue(words.label.contains("Найдено 2 из"))
        XCTAssertEqual(score.label, "Очки: 10")
        for tile in AtlasTriangleUITest.tiles(in: app) { XCTAssertNotEqual(tile.value as? String, "Подсказка") }
        XCTAssertFalse(continueAfterGoal.exists, "Continuing dismisses the goal dialog without advancing the mission")
    }

    @MainActor func testSkipReturnsToMenuAndKeepsOrdinarySaveAvailable() {
        let app = launch(["--atlas-screen", "home"])
        element("atlas-journey", in: app).tap()
        element("atlas-tutorial-start-1", in: app).tap()
        let skip = element("atlas-skip-tutorial", in: app)
        XCTAssertTrue(skip.waitForExistence(timeout: 5))
        skip.tap()
        XCTAssertTrue(element("atlas-new-game", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(element("atlas-journey", in: app).exists)
        let ordinarySave = element("atlas-continue", in: app)
        XCTAssertTrue(ordinarySave.exists, "Skipping training must keep the ordinary saved game")
        XCTAssertFalse(element("atlas-journey", in: app).label.contains("Продолжить"))
        ordinarySave.tap()
        XCTAssertTrue(element("atlas-letter-0", in: app).waitForExistence(timeout: 40))
    }

    @MainActor func testTutorialGoalCanContinueThenFinishIntoNextMissionWithoutMap() {
        let app = launch(["--atlas-state", "tutorial-first-goal", "--atlas-screen", "tutorial-first-goal"])
        let finish = app.buttons["Завершить миссию"]
        let continueButton = element("atlas-tutorial-continue", in: app)
        XCTAssertTrue(finish.waitForExistence(timeout: 40))
        XCTAssertTrue(continueButton.exists)
        continueButton.tap()
        let wordList = element("atlas-word-list", in: app)
        XCTAssertTrue(wordList.waitForExistence(timeout: 5))
        XCTAssertTrue(wordList.label.contains("Найдено 2 из 3"))
        XCTAssertEqual(element("atlas-score", in: app).label, "Очки: 10")
        XCTAssertFalse(app.staticTexts["Первые звёзды · миссия 2"].exists)
        let finishLater = element("atlas-finish-tutorial-stage", in: app)
        XCTAssertTrue(finishLater.waitForExistence(timeout: 5))
        finishLater.tap()
        XCTAssertTrue(element("atlas-letter-0", in: app).waitForExistence(timeout: 40))
        XCTAssertTrue(app.staticTexts["Первые звёзды · миссия 2"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Первые звёзды"].exists)
        element("atlas-back", in: app).tap()
        XCTAssertTrue(element("atlas-journey", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(element("atlas-journey", in: app).label.contains("Продолжить"))
    }

    @MainActor func testFiveLetterIntroShowsDistinctGoalAndWaitsForNextTap() {
        let app = launch(["--atlas-state", "guided-five-full", "--atlas-screen", "guided-five-full"])
        let objective = element("atlas-guided-five-objective", in: app)
        XCTAssertTrue(objective.waitForExistence(timeout: 40))
        XCTAssertTrue(objective.label.contains("15"))
        XCTAssertTrue(objective.label.contains("3 букв"))
        let next = app.buttons["Дальше"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        next.tap()
        XCTAssertTrue(element("atlas-tutorial-back", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(element("atlas-tutorial-chapter-1", in: app).exists)
        XCTAssertFalse(element("atlas-tutorial-free-flight", in: app).exists)
    }

    @MainActor func testCompletedTutorialReturnsToHomeWithoutDuplicatingMapAndReopens() {
        let app = launch(["--atlas-state", "guided-five-full", "--atlas-screen", "guided-five-full"])
        XCTAssertTrue(app.buttons["Дальше"].waitForExistence(timeout: 40))
        app.buttons["Дальше"].tap()
        let tutorialBack = element("atlas-tutorial-back", in: app)
        XCTAssertTrue(tutorialBack.waitForExistence(timeout: 5), "Victory should return to the existing tutorial map")
        tutorialBack.tap()

        let journeyEntry = element("atlas-journey", in: app)
        XCTAssertTrue(journeyEntry.waitForExistence(timeout: 5), "One Back from the map should reach the home screen")
        journeyEntry.tap()
        XCTAssertTrue(tutorialBack.waitForExistence(timeout: 5))
        XCTAssertTrue(element("atlas-tutorial-chapter-4", in: app).exists)
        XCTAssertFalse(element("atlas-tutorial-free-flight", in: app).exists)
    }

    @MainActor func testFreeFlightReturnUsesExistingTutorialMap() {
        let app = launch(["--atlas-state", "free-three-won", "--atlas-screen", "free-three-won"])
        let mapAction = app.buttons["К карте первых звёзд"]
        XCTAssertTrue(mapAction.waitForExistence(timeout: 40))
        mapAction.tap()
        let tutorialBack = element("atlas-tutorial-back", in: app)
        XCTAssertTrue(tutorialBack.waitForExistence(timeout: 5))
        tutorialBack.tap()
        XCTAssertTrue(element("atlas-journey", in: app).waitForExistence(timeout: 5),
                       "The free-flight return should leave exactly one map before home")
    }

    @MainActor func testJourneyTerminalStateHidesModesAndKeepsThemWhileWordsRemain() {
        let completed = launch(["--atlas-state", "journey-full", "--atlas-count", "3"])
        XCTAssertTrue(element("atlas-all-words-found", in: completed).waitForExistence(timeout: 40))
        XCTAssertFalse(element("atlas-explorer", in: completed).exists)
        XCTAssertFalse(element("atlas-challenge", in: completed).exists)
        XCTAssertFalse(appElement("Исследовать дальше", in: completed).exists)
        XCTAssertFalse(element("atlas-play-remaining", in: completed).exists)
        let terminalList = element("atlas-terminal-word-list", in: completed)
        XCTAssertTrue(terminalList.exists)
        terminalList.tap()
        let foundWord = completed.staticTexts["кот"].firstMatch
        XCTAssertTrue(foundWord.waitForExistence(timeout: 5))
        foundWord.tap()
        XCTAssertTrue(completed.staticTexts["СТАТЬЯ СЛОВАРЯ"].waitForExistence(timeout: 5))
        element("atlas-definition-close", in: completed).tap()
        XCTAssertTrue(element("atlas-word-list-close", in: completed).waitForExistence(timeout: 5))
        element("atlas-word-list-close", in: completed).tap()
        XCTAssertTrue(element("atlas-next-chapter", in: completed).exists)
        XCTAssertTrue(element("atlas-journey-map", in: completed).exists)
        element("atlas-next-chapter", in: completed).tap()
        XCTAssertTrue(completed.buttons["Отмена"].waitForExistence(timeout: 3))
        completed.buttons["Отмена"].tap()
        completed.terminate()

        let partial = launch(["--atlas-state", "journey-partial", "--atlas-count", "3"])
        XCTAssertTrue(element("atlas-remaining-words", in: partial).waitForExistence(timeout: 40))
        XCTAssertTrue(element("atlas-remaining-words", in: partial).label.contains("1"))
        let play = element("atlas-play-remaining", in: partial)
        XCTAssertTrue(play.exists)
        XCTAssertTrue(play.label.contains("1"))
        XCTAssertFalse(element("atlas-explorer", in: partial).exists)
        XCTAssertFalse(element("atlas-challenge", in: partial).exists)
        play.tap()
        XCTAssertTrue(element("atlas-letter-0", in: partial).waitForExistence(timeout: 3))
        XCTAssertFalse(element("atlas-play-remaining", in: partial).exists)
    }

    @MainActor func testLegacyChapterShowsItsActualGoalAndRemainingWords() {
        let app = launch(["--atlas-state", "journey-ready", "--atlas-count", "3"])
        let objective = element("atlas-chapter-objective", in: app)
        XCTAssertTrue(objective.waitForExistence(timeout: 40))
        XCTAssertTrue(objective.label.contains("не меньше 3 разных слов"))
        let progress = element("atlas-chapter-progress", in: app)
        XCTAssertTrue(progress.exists)
        XCTAssertTrue(progress.label.contains("2"))
        XCTAssertTrue(progress.label.contains("ещё нет"))
        XCTAssertTrue(element("atlas-chapter-remaining", in: app).label.contains("2"))
    }

    @MainActor func testSurrenderedJourneyOffersOnlyMapAndNextChapter() {
        let app = launch(["--atlas-state", "journey-surrendered", "--atlas-count", "3"])
        XCTAssertTrue(element("atlas-surrendered-remaining", in: app).waitForExistence(timeout: 40))
        XCTAssertTrue(element("atlas-surrendered-remaining", in: app).label.contains("3"))
        XCTAssertFalse(element("atlas-all-words-found", in: app).exists)
        XCTAssertFalse(element("atlas-explorer", in: app).exists)
        XCTAssertFalse(element("atlas-challenge", in: app).exists)
        XCTAssertFalse(element("atlas-next-chapter", in: app).exists)
        XCTAssertTrue(element("atlas-journey-map", in: app).exists)
        element("atlas-journey-map", in: app).tap()
        XCTAssertTrue(app.staticTexts["Путь созвездий"].waitForExistence(timeout: 5))
        XCTAssertTrue(element("atlas-journey-title-3", in: app).exists)
        XCTAssertTrue(element("atlas-journey-locked-5", in: app).exists)
    }

    @MainActor func testSurrenderedFreeGameHasNoContinueAndKeepsWordArticlesAccessible() {
        let app = launch(["--atlas-state", "surrendered"])
        XCTAssertTrue(element("atlas-surrendered-remaining", in: app).waitForExistence(timeout: 40))
        XCTAssertFalse(element("atlas-play-remaining", in: app).exists)
        XCTAssertFalse(element("atlas-all-words-found", in: app).exists)
        XCTAssertTrue(element("atlas-terminal-word-list", in: app).exists)
        XCTAssertTrue(element("atlas-next-game", in: app).exists)
        element("atlas-terminal-word-list", in: app).tap()
        XCTAssertTrue(app.staticTexts["Партия завершена. Все ответы раскрыты."].waitForExistence(timeout: 5))
        let foundWord = app.staticTexts["берёза"].firstMatch
        XCTAssertTrue(foundWord.waitForExistence(timeout: 5))
        foundWord.tap()
        XCTAssertTrue(app.staticTexts["СТАТЬЯ СЛОВАРЯ"].waitForExistence(timeout: 5))
    }

    @MainActor func testBoardSwipeListAndRestart() {
        let app = launch(["--atlas-state", "progress"])
        let first = element("atlas-letter-0", in: app)
        XCTAssertTrue(first.waitForExistence(timeout: 40))
        let second = element("atlas-letter-3", in: app)
        let words = element("atlas-word-list", in: app)
        let score = element("atlas-score", in: app)
        XCTAssertTrue(words.label.contains("Найдено 1 из 4"))
        capture("atlas-game", app: app)
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: second.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)),
                   withVelocity: .slow, thenHoldForDuration: 0.1)
        expectation(for: NSPredicate(format: "label CONTAINS %@", "Найдено 2 из 4"), evaluatedWith: words)
        waitForExpectations(timeout: 5)
        XCTAssertEqual(score.label, "Очки: 10")
        element("atlas-restart", in: app).tap()
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 3))
        capture("atlas-restart-confirmation", app: app)
        app.alerts.buttons["Отмена"].tap()
        XCTAssertEqual(score.label, "Очки: 10")
        XCTAssertTrue(words.label.contains("Найдено 2 из 4"))
        words.tap()
        let closeList = element("atlas-word-list-close", in: app)
        XCTAssertTrue(closeList.waitForExistence(timeout: 5))
        capture("atlas-word-list", app: app)
        XCTAssertTrue(app.staticTexts["до"].firstMatch.exists)
        let found = app.staticTexts["дуб"].firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: 5))
        found.tap()
        XCTAssertTrue(app.staticTexts["СТАТЬЯ СЛОВАРЯ"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["ДУБ"].firstMatch.exists)
        capture("atlas-definition", app: app)
        element("atlas-definition-close", in: app).tap()
        closeList.tap()
        element("atlas-restart", in: app).tap()
        app.alerts.buttons["Начать заново"].tap()
        expectation(for: NSPredicate(format: "label == %@", "Очки: 0"), evaluatedWith: score)
        waitForExpectations(timeout: 20)
        XCTAssertTrue(words.label.contains("Найдено 0 из"))
    }

    @MainActor func testVictoryOffersSingleContinueAction() {
        let app = launch(["--atlas-state", "victory"])
        let play = element("atlas-play-remaining", in: app)
        XCTAssertTrue(play.waitForExistence(timeout: 40))
        capture("atlas-victory", app: app)
        XCTAssertFalse(element("atlas-letter-0", in: app).isHittable)
        XCTAssertTrue(play.label.contains("7"))
        XCTAssertFalse(element("atlas-explorer", in: app).exists)
        XCTAssertFalse(element("atlas-challenge", in: app).exists)
        play.tap()
        XCTAssertTrue(element("atlas-letter-0", in: app).isHittable)
        XCTAssertFalse(element("atlas-play-remaining", in: app).exists)
    }

    @MainActor func testScalableBoardsAndLargeType() {
        for count in [3, 5, 6, 7, 8, 9] {
            let app = launch(["--atlas-count", String(count)])
            XCTAssertTrue(element("atlas-letter-\(count - 1)", in: app).waitForExistence(timeout: 40))
            capture("atlas-N\(count)", app: app)
            app.terminate()
        }
        let app = launch(["--atlas-count", "9", "--atlas-large-text"])
        XCTAssertTrue(element("atlas-restart", in: app).waitForExistence(timeout: 40))
        capture("atlas-large-type", app: app)
        // The scrollable content must expose the complete board even at accessibility sizes.
        var reached = Set<Int>()
        for _ in 0..<6 {
            for index in 0..<9 where element("atlas-letter-\(index)", in: app).isHittable { reached.insert(index) }
            if reached.count == 9 { break }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.72))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.43)))
        }
        XCTAssertEqual(reached.count, 9, "Every letter must be reachable after real scrolling")
    }

    @MainActor func testLongInputAndLandscape() {
        let app = launch(["--atlas-long-word"])
        let input = element("atlas-input", in: app)
        XCTAssertTrue(input.waitForExistence(timeout: 40))
        capture("atlas-long-word", app: app)
        input.swipeLeft()
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(element("atlas-restart", in: app).waitForExistence(timeout: 5))
        capture("atlas-landscape", app: app)
        XCUIDevice.shared.orientation = .portrait
    }

    @MainActor func testHomeTabsReturnResumeAndArticle() {
        let app = launch(["--atlas-screen", "home", "--atlas-seed-found-word"])
        XCTAssertTrue(element("atlas-journey", in: app).waitForExistence(timeout: 40))
        capture("atlas-home-tabs", app: app)

        let wordsTab = app.tabBars.buttons["Мои слова"]
        XCTAssertTrue(wordsTab.waitForExistence(timeout: 5))
        wordsTab.tap()
        XCTAssertTrue(app.navigationBars.staticTexts["Мои слова"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Игры по уровням"].exists)
        XCTAssertTrue(app.staticTexts["Путь созвездий"].exists)
        element("atlas-found-words", in: app).tap()
        XCTAssertTrue(app.navigationBars.staticTexts["Слова"].waitForExistence(timeout: 5))
        let searchField = app.searchFields.firstMatch
        XCTAssertTrue(searchField.waitForExistence(timeout: 5))
        searchField.tap()
        searchField.typeText("дуб")
        let dubEntry = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "дуб")).firstMatch
        XCTAssertTrue(dubEntry.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "сосна")).firstMatch.exists)
        dubEntry.tap()
        XCTAssertTrue(app.staticTexts["СТАТЬЯ СЛОВАРЯ"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["ДУБ"].firstMatch.exists)
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 5))
        let returnToCollection = app.navigationBars.buttons.firstMatch
        XCTAssertTrue(returnToCollection.waitForExistence(timeout: 5))
        XCTAssertTrue(returnToCollection.isHittable)
        capture("atlas-reading", app: app)
        returnToCollection.tap()
        XCTAssertTrue(dubEntry.waitForExistence(timeout: 5))
        XCTAssertEqual(searchField.value as? String, "дуб")
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "сосна")).firstMatch.exists)
        capture("atlas-words-filter-preserved", app: app)

        // The list and query survive closing the dictionary article. Dismiss search first,
        // then follow the navigation link back to the combined My Words/progress screen.
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars.staticTexts["Слова"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars.staticTexts["Мои слова"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Путь созвездий"].exists)
        XCTAssertFalse(app.tabBars.buttons["Прогресс"].exists)
        XCTAssertFalse(app.tabBars.buttons["Слова"].exists)
        app.tabBars.buttons["Игра"].tap()

        let resume = element("atlas-continue", in: app)
        XCTAssertTrue(resume.waitForExistence(timeout: 5))
        resume.tap()
        XCTAssertTrue(element("atlas-letter-0", in: app).waitForExistence(timeout: 5))
        capture("atlas-resumed-game", app: app)
        element("atlas-back", in: app).tap()
        XCTAssertTrue(element("atlas-continue", in: app).waitForExistence(timeout: 5))
    }

    @MainActor func testJourneyMapInitiallyOpensOnlyFirstChapter() {
        let app = launch(["--atlas-screen", "home"])
        element("atlas-journey", in: app).tap()
        element("atlas-legacy-journey", in: app).tap()
        let chapter3 = element("atlas-journey-start-3", in: app)
        let chapter5 = element("atlas-journey-locked-5", in: app)
        let chapter7 = element("atlas-journey-locked-7", in: app)
        let chapter9 = element("atlas-journey-locked-9", in: app)
        XCTAssertTrue(chapter3.waitForExistence(timeout: 5))
        XCTAssertTrue(chapter3.isEnabled)
        XCTAssertTrue(chapter5.exists)
        XCTAssertTrue(chapter7.exists)
        XCTAssertTrue(chapter9.exists)
        capture("atlas-journey-map", app: app)
    }

    @MainActor func testRiddleArticleClosesWithoutSkippingTheStandardGoal() throws {
        let app = launch(["--atlas-screen", "campaign-mission", "--atlas-campaign-mission", "4", "--atlas-no-save"])
        XCTAssertTrue(element("atlas-letter-0", in: app).waitForExistence(timeout: 40))
        try AtlasTriangleUITest.trace("ров", in: app)
        XCTAssertTrue(element("atlas-tutorial-objective", in: app).label.contains("загадка решена"))
        XCTAssertFalse(element("atlas-tutorial-finish", in: app).exists)
        element("atlas-word-list", in: app).tap()
        app.staticTexts["ров"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["СТАТЬЯ СЛОВАРЯ"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["РОВ"].firstMatch.exists)
        element("atlas-definition-close", in: app).tap()
        element("atlas-word-list-close", in: app).tap()
        XCTAssertFalse(element("atlas-tutorial-next", in: app).exists)
        XCTAssertTrue(app.staticTexts["Первые звёзды · миссия 4"].exists)
        for word in ["вор", "во", "ор"] { try AtlasTriangleUITest.trace(word, in: app) }
        let finish = element("atlas-tutorial-finish", in: app)
        XCTAssertTrue(finish.waitForExistence(timeout: 10))
        finish.tap()
        XCTAssertTrue(app.staticTexts["Первые звёзды · миссия 5"].waitForExistence(timeout: 10))
    }

    @MainActor private func assertCircularSwipeCannotAnswer(_ answer: String, count: Int,
                                                          in app: XCUIApplication) throws {
        let tiles = AtlasTriangleUITest.tiles(in: app, count: count)
        let field = element("atlas-letter-field", in: app).frame
        let clockwise = tiles.sorted {
            atan2($0.frame.midY - field.midY, $0.frame.midX - field.midX)
                < atan2($1.frame.midY - field.midY, $1.frame.midX - field.midX)
        }
        for direction in [clockwise, Array(clockwise.reversed())] {
            let spelling = direction.map { $0.label.lowercased() }
            let rotations = spelling.indices.map { offset in
                (Array(spelling[offset...]) + Array(spelling[..<offset])).joined()
            }
            XCTAssertFalse(rotations.contains(answer))
            let start = spelling.firstIndex { $0 == String(answer.first!) } ?? 0
            let ordered = Array(direction[start...]) + Array(direction[..<start])
            try AtlasTriangleUITest.trace(ordered)
            XCTAssertTrue(element("atlas-tutorial-objective", in: app).label.contains("загадка не решена"))
            XCTAssertFalse(element("atlas-tutorial-finish", in: app).exists)
        }
    }

    @MainActor func testFiveLetterRiddleAloneDoesNotFinishAndContinueKeepsTheBoard() throws {
        let app = launch(["--atlas-screen", "campaign-mission", "--atlas-campaign-mission", "6", "--atlas-no-save"])
        XCTAssertTrue(element("atlas-letter-0", in: app).waitForExistence(timeout: 40))
        try assertCircularSwipeCannotAnswer("перец", count: 5, in: app)
        let tiles = AtlasTriangleUITest.tiles(in: app, count: 5)
        let layout = tiles.map(\.label)
        try AtlasTriangleUITest.trace("перец", count: 5, in: app)
        let objective = element("atlas-tutorial-objective", in: app)
        XCTAssertTrue(objective.label.contains("загадка решена"))
        XCTAssertFalse(element("atlas-tutorial-finish", in: app).exists)
        XCTAssertFalse(element("atlas-tutorial-next", in: app).exists)
        capture("atlas-five-letter-riddle-only", app: app)
        for word in ["ре", "цеп", "цеце", "репер"] {
            try AtlasTriangleUITest.trace(word, count: 5, in: app)
        }
        let play = element("atlas-tutorial-continue", in: app)
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        play.tap()
        XCTAssertEqual(tiles.map(\.label), layout)
        XCTAssertTrue(app.staticTexts["Миссия 6 · 5 букв"].exists)
        XCTAssertFalse(app.staticTexts["Миссия 7 · 5 букв"].exists)
        try AtlasTriangleUITest.trace("ер", count: 5, in: app)
        XCTAssertTrue(element("atlas-word-list", in: app).label.contains("Найдено 6 из"))
        let finish = element("atlas-finish-tutorial-stage", in: app)
        XCTAssertTrue(finish.waitForExistence(timeout: 5))
        finish.tap()
        XCTAssertTrue(app.staticTexts["Миссия 7 · 5 букв"].waitForExistence(timeout: 10))
    }

    @MainActor func testNineLetterStandardGoalDoesNotFinishWithoutItsRiddle() throws {
        let app = launch(["--atlas-screen", "campaign-mission", "--atlas-campaign-mission", "28", "--atlas-no-save"])
        XCTAssertTrue(element("atlas-letter-0", in: app).waitForExistence(timeout: 40))
        try assertCircularSwipeCannotAnswer("удивление", count: 9, in: app)
        let list = element("atlas-word-list", in: app)
        let startCount = try XCTUnwrap(list.label.split(separator: " ").dropFirst(3).first.flatMap { Int($0) })
        for (index, word) in ["вид", "дед", "лев", "лед", "вне", "две", "ведение", "деление", "удлинение"].enumerated() {
            try AtlasTriangleUITest.trace(word, count: 9, in: app)
            XCTAssertTrue(list.label.contains("Найдено \(startCount + index + 1) из"),
                          "Swipe did not add \(word): \(list.label)")
        }
        let objective = element("atlas-tutorial-objective", in: app)
        XCTAssertTrue(objective.label.contains("Слова: 9/9"), objective.label)
        XCTAssertTrue(objective.label.contains("/75 ★"))
        XCTAssertTrue(objective.label.contains("загадка не решена"))
        XCTAssertFalse(element("atlas-tutorial-finish", in: app).exists)
        XCTAssertFalse(element("atlas-tutorial-next", in: app).exists)
        capture("atlas-nine-letter-standard-goal-without-riddle", app: app)
        try AtlasTriangleUITest.trace("удивление", count: 9, in: app)
        let finish = element("atlas-tutorial-finish", in: app)
        XCTAssertTrue(finish.waitForExistence(timeout: 10))
        finish.tap()
        XCTAssertTrue(app.staticTexts["Миссия 29 · 9 букв"].waitForExistence(timeout: 10))
    }

    @MainActor func testSeedWordBonusMarker() {
        let app = launch(["--atlas-state", "seed-bonus"])
        let first = element("atlas-letter-0", in: app)
        let second = element("atlas-letter-1", in: app)
        XCTAssertTrue(first.waitForExistence(timeout: 40))
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: second.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))

        let status = element("atlas-seed-word-status", in: app)
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        XCTAssertEqual(status.label, "Исходное слово · +10 ★")
        XCTAssertFalse(element("atlas-seed-word-message", in: app).exists)
        let seedConstellation = element("atlas-constellation-ко", in: app)
        XCTAssertTrue(seedConstellation.waitForExistence(timeout: 5))
        XCTAssertTrue(seedConstellation.label.contains("Исходное слово найдено"))
        XCTAssertTrue(seedConstellation.isHittable)
        XCTAssertTrue(element("atlas-score", in: app).label.contains("15"))
        capture("atlas-seed-word-bonus-marker", app: app)
    }

    @MainActor func testConstellationTriplesAndDefinitionRoute() {
        let app = launch(["--atlas-state", "constellation", "--atlas-large-text"])
        XCTAssertTrue(element("atlas-letter-0", in: app).waitForExistence(timeout: 40))
        let fourth = element("atlas-constellation-кедр", in: app)
        scrollPageTo(fourth, in: app)
        let dub = element("atlas-constellation-дуб", in: app)
        scrollPageTo(dub, in: app)
        XCTAssertTrue(element("atlas-constellation-осина", in: app).exists)
        XCTAssertTrue(element("atlas-constellation-клён", in: app).exists)
        capture("atlas-constellations-four-large-type", app: app)
        dub.tap()
        XCTAssertTrue(app.staticTexts["СТАТЬЯ СЛОВАРЯ"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["ДУБ"].firstMatch.exists)
    }

    @MainActor func testJourneyMapResumeAndNewConstellationBirth() {
        let app = launch(["--atlas-state", "journey-birth", "--atlas-count", "3", "--atlas-screen", "home"])
        let continueButton = element("atlas-continue", in: app)
        XCTAssertTrue(continueButton.waitForExistence(timeout: 40))

        element("atlas-journey", in: app).tap()
        element("atlas-legacy-journey", in: app).tap()
        let resume = element("atlas-journey-resume-3", in: app)
        XCTAssertTrue(resume.waitForExistence(timeout: 5))
        capture("atlas-map-resume-chapter-3", app: app)
        resume.tap()

        let wordList = element("atlas-word-list", in: app)
        XCTAssertTrue(wordList.waitForExistence(timeout: 5))
        XCTAssertTrue(wordList.label.contains("Найдено 1 из 4"))
        XCTAssertFalse(app.staticTexts["Собираем звёзды…"].exists)
    }

    @MainActor func testWS023iPhone16FirstConstellationRowAndArticle() {
        let app = launch(["--atlas-state", "ui-five-traces"])
        let first = element("atlas-constellation-сон", in: app)
        let second = element("atlas-constellation-нос", in: app)
        let third = element("atlas-constellation-сосна", in: app)
        XCTAssertTrue(first.waitForExistence(timeout: 40))
        XCTAssertTrue(second.exists && second.isHittable)
        XCTAssertTrue(third.exists && third.isHittable)
        capture("ws023-iphone16-first-row", app: app)
        third.tap()
        XCTAssertTrue(app.staticTexts["СТАТЬЯ СЛОВАРЯ"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["СОСНА"].firstMatch.exists)
        capture("ws023-iphone16-article", app: app)
    }

    @MainActor func testWS023SE3AXScrollAndArticle() {
        let app = launch(["--atlas-state", "ui-five-traces", "--atlas-large-text"])
        XCTAssertTrue(element("atlas-input", in: app).waitForExistence(timeout: 40))
        let constellation = element("atlas-constellation-сосна", in: app)
        let edgeStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.82))
        let edgeEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.24))
        for _ in 0..<5 where !constellation.isHittable {
            edgeStart.press(forDuration: 0.05, thenDragTo: edgeEnd)
        }
        XCTAssertTrue(constellation.waitForExistence(timeout: 5))
        XCTAssertTrue(constellation.isHittable)
        capture("ws023-se3-accessibility-constellation", app: app)
        constellation.tap()
        XCTAssertTrue(app.staticTexts["СТАТЬЯ СЛОВАРЯ"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["СОСНА"].firstMatch.exists)
        capture("ws023-se3-accessibility-article", app: app)
    }

    @MainActor func testJourneyMapFreeSaveAndCancelReplacement() {
        let app = launch(["--atlas-state", "playing", "--atlas-screen", "map"])
        let continueButton = element("atlas-continue-free-game", in: app)
        let newGameButton = element("atlas-new-free-game", in: app)
        XCTAssertTrue(continueButton.waitForExistence(timeout: 40))
        XCTAssertFalse(newGameButton.exists)
        capture("atlas-map-free-save", app: app)

        let menu = element("atlas-free-game-menu", in: app)
        scrollPageTo(menu, in: app)
        menu.tap()
        XCTAssertTrue(newGameButton.waitForExistence(timeout: 5))
        newGameButton.tap()
        let confirmation = app.alerts["Заменить сохранённую партию?"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        capture("atlas-map-free-save-replacement-confirmation", app: app)
        confirmation.buttons["Отмена"].tap()

        XCTAssertTrue(continueButton.waitForExistence(timeout: 5))
        XCTAssertFalse(app.alerts.firstMatch.exists)
        continueButton.tap()
        let first = element("atlas-letter-0", in: app)
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        XCTAssertEqual(first.label.uppercased(), "К")
        XCTAssertTrue(element("atlas-word-list", in: app).label.contains("Найдено 0 из 7"))
    }

    @MainActor func testJourneyMapLargeTypeNewFinding() {
        let app = launch(["--atlas-state", "journey-birth", "--atlas-count", "3", "--atlas-screen", "map",
                          "--atlas-large-text"])
        XCTAssertTrue(app.staticTexts["Путь созвездий"].waitForExistence(timeout: 40))
        let resume = element("atlas-journey-resume-3", in: app)
        XCTAssertTrue(resume.waitForExistence(timeout: 5))
        capture("atlas-map-resume-large-type", app: app)
        resume.tap()

        let wordList = element("atlas-word-list", in: app)
        XCTAssertTrue(wordList.waitForExistence(timeout: 5))
        XCTAssertTrue(wordList.label.contains("Найдено 1 из 4"))
        let first = element("atlas-letter-0", in: app)
        let second = element("atlas-letter-1", in: app)
        XCTAssertTrue(first.waitForExistence(timeout: 5))
        scrollPageTo(second, in: app)
        XCTAssertTrue(first.isHittable, "Both tiles must be visible before the physical drag")
        first.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.1, thenDragTo: second.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)),
                   withVelocity: .slow, thenHoldForDuration: 0.1)

        let updatedWords = NSPredicate(format: "label CONTAINS %@", "Найдено 2 из 4")
        expectation(for: updatedWords, evaluatedWith: wordList)
        waitForExpectations(timeout: 5)
        let newConstellation = element("atlas-constellation-ко", in: app)
        scrollPageTo(newConstellation, in: app)
        capture("atlas-large-type-constellation-stable-visible", app: app)
        newConstellation.tap()
        XCTAssertTrue(app.staticTexts["СТАТЬЯ СЛОВАРЯ"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["КО"].firstMatch.exists)
        capture("atlas-large-type-constellation-definition", app: app)
    }

    @MainActor func testJourneyMapLargeTypeStates() {
        let app = launch(["--atlas-state", "journey-birth", "--atlas-count", "3", "--atlas-screen", "map",
                          "--atlas-no-save", "--atlas-complete-3", "--atlas-unlock-5", "--atlas-large-text"])
        XCTAssertTrue(app.staticTexts["Путь созвездий"].waitForExistence(timeout: 40))
        let completed = element("atlas-journey-completed-3", in: app)
        scrollPageTo(completed, in: app)
        XCTAssertEqual(completed.label, "Пройдено")
        XCTAssertFalse(element("atlas-journey-completed-5", in: app).exists)
        scrollPageTo(element("atlas-journey-start-3", in: app), in: app)
        scrollPageTo(element("atlas-journey-start-5", in: app), in: app)
        scrollPageTo(element("atlas-journey-locked-7", in: app), in: app)
        capture("atlas-map-open-completed-large-type", app: app)

        let lockedNine = element("atlas-journey-locked-9", in: app)
        scrollPageTo(lockedNine, in: app)
        scrollPageTo(element("atlas-free-game", in: app), in: app)
        capture("atlas-map-locked-nine-large-type", app: app)
    }

    @MainActor func testWonGameArchiveFiltersSortsAndKeepsUnknownSeedPrivate() {
        let app = launch(["--atlas-state", "won-archive", "--atlas-screen", "progress"])
        let filter = app.segmentedControls.matching(identifier: "atlas-won-game-filter").firstMatch
        XCTAssertTrue(filter.waitForExistence(timeout: 40))
        let rows = app.descendants(matching: .button).matching(
            NSPredicate(format: "identifier BEGINSWITH %@", "atlas-won-game-")
        )
        XCTAssertEqual(rows.count, 3)
        XCTAssertTrue(rows.element(boundBy: 0).label.contains("АРБУЗ"))
        XCTAssertTrue(rows.element(boundBy: 1).label.contains("КАРТА"))
        XCTAssertFalse(rows.allElementsBoundByIndex.contains { $0.label.contains("СОСНА") })
        XCTAssertTrue(rows.element(boundBy: 1).label.contains("100 из 125 очков"))

        for count in [3, 7, 9] {
            filter.buttons["\(count)"].tap()
            XCTAssertEqual(rows.count, 1)
        }
        filter.buttons["3"].tap()
        XCTAssertEqual(rows.count, 1)
        rows.firstMatch.tap()

        XCTAssertTrue(element("atlas-letter-field", in: app).waitForExistence(timeout: 40))
        XCTAssertEqual(element("atlas-score", in: app).value as? String, "Порог победы: 10 очков")
        XCTAssertFalse(element("atlas-restart", in: app).exists)
        XCTAssertFalse(element("atlas-next-game", in: app).exists)
        XCTAssertFalse(app.staticTexts["КОТ"].exists)
        element("atlas-word-list", in: app).tap()
        XCTAssertTrue(app.navigationBars["Слова партии"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["кот"].exists)
    }

    @MainActor func testScoreVictoryOffersFinishOrContinueAndSurrenderKeepsTheWin() {
        let app = launch(["--atlas-state", "score-threshold"])
        XCTAssertTrue(element("atlas-play-remaining", in: app).waitForExistence(timeout: 40))
        XCTAssertTrue(element("atlas-finish-won-game", in: app).exists)
        XCTAssertFalse(app.staticTexts["КАРТА"].exists)
        element("atlas-play-remaining", in: app).tap()
        XCTAssertTrue(element("atlas-letter-field", in: app).waitForExistence(timeout: 5))
        XCTAssertEqual(element("atlas-score", in: app).label, "Очки к победе: 30")
        XCTAssertEqual(element("atlas-score", in: app).value as? String, "Порог победы: 25 очков")

        element("atlas-game-menu", in: app).tap()
        element("atlas-campaign-open-words", in: app).tap()
        app.buttons["Сдаться и открыть все слова"].tap()
        XCTAssertTrue(app.staticTexts["Партия завершена. Все ответы раскрыты."].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["карта"].firstMatch.exists)
    }

    @MainActor func testSevenLetterVictoryGoalFitsNarrowPhoneScoreRow() {
        let app = launch(["--atlas-screen", "game", "--atlas-state", "seven-goal", "--atlas-count", "7"])
        let score = element("atlas-score", in: app)
        XCTAssertTrue(score.waitForExistence(timeout: 40))
        XCTAssertEqual(score.label, "Очки к победе: 0")
        XCTAssertEqual(score.value as? String, "Порог победы: 200 очков")
        XCTAssertTrue(app.frame.contains(score.frame), "The score and 200-star goal must remain visible on a narrow iPhone")
    }

    @MainActor func testUnavailableLegacyGoalExplainsRecoveryWithoutReplacingTheSave() {
        let app = launch(["--atlas-screen", "game", "--atlas-state", "unattainable-seven", "--atlas-count", "7"])
        let recovery = element("atlas-unattainable-save-new-set", in: app)
        XCTAssertTrue(recovery.waitForExistence(timeout: 40))
        XCTAssertTrue(recovery.label.contains("Подобрать новый выполнимый набор"))
        XCTAssertTrue(element("atlas-word-list", in: app).exists)
        recovery.tap()
        XCTAssertTrue(app.alerts["Начать заново?"].waitForExistence(timeout: 5))
        app.alerts.buttons["Отмена"].tap()
        XCTAssertTrue(recovery.exists, "Cancelling recovery keeps the old party available")
    }
}
