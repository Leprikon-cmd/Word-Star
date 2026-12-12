import Testing
import Foundation
@testable import Word_Star

struct WS016ScorePresentationTests {
    @Test func legacyExplorerSeparatesSavedEarningsFromVictoryProgress() {
        let words = ["кот", "ток", "ок", "то"]
        let snapshot = GameSnapshot(
            letters: Array("коть"), foundWords: words, validWords: words,
            score: 40, level: 1, isLevelPassed: true, victoryRegistered: true,
            pathMode: .free
        )

        let presentation = snapshot.scorePresentation
        #expect(snapshot.score == 40)
        #expect(snapshot.boardMaximumStars == 20)
        #expect(presentation.earnedScore == 40)
        #expect(presentation.maximumEarnableScore == 20)
        #expect(presentation.victoryProgressScore == 20)
        #expect(presentation.victoryThreshold == 20)
        #expect(presentation.earnedLabel == "Заработано: 40")
        #expect(presentation.maximumLabel == "Максимум поля: 20")
        #expect(presentation.victoryProgressLabel == "К победе: 20 из 20")
    }

    @Test @MainActor func currentPartyUsesSameFieldMaximumAndKeepsBonusOutOfVictoryProgress() {
        let words = ["кот", "ток", "ок", "то"]
        let suite = "WordStar.WS016Score.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        progress.saveProgress(letters: Array("кот"), foundWords: ["кот"], validWords: words,
                              score: 15, level: 1, pathMode: .freeThree,
                              seedWord: "кот", seedWordFound: true)
        let current = GameViewModel(dictionaryManager: dictionary,
                                    generator: LetterSetGenerator(dictionary: dictionary),
                                    gameLogic: GameLogic(), progressManager: progress,
                                    statsManager: StatsManager(defaults: defaults),
                                    journeyProgressManager: JourneyProgressManager(defaults: defaults),
                                    resumeLegacyFreeThree: true)
        let archived = progress.loadProgress(pathMode: .freeThree)!

        #expect(current.scorePresentation.earnedScore == 15)
        #expect(current.scorePresentation.maximumEarnableScore == archived.boardMaximumStars)
        #expect(current.maximumStars == 50)
        #expect(current.scorePresentation.victoryProgressScore == 15)
        #expect(current.scorePresentation.victoryThreshold == 15)
        #expect(current.scorePresentation.victoryProgressLabel == "К победе: 15 из 15")
        #expect(current.scorePresentation.earnedLabel == "Заработано: 15")
    }

    @Test @MainActor func guidedFiveFullSetBonusIsIncludedInFieldMaximum() {
        let suite = "WordStar.WS016GuidedFiveScore.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let campaign = TutorialProgressManager(defaults: defaults)
        campaign.beginTraining()
        let set = AtlasFiveLetterIntroduction.makeSet(from: [])
        let found = ["об", "бот", "тот"]
        progress.saveProgress(letters: set.letters, foundWords: found, validWords: set.words.sorted(),
                              score: 15, level: 1, pathMode: .guidedFive, seedWord: "хобот",
                              seedWordFound: false, challengeBonusGranted: false,
                              tutorialGoalReached: true)
        let current = GameViewModel(dictionaryManager: dictionary,
                                    generator: LetterSetGenerator(dictionary: dictionary),
                                    gameLogic: GameLogic(), progressManager: progress,
                                    statsManager: StatsManager(defaults: defaults),
                                    journeyProgressManager: JourneyProgressManager(defaults: defaults),
                                    tutorialProgressManager: campaign,
                                    guidedFiveIntroduction: true)
        let archived = progress.loadProgress(pathMode: .guidedFive)!

        #expect(current.score == 15)
        #expect(current.maximumStars == 95)
        #expect(current.scorePresentation.maximumEarnableScore == 95)
        #expect(archived.boardMaximumStars == 95)
    }

    @Test func campaignArchiveUsesAuthoredMissionGoalsAcrossAllThirtyFiveMissions() {
        for mission in AtlasTutorialMission.allCases {
            let answer = mission.riddleAnswer ?? mission.coreWords.first ?? "сон"
            let words = Array(mission.coreWords.union([answer])).sorted()
            let completed = GameSnapshot(letters: mission.letters, foundWords: words, validWords: words,
                                         score: 500, level: mission.rawValue, isLevelPassed: true,
                                         victoryRegistered: true, pathMode: .tutorial,
                                         tutorialMission: mission)
            #expect(completed.scorePresentation.victoryProgressLabel == "Миссия пройдена",
                    "Mission \(mission.rawValue) must not show the ordinary free-play threshold")

            let inProgress = GameSnapshot(letters: mission.letters, foundWords: [], validWords: words,
                                          score: 0, level: mission.rawValue, pathMode: .tutorial,
                                          tutorialMission: mission)
            #expect(!inProgress.scorePresentation.victoryProgressLabel.contains("из 0"),
                    "Mission \(mission.rawValue) must not expose an ordinary zero threshold")
        }
    }

    @Test func campaignArchiveKeepsLegacyMissionThirtyThreeAnswerAndOlderMissionExamples() {
        let legacy33Words = ["заморозка", "замор", "мороз", "коза", "роза", "рак", "мак", "за", "но"]
        let legacy33 = GameSnapshot(letters: Array("заморозка"), foundWords: ["замор", "мороз", "коза"],
                                    validWords: legacy33Words, score: 20, level: 33,
                                    pathMode: .tutorial, tutorialMission: .mission33)
        #expect(legacy33.scorePresentation.victoryProgressLabel.contains("загадка не решена"))

        let cases: [(AtlasTutorialMission, [String], Int, String)] = [
            (.firstStars, ["сон"], 10, "До цели: 10/10 ★ · основные слова: 1/2"),
            (.ditch, ["ров"], 5, "До цели: 1/3 слов · 5/20 ★ · загадка решена"),
            (.mission06, ["цеп"], 5, "До цели: 1/5 слов · 5/45 ★ · загадка не решена"),
            (.mission16, ["деревня"], 20, "До цели: 1/7 слов · 20/90 ★ · загадка решена")
        ]
        for (mission, found, score, expected) in cases {
            let valid = Array(Set(mission.coreWords).union(found)).sorted()
            let snapshot = GameSnapshot(letters: mission.letters, foundWords: found, validWords: valid,
                                        score: score, level: mission.rawValue, pathMode: .tutorial,
                                        tutorialMission: mission)
            #expect(snapshot.scorePresentation.victoryProgressLabel == expected,
                    "Mission \(mission.rawValue) must show its campaign objective")
        }
    }

    @Test func sevenAndNineLetterFlightShowsBothConditionsAndSeparatesVictoryFromFullCollection() {
        let nine = Array("обскурант")
        let words = ["конкурсантка", "трататратата", "конструктор", "абстрактно",
                     "обскурант", "абстракт", "конкурс", "тракт", "контур"]
        let shortPool = ["абаба", "абабв", "абабг", "абабд", "абабе", "абабё", "абабж", "абаби",
                         "абабй", "абабк", "абабл", "абабм", "абабн", "абабо", "абабп", "абабр",
                         "абабс", "абабт"]
        let valid = words + shortPool
        let oneGoalFirst = GameSnapshot(letters: nine, foundWords: Array(words.prefix(4)), validWords: valid,
                                        score: 370, level: 1, pathMode: .free)
        #expect(oneGoalFirst.scorePresentation.victoryProgressLabel == "До победы: 4/9 слов · 350/350 ★")

        let wordsFirst = GameSnapshot(letters: nine, foundWords: Array(shortPool.prefix(9)), validWords: valid,
                                      score: 180, level: 1, pathMode: .free)
        #expect(wordsFirst.scorePresentation.victoryProgressLabel.contains("9/9 слов · 180/350 ★"))

        let won = GameSnapshot(letters: nine, foundWords: Array(words.prefix(9)), validWords: valid,
                               score: 350, level: 1, isLevelPassed: true, victoryRegistered: true,
                               pathMode: .free)
        #expect(won.scorePresentation.victoryProgressLabel == "Победа · 9/9 слов · 350/350 ★")
        #expect(!won.scorePresentation.victoryProgressLabel.contains("Все слова"))

        let seven = GameSnapshot(letters: Array("абонент"), foundWords: Array(words.prefix(4)),
                                 validWords: valid, score: 200, level: 1, pathMode: .free)
        #expect(seven.scorePresentation.victoryProgressLabel.contains("4/7 слов · 200/200 ★"))

        let sevenWordsFirst = GameSnapshot(letters: Array("абонент"), foundWords: Array(shortPool.prefix(7)),
                                           validWords: valid, score: 140, level: 1, pathMode: .free)
        #expect(sevenWordsFirst.scorePresentation.victoryProgressLabel.contains("7/7 слов · 140/200 ★"))
    }

    @Test func shortFreePlayRetainsItsScoreLabelAndUnattainableSaveAvoidsZeroGoal() {
        let short = GameSnapshot(letters: Array("карта"), foundWords: ["кар", "так"],
                                 validWords: ["карта", "кар", "так", "ар", "рак"], score: 10, level: 1, pathMode: .free)
        #expect(short.scorePresentation.victoryProgressLabel == "К победе: 10 из 20")

        let oldSave = GameSnapshot(letters: Array("деревня"), foundWords: ["дер"],
                                   validWords: ["деревня", "дер", "яд"], score: 0, level: 1,
                                   pathMode: .free)
        #expect(oldSave.scorePresentation.victoryProgressLabel == "Цель недостижима · найдено 1 из 3 слов")
        #expect(!oldSave.scorePresentation.victoryProgressLabel.contains("из 0"))
    }

}
