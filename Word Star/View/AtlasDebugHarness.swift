#if DEBUG
import SwiftUI

/// Launch-only harness. Every mutable manager shares one per-launch isolated suite.
struct AtlasDebugHarness: View {
    private let defaults: UserDefaults
    private let suite: String
    private let progress: GameProgressManager
    private let settings: SettingsManager
    private let stats: StatsManager
    private let journey: JourneyProgressManager
    private let tutorial: TutorialProgressManager
    private let initialPath: [Screen]
    private let largeText: Bool

    init(arguments: [String]) {
        func value(_ key: String) -> String? {
            guard let index = arguments.firstIndex(of: key), arguments.indices.contains(index + 1) else { return nil }
            return arguments[index + 1]
        }

        let suite = "WordStar.AtlasUITest.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        let settings = SettingsManager(defaults: defaults)
        let progress = GameProgressManager(defaults: defaults)
        let stats = StatsManager(defaults: defaults)
        let journey = JourneyProgressManager(defaults: defaults)
        if let legacyCount = value("--atlas-legacy-campaign-count").flatMap(Int.init), (1...35).contains(legacyCount) {
            defaults.set(Array(1...legacyCount), forKey: "tutorial_constellation_missions_v3_v1")
            // Reproduce a phase flag that disagrees with the saved mission credits.
            defaults.set(legacyCount == 35 ? "lessons" : "complete", forKey: "tutorial_flow_phase_v1")
        }
        if arguments.contains("--atlas-legacy-mission4") {
            defaults.set(Array(1...3), forKey: "tutorial_constellation_missions_v3_v1")
        }
        if arguments.contains("--atlas-legacy-free-save") {
            defaults.set(Array(1...5), forKey: "tutorial_completed_missions_v1")
            progress.saveProgress(letters: Array("кот"), foundWords: ["то"], validWords: ["кот", "то", "ок"],
                                  score: 5, level: 1, pathMode: .freeThree, seedWord: "кот")
        }
        let tutorial = TutorialProgressManager(defaults: defaults,
                                               enablesFirstLaunchAutoStart: arguments.contains("--atlas-first-launch"))
        let count = min(9, max(3, Int(value("--atlas-count") ?? "5") ?? 5))
        let state = value("--atlas-state") ?? "playing"
        let journeyFixtureStates: Set<String> = ["journey-ready", "journey-birth", "journey-full", "journey-partial", "journey-surrendered"]
        let isJourney = arguments.contains("--atlas-journey") || journeyFixtureStates.contains(state)
        let letters: [Character]
        let words: [String]
        if state == "legacy-unreachable-mission4" {
            letters = AtlasTutorialMission.ditch.letters
            words = ["вор", "ров", "ор"]
        } else if state == "legacy-mission33" {
            letters = Array("заморозка")
            words = ["заморозка", "замор", "мороз", "коза", "роза", "рак", "мак", "за", "но", "замок"]
        } else if state == "current-mission33-filtered" {
            letters = AtlasTutorialMission.mission33.letters
            words = ["мороз", "за", "мак"]
        } else if state == "ui-five-traces" {
            letters = Array("сосна")
            words = ["сон", "нос", "сосна", "сос", "насос"]
        } else if state == "all-words-gesture" {
            letters = Array("дом")
            words = ["до", "од", "ом", "мо"]
        } else if state == "all-words-victory" {
            letters = Array("карта")
            words = ["ка", "ар", "кар"]
        } else if state == "score-threshold" {
            letters = Array("карта")
            words = ["карта", "кат", "кар", "ка", "ар", "так"]
        } else if state == "seven-goal" {
            letters = Array("абонент")
            words = ["абонент", "абоне", "абоет", "абнот", "абнет", "аноте",
                     "абеон", "обнет", "боент", "беона", "етона"]
        } else if state == "unattainable-seven" {
            letters = Array("деревня")
            words = ["деревня", "дер", "яд"]
        } else if state == "layout-answer" {
            let answer = count == 9 ? "мороженое" : "деревня"
            letters = Array(answer)
            words = [answer]
        } else if state == "progress" {
            letters = Array("дубок")
            words = ["дуб", "до", "бок", "дубок"]
        } else if state == "repeat" || state == "constellation" {
            letters = Array("дуб")
            // The constellation screenshot fixture is a board in progress.
            // A fully found frozen set correctly opens the terminal screen.
            words = ["дуб", "осина", "клён", "кедр", "берёза"]
        } else if state == "seed-bonus" {
            letters = Array("ко")
            words = ["ко", "ок"]
        } else if state == "journey-birth" {
            letters = Array("кот")
            words = ["ко", "ок", "то", "от"]
        } else if state == "journey-ready" || state == "journey-full" || state == "journey-partial" || state == "journey-surrendered" {
            letters = Array("кот")
            words = ["кот", "ток", "ок", "то"]
        } else if state == "tutorial-campaign-complete" || state == "free-three-won" {
            letters = Array("дом")
            words = ["дом", "до"]
        } else if state == "tutorial-first-goal" || state == "tutorial-first-move" {
            letters = Array("сон")
            words = state == "tutorial-first-move"
                ? ["со", "сон", "нос", "он"]
                : AtlasTutorialMission.firstStars.coreWords.union(["он"]).sorted()
        } else if state == "both-resumes" {
            letters = Array("кот")
            words = ["кот", "ток", "ок", "то"]
        } else if state == "guided-five-goal" || state == "guided-five-full" {
            letters = AtlasFiveLetterIntroduction.letters
            words = AtlasFiveLetterIntroduction.authoredWords.sorted()
        } else {
            letters = count == 5 ? Array("карта") : Array("абвгдежзи").prefix(count).map { $0 }
            words = ["берёза", "сирень", "тополь", "осина", "клён", "кедр", "дуб"]
        }
        let foundWords: [String]
        switch state {
        case "legacy-unreachable-mission4":
            foundWords = arguments.contains("--atlas-last-legacy-word-found") ? ["ров", "вор", "ор"] : ["ров"]
        case "legacy-mission33": foundWords = ["замор", "мороз", "коза", "роза", "рак", "мак", "за", "но"]
        case "current-mission33-filtered": foundWords = []
        case "ui-five-traces": foundWords = ["сон", "нос", "сосна"]
        case "all-words-gesture": foundWords = ["до", "од", "ом"]
        case "all-words-victory": foundWords = ["ка", "ар"]
        case "score-threshold": foundWords = ["ка", "ар"]
        case "progress", "repeat": foundWords = ["дуб"]
        case "unattainable-seven": foundWords = ["дер"]
        case "journey-ready": foundWords = ["ок", "то"]
        case "journey-birth": foundWords = ["от"]
        case "journey-full": foundWords = ["кот", "ток", "ок", "то"]
        case "journey-partial": foundWords = ["кот", "ток", "ок"]
        case "journey-surrendered": foundWords = ["кот"]
        case "tutorial-campaign-complete", "free-three-won":
            foundWords = ["дом", "до"]
        case "tutorial-first-goal": foundWords = ["сон", "нос"]
        case "tutorial-first-move": foundWords = []
        case "guided-five-goal": foundWords = ["об", "бот", "тот"]
        case "guided-five-full": foundWords = AtlasFiveLetterIntroduction.authoredWords.sorted()
        case "constellation": foundWords = ["дуб", "осина", "клён", "кедр"]
        default: foundWords = []
        }
        let traceWords = state == "ui-five-traces" ? foundWords : state == "repeat" ? ["дуб"] :
            ((state == "constellation" || state == "journey-birth") ? foundWords : [])
        let traces = traceWords.enumerated().map { index, word in
            let traceIndices: [Int]
            if state == "ui-five-traces" {
                switch word {
                case "сон": traceIndices = [0, 1, 3]
                case "нос": traceIndices = [3, 1, 0]
                case "сосна": traceIndices = [0, 1, 2, 3, 4]
                default: traceIndices = [0, 1, 0, 2, 4]
                }
            } else {
                traceIndices = Array(0..<max(2, word.count))
            }
            let traceSize = CGSize(width: 1000, height: 1000)
            let geometry = AtlasBoardGeometry(size: traceSize, count: 5)
            let positions = geometry.points.map { AtlasTracePoint(normalized: $0, in: traceSize) }
            let pathPoints = traceIndices.compactMap { positions.indices.contains($0) ? positions[$0] : nil }
            return AtlasGestureTrace(word: word,
                                     visitedIndices: traceIndices,
                                     letterPositions: positions,
                                     pathPoints: pathPoints)
        }
        let fixtureSeedWord: String?
        if state == "seven-goal" {
            fixtureSeedWord = "абонент"
        } else if state == "unattainable-seven" {
            fixtureSeedWord = "деревня"
        } else if state == "layout-answer" {
            fixtureSeedWord = String(letters)
        } else if state == "seed-bonus" {
            fixtureSeedWord = "ко"
        } else if state == "ui-five-traces" {
            fixtureSeedWord = "сосна"
        } else if state == "score-threshold" {
            fixtureSeedWord = "карта"
        } else if state == "guided-five-goal" || state == "guided-five-full" {
            fixtureSeedWord = "хобот"
        } else {
            fixtureSeedWord = nil
        }
        let fixtureScore: Int
        switch state {
        case "legacy-unreachable-mission4": fixtureScore = arguments.contains("--atlas-last-legacy-word-found") ? 15 : 5
        case "legacy-mission33": fixtureScore = 85
        case "current-mission33-filtered": fixtureScore = 0
        case "all-words-gesture": fixtureScore = 15
        case "tutorial-first-goal", "all-words-victory": fixtureScore = 10
        case "guided-five-goal": fixtureScore = 15
        case "guided-five-full": fixtureScore = 95
        case "score-threshold", "unattainable-seven": fixtureScore = GameViewModel.ordinaryVictoryScore
        case "progress": fixtureScore = 5
        case "ui-five-traces": fixtureScore = 40
        default: fixtureScore = 0
        }
        if !arguments.contains("--atlas-no-save") {
            let fixtureMission: AtlasTutorialMission?
            switch state {
            case "tutorial-campaign-complete": fixtureMission = .freeFlight
            case "legacy-mission33", "current-mission33-filtered": fixtureMission = .mission33
            case "legacy-unreachable-mission4": fixtureMission = .ditch
            case "tutorial-first-goal", "tutorial-first-move": fixtureMission = .firstStars
            default: fixtureMission = nil
            }
            progress.saveProgress(letters: letters, foundWords: foundWords, validWords: words,
                                  score: fixtureScore, level: 1,
                                  postWinMode: state == "challenge" ? .challenge : .normal,
                                  isSurrendered: state == "surrendered" || state == "journey-surrendered",
                                  isLevelPassed: state == "modes" || state == "journey-full" || state == "journey-partial" || state == "score-threshold",
                                  showWinDialog: state == "victory"
                                    || state == "tutorial-campaign-complete" || state == "free-three-won"
                                    || state == "tutorial-first-goal" || state == "guided-five-goal" || state == "guided-five-full"
                                    || state == "score-threshold",
                                  victoryRegistered: state == "score-threshold", gestureTraces: traces,
                                  pathMode: state == "tutorial-campaign-complete"
                                    || state == "tutorial-first-goal" || state == "tutorial-first-move"
                                    || state == "legacy-mission33" || state == "current-mission33-filtered"
                                    || state == "legacy-unreachable-mission4"
                                    ? .tutorial : (state == "guided-five-goal" || state == "guided-five-full"
                                    ? .guidedFive : (state == "free-three-won" ? .freeThree : (isJourney ? .journey : nil))),
                                  chapterLetterCount: isJourney ? count : nil,
                                  seedWord: fixtureSeedWord,
                                  seedWordFound: state == "ui-five-traces",
                                  tutorialMission: fixtureMission,
                                  challengeBonusGranted: state == "guided-five-full",
                                  tutorialGoalReached: state == "tutorial-first-goal" || state == "guided-five-goal" || state == "guided-five-full",
                                  tutorialIndependentWordFound: state == "tutorial-first-goal",
                                  activeGameID: arguments.contains("--atlas-both-resumes")
                                    ? UUID(uuidString: "00000000-0000-0000-0000-000000000017")
                                    : (state == "legacy-mission33"
                                    ? UUID(uuidString: "00000000-0000-0000-0000-000000000033")
                                    : (state == "current-mission33-filtered"
                                    ? UUID(uuidString: "00000000-0000-0000-0000-000000000034")
                                    : (state == "score-threshold"
                                    ? UUID(uuidString: "00000000-0000-0000-0000-000000000075") : nil))))
            if state == "legacy-unreachable-mission4" {
                progress.saveProgress(GameSnapshot(letters: letters, foundWords: foundWords,
                                                   validWords: words, score: fixtureScore, level: 1,
                                                   isLegacy: true, pathMode: .tutorial,
                                                   tutorialMission: .ditch,
                                                   activeGameID: UUID(uuidString: "00000000-0000-0000-0000-000000000004")))
            }
        }

        if state == "won-archive" {
            let examples: [(String, [Character], [String], [String], Int, String, Bool)] = [
                ("three-hidden", Array("кот"), ["кот", "ок", "то"], [], 15, "кот", false),
                ("five-solved", Array("карта"), ["карта", "ка", "ар", "рт", "та", "ат", "ра", "ак", "кр", "тр"],
                 ["карта", "ка", "ар", "рт", "та", "ат", "ра", "ак", "кр", "тр"], 100, "карта", true),
                ("five-solved-earlier", Array("арбуз"), ["арбуз", "ар", "бар", "аз", "ра"], ["арбуз"], 60, "арбуз", true),
                ("five-hidden", Array("сосна"), ["сосна", "сон", "нос", "сос", "нас"], ["сон", "нос"], 25, "сосна", false),
                ("seven-solved", Array("деревня"), ["деревня", "дерев", "дерн", "дер", "яд"], ["деревня"], 50, "деревня", true),
                ("nine-hidden", Array("мороженое"), ["мороженое", "море", "еж", "ром"], ["море"], 20, "мороженое", false)
            ]
            for (_, letters, words, found, score, seedWord, seedFound) in examples {
                progress.saveProgress(letters: letters, foundWords: found, validWords: words,
                                      score: score, level: 1, isLevelPassed: true,
                                      victoryRegistered: true, seedWord: seedWord,
                                      seedWordFound: seedFound)
            }
        }
        if state == "won-archive-revealed" {
            progress.saveProgress(GameSnapshot(letters: Array("арбуз"), foundWords: ["ар", "аз"],
                                               validWords: ["арбуз", "ар", "бар", "аз", "ра"],
                                               score: 40, level: 1, isSurrendered: true,
                                               isLevelPassed: true, victoryRegistered: true,
                                               seedWord: "арбуз", seedWordFound: false,
                                               activeGameID: UUID(uuidString: "00000000-0000-0000-0000-000000000613")))
            progress.saveProgress(GameSnapshot(letters: Array("сосна"), foundWords: ["сон", "нос"],
                                               validWords: ["сосна", "сон", "нос", "сос", "нас"],
                                               score: 25, level: 1, isLevelPassed: true,
                                               victoryRegistered: true, seedWord: "сосна",
                                               seedWordFound: false,
                                               activeGameID: UUID(uuidString: "00000000-0000-0000-0000-000000000614")))
        }

        let selectedCampaignMission = value("--atlas-campaign-mission").flatMap(Int.init)
            .flatMap(AtlasTutorialMission.init(rawValue:))
        if let selectedCampaignMission {
            AtlasTutorialMission.allCases.prefix(while: { $0 != selectedCampaignMission })
                .forEach { tutorial.complete($0) }
        }
        if state == "tutorial-campaign-complete" || state == "free-three-won"
            || state == "guided-five-goal" || state == "guided-five-full" {
            AtlasTutorialMission.allCases.forEach { tutorial.complete($0) }
        }
        if state == "tutorial-first-goal" || state == "tutorial-first-move"
            || state == "guided-five-goal" || state == "guided-five-full" {
            tutorial.beginTraining()
        }
        if arguments.contains("--atlas-both-resumes") {
            AtlasTutorialMission.allCases.prefix(5).forEach { tutorial.complete($0) }
            tutorial.beginTraining()
            let mission = AtlasTutorialMission.allCases[5]
            progress.saveProgress(letters: mission.letters, foundWords: [], validWords: mission.coreWords.sorted(),
                                  score: 0, level: 1, pathMode: .tutorial, tutorialMission: mission,
                                  activeGameID: UUID(uuidString: "00000000-0000-0000-0000-000000000016"))
        }

        if arguments.contains("--atlas-seed-found-word") {
            stats.registerFound(word: "дуб")
            stats.registerFound(word: "сосна")
        }

        if arguments.contains("--atlas-complete-3") { stats.registerJourneyVictory(chapterCount: 3) }
        if arguments.contains("--atlas-complete-5") { stats.registerJourneyVictory(chapterCount: 5) }

        if arguments.contains("--atlas-unlock-5") { journey.unlockNext(after: 3) }
        if arguments.contains("--atlas-unlock-7") {
            journey.unlockNext(after: 3)
            journey.unlockNext(after: 5)
        }
        if arguments.contains("--atlas-unlock-9") {
            journey.unlockNext(after: 3)
            journey.unlockNext(after: 5)
            journey.unlockNext(after: 7)
        }
        if state == "journey-full" || state == "journey-partial" {
            journey.unlockNext(after: count)
        }

        self.defaults = defaults
        self.suite = suite
        self.progress = progress
        self.settings = settings
        self.stats = stats
        self.journey = journey
        self.tutorial = tutorial
        self.largeText = arguments.contains("--atlas-large-text")
        switch value("--atlas-screen") ?? "game" {
        case "campaign-mission":
            initialPath = selectedCampaignMission.map { [.tutorialGame(mission: $0.rawValue)] } ?? []
        case "tutorial-campaign-complete":
            initialPath = [.tutorial, .tutorialGame(mission: AtlasTutorialMission.freeFlight.rawValue)]
        case "tutorial-first-goal", "tutorial-first-move":
            initialPath = [.tutorialGame(mission: AtlasTutorialMission.firstStars.rawValue)]
        case "guided-five-goal", "guided-five-full":
            initialPath = [.guidedFiveGame]
        case "free-three-won":
            initialPath = [.tutorial, .resumeGame(pathMode: .freeThree)]
        case "home", "legacy-mission33", "current-mission33-filtered":
            initialPath = []
        case "map":
            initialPath = [.journey]
        case "progress", "won-archive", "won-archive-revealed":
            initialPath = [.wonGames]
        default:
            initialPath = [.game(forceNewGame: false)]
        }
    }

    var body: some View {
        ContentView(progressManager: progress,
                    settingsManager: settings,
                    statsManager: stats,
                    journeyProgressManager: journey,
                    tutorialProgressManager: tutorial,
                    initialPath: initialPath)
            .dynamicTypeSize(largeText ? .accessibility3 : .large)
            .onDisappear { defaults.removePersistentDomain(forName: suite) }
    }
}
#endif
