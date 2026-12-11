import XCTest
import ObjectiveC.runtime

@MainActor enum AtlasTriangleUITest {
    static func tiles(in app: XCUIApplication, count: Int = 3) -> [XCUIElement] {
        (0..<count).map { index in
            app.descendants(matching: .any).matching(identifier: "atlas-letter-\(index)").firstMatch
        }
    }

    static func assertLayout(in app: XCUIApplication,
                             file: StaticString = #filePath, line: UInt = #line) {
        let tiles = tiles(in: app)
        for tile in tiles { XCTAssertTrue(tile.waitForExistence(timeout: 5), file: file, line: line) }
        let frames = tiles.map(\.frame)
        let measurements = zip(tiles, frames).map { "\($0.label): \($1)" }.joined(separator: ", ")
        XCTContext.runActivity(named: "Triangle tile frames: \(measurements)") { _ in }
        XCTAssertGreaterThan(frames[1].midY - frames[0].midY, 25, file: file, line: line)
        XCTAssertEqual(frames[1].midY, frames[2].midY, accuracy: 3, file: file, line: line)
        XCTAssertGreaterThan(frames[1].midX - frames[0].midX, 25, file: file, line: line)
        XCTAssertGreaterThan(frames[0].midX - frames[2].midX, 25, file: file, line: line)
    }

    static func trace(_ word: String, count: Int = 3, in app: XCUIApplication) throws {
        try trace(word, on: tiles(in: app, count: count))
    }

    static func trace(_ word: String, on tiles: [XCUIElement]) throws {
        let namedTiles = tiles.map { (letter: $0.label.lowercased(), tile: $0) }
        var ordered: [XCUIElement] = []
        for letter in word {
            let matching = namedTiles.filter { $0.letter == String(letter) }.map(\.tile)
            let previousID = ordered.last?.identifier
            let next = matching.first { $0.identifier != previousID } ?? matching.first
            ordered.append(try XCTUnwrap(next, "Tile \(letter) was not found for \(word)"))
        }
        try trace(ordered, avoiding: tiles)
    }

    static func trace(_ ordered: [XCUIElement], avoiding otherTiles: [XCUIElement] = []) throws {
        for tile in ordered { XCTAssertTrue(tile.isHittable, "Unreachable tile: \(tile)") }
        let offset = CGVector(dx: 0.5, dy: 0.5)
        let coordinates = ordered.map { $0.coordinate(withNormalizedOffset: offset) }
        let centers = otherTiles.map { CGPoint(x: $0.frame.midX, y: $0.frame.midY) }
        let targets = coordinates.map(\.screenPoint)
        var path = Array(targets.prefix(1))
        let boardCenter = !centers.isEmpty
            ? CGPoint(x: centers.map(\.x).reduce(0, +) / CGFloat(centers.count),
                      y: centers.map(\.y).reduce(0, +) / CGFloat(centers.count))
            : .zero
        for (start, end) in zip(targets, targets.dropFirst()) {
            // A chord across a nine-letter ring can clip a third tile.
            // Route that segment through the empty center, as a player can.
            if start == end || centers.contains(where: { liesNearSegment($0, start: start, end: end) }) {
                path.append(boardCenter)
            }
            path.append(end)
        }
        if path.count == 2 {
            coordinates[0].press(forDuration: 0.1, thenDragTo: coordinates[1],
                                 withVelocity: .slow, thenHoldForDuration: 0.1)
        } else {
            try AtlasSimulatorTouchPath.send(path)
        }
    }

    private static func liesNearSegment(_ point: CGPoint, start: CGPoint, end: CGPoint) -> Bool {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let length2 = dx * dx + dy * dy
        guard length2 > 0 else { return false }
        let t = ((point.x - start.x) * dx + (point.y - start.y) * dy) / length2
        guard t > 0.04, t < 0.96 else { return false }
        return hypot(point.x - (start.x + t * dx), point.y - (start.y + t * dy)) < 29
    }
}

/// XCTest's public coordinate drag only accepts one straight segment. This
/// simulator-only shim sends a single continuous touch with intermediate points
/// to the XCTest event service, with no app or model test entry point.
@MainActor enum AtlasSimulatorTouchPath {
    static func send(_ points: [CGPoint]) throws {
#if targetEnvironment(simulator)
        let start = try XCTUnwrap(points.first)
        let path = try make("XCPointerEventPath")
        let record = try make("XCSynthesizedEventRecord")

        typealias PathInit = @convention(c) (AnyObject, Selector, CGPoint, Double) -> Unmanaged<NSObject>?
        typealias RecordInit = @convention(c) (AnyObject, Selector, NSString, Int) -> Unmanaged<NSObject>?
        typealias Move = @convention(c) (AnyObject, Selector, CGPoint, Double) -> Void
        typealias Lift = @convention(c) (AnyObject, Selector, Double) -> Void
        typealias Add = @convention(c) (AnyObject, Selector, AnyObject) -> Void
        typealias Synthesize = @convention(c) (AnyObject, Selector, UnsafeMutableRawPointer?) -> Bool

        let pathInit = NSSelectorFromString("initForTouchAtPoint:offset:")
        let recordInit = NSSelectorFromString("initWithName:interfaceOrientation:")
        let touch = try XCTUnwrap(unsafeBitCast(implementation(path, pathInit), to: PathInit.self)(
            path, pathInit, start, 0)?.takeUnretainedValue())
        let event = try XCTUnwrap(unsafeBitCast(implementation(record, recordInit), to: RecordInit.self)(
            record, recordInit, "Atlas continuous drag", 1)?.takeUnretainedValue())

        let move = NSSelectorFromString("moveToPoint:atOffset:")
        let lift = NSSelectorFromString("liftUpAtOffset:")
        let add = NSSelectorFromString("addPointerEventPath:")
        let synthesize = NSSelectorFromString("synthesizeWithError:")
        let moveTouch = try unsafeBitCast(implementation(touch, move), to: Move.self)
        var elapsed = 0.10
        for (previous, next) in zip(points, points.dropFirst()) {
            elapsed += max(0.18, hypot(next.x - previous.x, next.y - previous.y) / 360)
            moveTouch(touch, move, next, elapsed)
            elapsed += 0.11
            moveTouch(touch, move, next, elapsed)
        }
        try unsafeBitCast(implementation(touch, lift), to: Lift.self)(touch, lift, elapsed + 0.08)
        try unsafeBitCast(implementation(event, add), to: Add.self)(event, add, touch)
        XCTAssertTrue(try unsafeBitCast(implementation(event, synthesize), to: Synthesize.self)(
            event, synthesize, nil), "The simulator could not dispatch the continuous drag")
#else
        XCTFail("Continuous touch synthesis is supported by this test only on the simulator")
#endif
    }

    private static func make(_ name: String) throws -> NSObject {
        let type = try XCTUnwrap(NSClassFromString(name), "Missing XCTest simulator class \(name)")
        return try XCTUnwrap(class_createInstance(type, 0) as? NSObject)
    }

    private static func implementation(_ object: NSObject, _ selector: Selector) throws -> IMP {
        let type = try XCTUnwrap(object_getClass(object))
        let method = try XCTUnwrap(class_getInstanceMethod(type, selector), "Missing XCTest selector \(selector)")
        return method_getImplementation(method)
    }
}

/// Clean installation and all accepted responses use the ordinary app and real touch events.
final class AtlasCleanInstallOnboardingUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor private func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    @MainActor private func capture(_ name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor private func waitForLabel(_ element: XCUIElement, containing text: String,
                                         timeout: TimeInterval = 10) {
        let predicate = NSPredicate(format: "label CONTAINS %@", text)
        expectation(for: predicate, evaluatedWith: element)
        waitForExpectations(timeout: timeout)
    }

    @MainActor private func finishCurrentStage(in app: XCUIApplication, doubleTap: Bool = false) {
        let action = app.buttons.matching(NSPredicate(format: "identifier IN %@", [
            "atlas-tutorial-finish", "atlas-tutorial-next", "atlas-finish-tutorial-stage"
        ])).firstMatch
        XCTAssertTrue(action.waitForExistence(timeout: 10), "No explicit finish/next action appeared")
        XCTAssertTrue(action.isHittable, "Finish action is covered by another screen")
        if doubleTap { action.doubleTap() } else { action.tap() }
        XCTAssertTrue(element("atlas-mission-list-title", in: app).waitForExistence(timeout: 20))
    }

    @MainActor private func openMission(_ id: Int, in app: XCUIApplication, nextChapter: Int? = nil) {
        if let nextChapter {
            element("atlas-tutorial-back", in: app).tap()
            element("atlas-tutorial-chapter-\(nextChapter)", in: app).tap()
        }
        let start = element("atlas-tutorial-start-\(id)", in: app)
        XCTAssertTrue(start.waitForExistence(timeout: 12))
        let from = app.coordinate(withNormalizedOffset: .init(dx: 0.94, dy: 0.8))
        let to = app.coordinate(withNormalizedOffset: .init(dx: 0.94, dy: 0.35))
        for _ in 0..<18 where !start.isHittable { from.press(forDuration: 0.05, thenDragTo: to) }
        XCTAssertTrue(start.isHittable)
        start.tap()
        XCTAssertTrue(element("atlas-letter-field", in: app).waitForExistence(timeout: 15))
    }

    @MainActor private func goHomeFromMissionList(in app: XCUIApplication) {
        element("atlas-tutorial-back", in: app).tap()
        element("atlas-journey-back", in: app).tap()
        XCTAssertTrue(element("atlas-journey", in: app).waitForExistence(timeout: 8))
    }

    @MainActor private func assertMissionTwoDoesNotPresentClockwiseAnswer(in app: XCUIApplication,
                                                                           file: StaticString = #filePath,
                                                                           line: UInt = #line) {
        let field = element("atlas-letter-field", in: app)
        let tiles = AtlasTriangleUITest.tiles(in: app)
        XCTAssertTrue(field.waitForExistence(timeout: 10), file: file, line: line)
        for tile in tiles { XCTAssertTrue(tile.waitForExistence(timeout: 5), file: file, line: line) }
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
        XCTAssertFalse(exposesAnswer, "Mission 2 must not open with АРКА readable clockwise", file: file, line: line)
    }

    @MainActor func testFreshInstallCompletesCampaignAndUnlocksFreeFlight() throws {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launch()

        let firstLetter = element("atlas-letter-0", in: app)
        XCTAssertTrue(firstLetter.waitForExistence(timeout: 60), "A clean launch should open mission 1 directly")
        XCTAssertEqual(Set(AtlasTriangleUITest.tiles(in: app).map { $0.label.uppercased() }), ["С", "О", "Н"])
        AtlasTriangleUITest.assertLayout(in: app)
        capture("e2e-clean-launch-first-board", app: app)

        let score = element("atlas-score", in: app)
        let words = element("atlas-word-list", in: app)
        try AtlasTriangleUITest.trace("со", in: app)
        XCTAssertTrue(words.label.contains("Найдено 0 из"))
        XCTAssertEqual(score.label, "Очки: 0")
        try AtlasTriangleUITest.trace("сон", in: app)
        waitForLabel(score, containing: "Очки: 5")
        XCTAssertTrue(words.label.contains("Найдено 1 из"))
        XCTAssertFalse(app.buttons["Завершить миссию"].exists)
        AtlasTriangleUITest.assertLayout(in: app)

        // Restart the real app process while mission 1 still has an unfinished party.
        element("atlas-back", in: app).tap()
        goHomeFromMissionList(in: app)
        app.terminate()
        app.launch()
        let resumeFirst = element("atlas-continue", in: app)
        XCTAssertTrue(resumeFirst.waitForExistence(timeout: 15))
        resumeFirst.tap()
        XCTAssertTrue(firstLetter.waitForExistence(timeout: 15))
        AtlasTriangleUITest.assertLayout(in: app)
        XCTAssertTrue(words.label.contains("Найдено 1 из"))
        XCTAssertEqual(score.label, "Очки: 5")
        for tile in AtlasTriangleUITest.tiles(in: app) { XCTAssertNotEqual(tile.value as? String, "Подсказка") }
        capture("e2e-clean-launch-first-triangle-restored", app: app)

        try AtlasTriangleUITest.trace("нос", in: app)
        let doigrat = element("atlas-tutorial-continue", in: app)
        XCTAssertTrue(doigrat.waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["Завершить миссию"].exists)
        capture("e2e-first-stars-goal-choices", app: app)

        doigrat.tap()
        XCTAssertTrue(element("atlas-letter-field", in: app).waitForExistence(timeout: 5),
                      "Доиграть should leave the player on the same board")
        let finishFirst = element("atlas-finish-tutorial-stage", in: app)
        XCTAssertTrue(finishFirst.waitForExistence(timeout: 5))
        finishFirst.tap()
        openMission(2, in: app)
        XCTAssertTrue(app.staticTexts["Первые звёзды · миссия 2"].waitForExistence(timeout: 30))
        AtlasTriangleUITest.assertLayout(in: app)
        assertMissionTwoDoesNotPresentClockwiseAnswer(in: app)
        capture("e2e-mission-2-open", app: app)

        // Exit from an unfinished next mission, relaunch the app, and resume saved progress.
        element("atlas-back", in: app).tap()
        goHomeFromMissionList(in: app)
        app.terminate()
        app.launch()
        let resumeSecond = element("atlas-continue", in: app)
        XCTAssertTrue(resumeSecond.waitForExistence(timeout: 15))
        resumeSecond.tap()
        XCTAssertTrue(app.staticTexts["Первые звёзды · миссия 2"].waitForExistence(timeout: 30))
        assertMissionTwoDoesNotPresentClockwiseAnswer(in: app)
        capture("e2e-resumed-mission-2", app: app)

        try AtlasTriangleUITest.trace("арка", in: app)
        XCTAssertFalse(element("atlas-tutorial-finish", in: app).exists)
        try AtlasTriangleUITest.trace("рак", in: app)
        try AtlasTriangleUITest.trace("кара", in: app)
        finishCurrentStage(in: app, doubleTap: true)
        goHomeFromMissionList(in: app)
        app.terminate()
        app.launch()
        let path = element("atlas-journey", in: app)
        XCTAssertTrue(path.waitForExistence(timeout: 15))
        XCTAssertFalse(element("atlas-continue", in: app).exists)
        path.tap()
        element("atlas-tutorial-chapter-1", in: app).tap()
        openMission(3, in: app)
        XCTAssertTrue(app.staticTexts["Первые звёзды · миссия 3"].waitForExistence(timeout: 15))
        capture("e2e-resumed-mission-3-after-completion", app: app)
        try AtlasTriangleUITest.trace("кот", in: app)
        XCTAssertFalse(app.buttons["Завершить миссию"].exists)
        try AtlasTriangleUITest.trace("ток", in: app)
        try AtlasTriangleUITest.trace("кто", in: app)
        try AtlasTriangleUITest.trace("от", in: app)
        finishCurrentStage(in: app)
        openMission(4, in: app)
        XCTAssertTrue(app.staticTexts["Первые звёзды · миссия 4"].waitForExistence(timeout: 30))
        capture("e2e-mission-4-open", app: app)

        for word in ["ров", "вор", "во", "ор"] { try AtlasTriangleUITest.trace(word, in: app) }
        finishCurrentStage(in: app)
        openMission(5, in: app)
        XCTAssertTrue(element("atlas-tutorial-objective", in: app).label.contains("Загадка:"))
        capture("e2e-mission-5-open", app: app)

        for word in ["дом", "до", "ом", "од"] { try AtlasTriangleUITest.trace(word, in: app) }
        finishCurrentStage(in: app)
        openMission(6, in: app, nextChapter: 2)
        capture("e2e-first-five-letter-mission", app: app)

        try finishCampaign(from: 6, acceptedWords: 0, in: app)
        assertCompletedCampaignResumesFreeFlight(in: app)
    }

    @MainActor func testResumesCampaignFromPersistedCheckpoint() throws {
        let app = XCUIApplication()
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        let resume = element("atlas-continue", in: app)
        try XCTSkipUnless(resume.waitForExistence(timeout: 12), "Run with an unfinished mission 6–35 on the simulator.")
        resume.tap()
        let title = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Миссия ")).firstMatch
        try XCTSkipUnless(title.waitForExistence(timeout: 10), "The saved party is not a campaign mission.")
        let mission = try XCTUnwrap(title.label.split(separator: " ").dropFirst().first.flatMap { Int($0) })
        try XCTSkipUnless((6...35).contains(mission))
        let words = element("atlas-word-list", in: app)
        XCTAssertTrue(words.waitForExistence(timeout: 10))
        let accepted = try XCTUnwrap(words.label.components(separatedBy: "Найдено ").last?
            .split(separator: " ").first.flatMap { Int($0) })
        capture("e2e-campaign-resumed-from-checkpoint", app: app)
        try finishCampaign(from: mission, acceptedWords: accepted, in: app)
        assertCompletedCampaignResumesFreeFlight(in: app)
    }

    private let laterMissionAnswers = [
        "перец ре цеп цеце репер",
        "озеро ре ор ер зеро",
        "ветер веер рев ре тетерев",
        "лампа лама лапа мама папа",
        "чайка чай качка как ай",
        "сахар раса ас ах архар",
        "чашка чаша каша шашка как",
        "кукла лук лак кулак аул",
        "кошка шок каша какао окошко",
        "шторм рот ром торт мотор",
        "деревня дед дядя няня ряд вред нерв",
        "воробей вор бой бор бобр веер ребро",
        "дельфин день ель лень фен лиф филин",
        "бегемот бег бог том тотем бот обет",
        "бабочка бок боб бак бочка бабка качка",
        "молоток кот ток молот молоко лом клок",
        "тетрадь дар еда театр дата тара радар",
        "соловей лес лев слово олово волос весло",
        "планета план нет лапа папа плата пенал",
        "паровоз пар воз вор пара роза опора",
        "мороженое нож море морж ром неон можно номер нежно",
        "оранжерея жар нож жена жара рана арена жанр нежно",
        "удивление вид дед лев лед вне две ведение деление",
        "подсолнух нос сон дух суп суд пух ухо ход судно",
        "черепашка рак шар парк река репа карп каша чашка",
        "небоскрёб сок небо окно срок сбор бок бобр кекс",
        "фармацевт цвет метр тема рама вера мера травма ферма",
        "морозилка мак рак коза роза кара кора замок заказ",
        "перепёлка рак ёлка парк река репа карп лапа пара",
        "окружение жук нож рок кино окно урок ужин крик",
    ]

    @MainActor private func finishCampaign(from firstMission: Int, acceptedWords: Int, in app: XCUIApplication) throws {
        for missionID in firstMission...35 {
            let count = missionID <= 15 ? 5 : missionID <= 25 ? 7 : 9
            let missionWords = laterMissionAnswers[missionID - 6].split(separator: " ")
            let alreadyAccepted = missionID == firstMission ? acceptedWords : 0
            let words = element("atlas-word-list", in: app)
            let finish = element("atlas-tutorial-finish", in: app)
            for (index, word) in missionWords.enumerated().dropFirst(alreadyAccepted) {
                try AtlasTriangleUITest.trace(String(word), count: count, in: app)
                let expectedCount = "Найдено \(index + 1) из"
                let accepted = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                    if words.exists && words.label.contains(expectedCount) { return true }
                    // When the last required word completes the mission, the sheet
                    // replaces the underlying counter in the accessibility tree.
                    return index == missionWords.count - 1 && finish.exists
                }, object: nil)
                let result = XCTWaiter.wait(for: [accepted], timeout: 14)
                let visibleState = words.exists ? words.label : "word list hidden"
                XCTAssertEqual(result, .completed,
                               "Mission \(missionID) did not accept the swipe for \(word); \(visibleState)")
                if result != .completed { return }
            }
            finishCurrentStage(in: app)
            if missionID < 35 {
                let nextChapter = missionID == 15 ? 3 : (missionID == 25 ? 4 : nil)
                openMission(missionID + 1, in: app, nextChapter: nextChapter)
            }
            if [6, 15, 16, 25, 26, 35].contains(missionID) {
                capture("e2e-mission-\(missionID)-completed", app: app)
            }
        }
    }

    @MainActor private func assertCompletedCampaignResumesFreeFlight(in app: XCUIApplication) {
        let firstLetter = element("atlas-letter-0", in: app)
        element("atlas-tutorial-back", in: app).tap()
        XCTAssertTrue(element("atlas-tutorial-chapter-1", in: app).waitForExistence(timeout: 30),
                      "The completed campaign should show its four constellation choices")
        XCTAssertTrue(element("atlas-tutorial-chapter-4", in: app).exists)
        XCTAssertFalse(element("atlas-tutorial-free-flight", in: app).exists)
        capture("e2e-tutorial-map-complete", app: app)
        element("atlas-tutorial-chapter-1", in: app).tap()
        let flight = element("atlas-constellation-flight-3", in: app)
        if !flight.isHittable { app.swipeUp() }
        flight.tap()
        XCTAssertTrue(firstLetter.waitForExistence(timeout: 30))
        let flightLayout = AtlasTriangleUITest.tiles(in: app).map(\.label)
        element("atlas-back", in: app).tap()
        goHomeFromMissionList(in: app)
        XCTAssertTrue(element("atlas-journey", in: app).waitForExistence(timeout: 8))
        app.terminate()
        app.launch()
        let resumeFlight = element("atlas-continue", in: app)
        XCTAssertTrue(resumeFlight.waitForExistence(timeout: 15))
        resumeFlight.tap()
        XCTAssertTrue(firstLetter.waitForExistence(timeout: 15))
        XCTAssertEqual(AtlasTriangleUITest.tiles(in: app).map(\.label), flightLayout)
        capture("e2e-resumed-free-flight-after-relaunch", app: app)
    }
}
