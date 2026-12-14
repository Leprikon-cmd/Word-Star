import XCTest

final class AtlasCampaignReachabilityUITests: XCTestCase {
    @MainActor func testOzhegovOnlyMissionFourExplainsUnreachableGoalAndOpensSettings() {
        let app = XCUIApplication()
        app.launchArguments = ["--atlas-ui-test", "--atlas-screen", "home", "--atlas-campaign-mission", "4", "--atlas-no-save"]
        app.launch()

        let settings = app.descendants(matching: .any).matching(identifier: "atlas-settings").firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 30))
        settings.tap()
        app.descendants(matching: .any).matching(identifier: "atlas-settings-dictionary").firstMatch.tap()

        let evgenyeva = app.switches["А. П. Евгеньева"]
        let dal = app.switches["В. И. Даль"]
        XCTAssertTrue(evgenyeva.waitForExistence(timeout: 5))
        evgenyeva.tap()
        dal.tap()
        app.navigationBars.buttons.firstMatch.tap()
        app.descendants(matching: .any).matching(identifier: "atlas-settings-back").firstMatch.tap()

        app.descendants(matching: .any).matching(identifier: "atlas-journey").firstMatch.tap()
        app.descendants(matching: .any).matching(identifier: "atlas-tutorial-chapter-1").firstMatch.tap()
        let missionFour = app.descendants(matching: .any).matching(identifier: "atlas-tutorial-start-4").firstMatch
        XCTAssertTrue(missionFour.waitForExistence(timeout: 10))
        missionFour.tap()

        let settingsAction = app.descendants(matching: .any)
            .matching(identifier: "atlas-campaign-unreachable-settings").firstMatch
        XCTAssertTrue(settingsAction.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "15 из 20")).firstMatch.exists)
        settingsAction.tap()
        XCTAssertTrue(app.descendants(matching: .any)
            .matching(identifier: "atlas-settings-dictionary").firstMatch.waitForExistence(timeout: 5))
    }

    @MainActor func testExhaustedLegacyMissionFourResumesFromHomeAndMissionListWithoutFalseVictory() {
        let app = XCUIApplication()
        app.launchArguments = ["--atlas-ui-test", "--atlas-screen", "home",
                               "--atlas-state", "legacy-unreachable-mission4",
                               "--atlas-legacy-mission4", "--atlas-last-legacy-word-found"]
        app.launch()

        let homeContinue = app.descendants(matching: .any)
            .matching(identifier: "atlas-continue").firstMatch
        XCTAssertTrue(homeContinue.waitForExistence(timeout: 20))
        homeContinue.tap()

        let recovery = app.descendants(matching: .any)
            .matching(identifier: "atlas-campaign-recovery").firstMatch
        XCTAssertTrue(recovery.waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "15 из 20"))
            .firstMatch.exists)
        XCTAssertTrue(app.descendants(matching: .any)
            .matching(identifier: "atlas-campaign-full-set-not-victory").firstMatch.exists)
        XCTAssertFalse(app.staticTexts["Миссия пройдена"].exists)

        app.buttons["atlas-back"].tap()
        let missionFour = app.descendants(matching: .any)
            .matching(identifier: "atlas-tutorial-resume-4").firstMatch
        XCTAssertTrue(missionFour.waitForExistence(timeout: 10),
                      "An exhausted, uncredited save remains available in the mission list")
        missionFour.tap()

        XCTAssertTrue(recovery.waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["Миссия пройдена"].exists)
        XCTAssertTrue(app.descendants(matching: .any)
            .matching(identifier: "atlas-campaign-recovery-retry").firstMatch.exists)
        app.terminate()
    }
}
