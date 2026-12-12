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

}
