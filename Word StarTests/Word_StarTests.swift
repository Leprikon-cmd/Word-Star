import Foundation
import Testing
@testable import Word_Star

struct Word_StarTests {
    @Test func legacyDictionaryAuthorSelectionMigratesWithoutAnEmptySourceSet() {
        #expect(SettingsManager.supportedAuthors == ["С. И. Ожегов", "А. П. Евгеньева", "В. И. Даль"])

        for legacyAuthors in [["нет"], ["нет", "С. И. Ожегов"]] {
            let (defaults, suite) = makeDefaults()
            defer { defaults.removePersistentDomain(forName: suite) }
            defaults.set(legacyAuthors, forKey: "enabledAuthors")
            let settings = SettingsManager(defaults: defaults)
            let expected: Set<String> = legacyAuthors == ["нет"]
                ? Set(SettingsManager.supportedAuthors)
                : ["С. И. Ожегов"]
            #expect(settings.enabledAuthors == expected)
            #expect(Set(defaults.stringArray(forKey: "enabledAuthors") ?? []) == expected)
            settings.setAuthor("нет", enabled: true)
            #expect(settings.enabledAuthors == expected)
        }

        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let cleanInstall = SettingsManager(defaults: defaults)
        #expect(cleanInstall.enabledAuthors == Set(SettingsManager.supportedAuthors))
    }

    @Test func dictionarySourceMigrationLeavesSavedWordsScoresAndHistoryUntouched() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(["нет"], forKey: "enabledAuthors")
        let settings = SettingsManager(defaults: defaults)
        let progress = GameProgressManager(defaults: defaults)
        let id = UUID(uuidString: "00000000-0000-0000-0000-000000000413")!
        let oldWords = ["абажурчик", "абажур", "жур"]
        let snapshot = GameSnapshot(letters: Array("абажурчик"), foundWords: ["абажурчик", "абажур"],
                                   validWords: oldWords, score: 175, level: 4, pathMode: .free,
                                   activeGameID: id)
        let archived = GameSnapshot(letters: Array("кот"), foundWords: ["кот", "то"],
                                    validWords: ["кот", "ток", "то"], score: 35, level: 2,
                                    victoryRegistered: true, activeGameID: UUID(uuidString: "00000000-0000-0000-0000-000000000414")!)
        progress.saveProgress(archived)
        progress.saveProgress(snapshot)

        _ = DictionaryManager(settings: settings, dictionaryURL: nil)
        let restoredProgress = GameProgressManager(defaults: defaults)
        let restored = try #require(restoredProgress.loadProgress())
        let restoredArchive = try #require(restoredProgress.wonGame(id: archived.activeGameID!))
        #expect(restored.validWords == oldWords)
        #expect(restored.foundWords == snapshot.foundWords)
        #expect(restored.score == 175)
        #expect(restoredArchive.validWords == archived.validWords)
        #expect(restoredArchive.score == 35)
        #expect(restoredArchive.foundWords == archived.foundWords)
    }

    @Test func gamePoolExcludesDashSpellingsButRetainsTheirDictionaryArticles() throws {
        #expect(!GameWordEligibility.isPlayable("баба-яга"))
        #expect(!GameWordEligibility.isPlayable("баба‑яга"))
        #expect(!GameWordEligibility.isPlayable("слово–слово"))
        #expect(GameWordEligibility.isPlayable("бабаяга"))

        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let dictionary = DictionaryManager(settings: SettingsManager(defaults: defaults),
                                           dictionaryURL: readOnlyDictionarySourceURL())
        let entries = dictionary.getWords()
        #expect(entries.contains("баба-яга"))
        #expect(entries.contains("бабаяга"))
        #expect(entries.filter { $0.contains("-") }.count == 403)
        #expect(dictionary.getDefinition(for: "баба-яга") != "Нет определения")
        #expect(dictionary.getDefinition(for: "бабаяга") != "Нет определения")
        let newGame = try #require(LetterSetGenerator.generateSet(from: entries, letterCount: 5))
        #expect(newGame.words.allSatisfy(GameWordEligibility.isPlayable))
        #expect(newGame.seedWord.map(GameWordEligibility.isPlayable) == true)
    }

    @Test func dictionaryGamePoolRequiresSignedSourceForTheF4Entries() throws {
        let authors = SettingsManager.supportedAuthors
        let sourcesByWord: [String: Set<String>] = [
            "вы": ["А. П. Евгеньева", "С. И. Ожегов", "В. И. Даль"],
            "на": ["А. П. Евгеньева"],
            "па": ["А. П. Евгеньева", "В. И. Даль"],
            "расшить": ["А. П. Евгеньева", "С. И. Ожегов", "В. И. Даль"],
            "сера": ["А. П. Евгеньева", "С. И. Ожегов", "В. И. Даль"],
            "тис": ["А. П. Евгеньева", "С. И. Ожегов", "В. И. Даль"],
            "трактат": ["А. П. Евгеньева", "С. И. Ожегов", "В. И. Даль"],
            "дневный": ["В. И. Даль"]
        ]
        let definitionCountsByWord: [String: [String: Int]] = [
            "вы": ["А. П. Евгеньева": 1, "С. И. Ожегов": 1, "В. И. Даль": 1],
            "на": ["А. П. Евгеньева": 3],
            "па": ["А. П. Евгеньева": 1, "В. И. Даль": 1],
            "расшить": ["А. П. Евгеньева": 1, "С. И. Ожегов": 1, "В. И. Даль": 1],
            "сера": ["А. П. Евгеньева": 1, "С. И. Ожегов": 1, "В. И. Даль": 1],
            "тис": ["А. П. Евгеньева": 1, "С. И. Ожегов": 1, "В. И. Даль": 1],
            "трактат": ["А. П. Евгеньева": 1, "С. И. Ожегов": 1, "В. И. Даль": 1],
            "дневный": ["В. И. Даль": 1]
        ]
        let dictionaryURL = readOnlyDictionarySourceURL()

        for mask in 1..<(1 << authors.count) {
            let enabled = Set(authors.enumerated().compactMap { index, author in
                mask & (1 << index) == 0 ? nil : author
            })
            let (defaults, suite) = makeDefaults()
            defer { defaults.removePersistentDomain(forName: suite) }
            defaults.set(Array(enabled), forKey: "enabledAuthors")
            let settings = SettingsManager(defaults: defaults)
            let dictionary = DictionaryManager(settings: settings, dictionaryURL: dictionaryURL)
            let gameWords = dictionary.getWords()

            for (word, signedSources) in sourcesByWord {
                let expectedSources = enabled.intersection(signedSources)
                #expect(gameWords.contains(word) == !expectedSources.isEmpty)
                let definition = dictionary.getDefinition(for: word, enabledAuthors: enabled)
                if expectedSources.isEmpty {
                    #expect(definition == "Нет определения")
                } else {
                    #expect(expectedSources.allSatisfy { definition.contains("/\($0)/") })
                }
                for author in authors {
                    let signatureCount = definition.components(separatedBy: "/\(author)/").count - 1
                    let expectedCount = expectedSources.contains(author)
                        ? definitionCountsByWord[word]?[author] ?? 0 : 0
                    #expect(signatureCount == expectedCount)
                }
            }
        }
    }

    @Test @MainActor func legacyMission33SaveCanContinueWithoutLosingItsScoreOrHistory() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        defaults.set(Array(1...33), forKey: "tutorial_constellation_missions_v3_v1")
        let campaign = TutorialProgressManager(defaults: defaults)
        let oldValid = ["заморозка", "замор", "мороз", "коза", "роза", "рак", "мак", "за", "но"]
        let oldFound = oldValid
        let id = UUID(uuidString: "00000000-0000-0000-0000-000000000433")!
        progress.saveProgress(GameSnapshot(letters: Array("заморозка"), foundWords: oldFound,
                                           validWords: oldValid, score: 147, level: 2,
                                           pathMode: .tutorial, tutorialMission: .mission33,
                                           activeGameID: id))

        let resumed = GameViewModel(dictionaryManager: dictionary,
                                    generator: LetterSetGenerator(dictionary: dictionary),
                                    gameLogic: GameLogic(), progressManager: progress,
                                    statsManager: StatsManager(defaults: defaults),
                                    journeyProgressManager: JourneyProgressManager(defaults: defaults),
                                    tutorialProgressManager: campaign, tutorialMission: .mission33)
        #expect(resumed.tutorialMission == .mission33)
        #expect(resumed.letters.sorted() == Array("заморозка").sorted())
        #expect(resumed.foundWords == oldFound)
        #expect(resumed.score == 147)
        #expect(resumed.tutorialGoalReached)
        #expect(campaign.completedMissions.contains(33))
        let saved = try #require(progress.loadProgress(pathMode: .tutorial))
        #expect(saved.validWords == oldValid)
        #expect(saved.score == 147)
        #expect(saved.activeGameID == id)
        #expect(AtlasTutorialMission.mission33.goalDescription(validWords: oldValid)
            .contains("Способ надолго сохранить продукты"))
        let unfinishedLegacy33 = GameSnapshot(letters: Array("заморозка"),
                                              foundWords: ["замор", "мороз", "коза"],
                                              validWords: oldValid, score: 85, level: 2,
                                              pathMode: .tutorial, tutorialMission: .mission33)
        #expect(unfinishedLegacy33.canResumeTutorial(.mission33))
        #expect(AtlasTutorialMission.mission33.reachabilityIssues(matchingWords: Set(oldValid)).isEmpty)
        let archived = GameSnapshot(letters: Array("заморозка"), foundWords: oldFound,
                                    validWords: oldValid, score: 147, level: 2, isSurrendered: true,
                                    pathMode: .tutorial, tutorialMission: .mission33)
        #expect(archived.matchesTutorialBoard(.mission33))
        #expect(archived.solvedSourceWord == "заморозка")
        #expect(archived.revealedSourceWord == "заморозка")
    }

    @Test func campaignReachabilityAuditFindsAllAnswersInFilteredGamePool() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: readOnlyDictionarySourceURL())
        let words = dictionary.getWords()
        var unreachableMissions: [Int] = []

        #expect(words.count == 111_312)
        for mission in AtlasTutorialMission.allCases {
            guard let set = AtlasTutorialMission.makeSet(for: mission, from: words) else {
                unreachableMissions.append(mission.rawValue)
                continue
            }
            #expect(mission.coreWords.isSubset(of: set.words))
            if mission == .firstStars {
                #expect(OrdinaryVictoryRules.baseScore(foundWords: mission.coreWords,
                                                       validWords: set.words) >= 10)
            } else {
                let answer = try #require(mission.riddleAnswer)
                #expect(set.words.contains(answer))
                let wordGoal = AtlasJourney.campaignWordGoal(mission.chapterLetterCount)
                let starGoal = AtlasJourney.campaignStarGoal(mission.chapterLetterCount)
                var selectedWords = [answer]
                var selectedStars = GameViewModel.stars(forLength: answer.count)
                let candidates = set.words.subtracting([answer]).sorted {
                    let left = GameViewModel.stars(forLength: $0.count)
                    let right = GameViewModel.stars(forLength: $1.count)
                    return left == right ? $0 < $1 : left > right
                }
                for word in candidates {
                    guard selectedWords.count < wordGoal || selectedStars < starGoal else { break }
                    selectedWords.append(word)
                    selectedStars += GameViewModel.stars(forLength: word.count)
                }
                #expect(selectedWords.count >= wordGoal, "Mission \(mission.rawValue) word goal")
                #expect(selectedStars >= starGoal, "Mission \(mission.rawValue) star goal")
            }
        }
        #expect(unreachableMissions.isEmpty, "Unreachable release dictionary missions: \(unreachableMissions)")
        let mission33 = AtlasTutorialMission.mission33
        #expect(mission33.riddleAnswer == "морозилка")
        #expect(mission33.record.clue == "Отделение холодильника, где лёд не тает.")
        let board = try #require(AtlasTutorialMission.makeSet(for: mission33, from: words))
        #expect(board.words.count == 363)
        #expect(OrdinaryVictoryRules.baseScore(foundWords: board.words, validWords: board.words) == 7785)
        #expect(AtlasJourney.campaignWordGoal(mission33.chapterLetterCount) == 9)
        #expect(AtlasJourney.campaignStarGoal(mission33.chapterLetterCount) == 125)
        #expect(board.words.allSatisfy(GameWordEligibility.isPlayable))
    }

    @Test func campaignReachabilityChecksAll245MissionAndAuthorCombinations() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: readOnlyDictionarySourceURL())
        let authors = SettingsManager.supportedAuthors
        var checked = 0

        for mask in 1..<(1 << authors.count) {
            settings.enabledAuthors = Set(authors.enumerated().compactMap { index, author in
                mask & (1 << index) == 0 ? nil : author
            })
            let words = dictionary.getWords()
            for mission in AtlasTutorialMission.allCases {
                checked += 1
                let matching = AtlasTutorialMission.matchingWords(for: mission, from: words)
                let issues = mission.reachabilityIssues(matchingWords: matching)
                if issues.isEmpty {
                    let set = try #require(AtlasTutorialMission.makeSet(for: mission, matchingWords: matching))
                    let allWordsScore = OrdinaryVictoryRules.baseScore(foundWords: set.words,
                                                                        validWords: set.words)
                    #expect(mission.meetsGoal(foundWords: Array(set.words), validWords: Array(set.words),
                                               score: allWordsScore, independentWordFound: true),
                            "Mission \(mission.rawValue), authors \(settings.enabledAuthors)")
                } else {
                    #expect(AtlasTutorialMission.makeSet(for: mission, matchingWords: matching) == nil,
                            "Mission \(mission.rawValue), authors \(settings.enabledAuthors)")
                }

                if settings.enabledAuthors == ["С. И. Ожегов"], mission == .ditch {
                    let answers = matching
                    #expect(answers == ["вор", "ров", "ор"])
                    #expect(OrdinaryVictoryRules.baseScore(foundWords: answers, validWords: answers) == 15)
                    #expect(AtlasJourney.campaignWordGoal(mission.chapterLetterCount) == 3)
                    #expect(issues.contains { $0.contains("15 из 20") })
                    #expect(!issues.contains { $0.contains("Доступно только") })
                }
            }
        }
        #expect(checked == 245)
    }

    @Test func campaignUnreachableRiddleReasonDoesNotRevealItsAnswer() {
        let mission = AtlasTutorialMission.ditch
        #expect(mission.riddleAnswer != nil)
        let availableWords: Set<String> = []
        let issues = mission.reachabilityIssues(matchingWords: availableWords).joined(separator: " ")

        #expect(issues.contains("нет подходящего ответа на загадку"))
        #expect(!issues.contains(mission.riddleAnswer ?? ""))
    }

    @Test @MainActor func unreachableCampaignReplacementKeepsSavedPartyUntilPreparationSucceeds() async throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        settings.enabledAuthors = ["С. И. Ожегов"]
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: readOnlyDictionarySourceURL())
        let progress = GameProgressManager(defaults: defaults)
        let savedID = UUID()
        let oldWords = ["вор", "ров", "ор"]
        progress.saveProgress(GameSnapshot(letters: Array("ров"), foundWords: ["ров"], validWords: oldWords,
                                           score: 5, level: 1, isLegacy: true, pathMode: .tutorial,
                                           tutorialMission: .ditch, activeGameID: savedID))
        let activeFreeID = UUID()
        progress.saveProgress(GameSnapshot(letters: Array("кот"), foundWords: ["то"],
                                           validWords: ["кот", "то", "ок"], score: 5, level: 2,
                                           activeGameID: activeFreeID))
        let model = GameViewModel(dictionaryManager: dictionary,
                                  generator: LetterSetGenerator(dictionary: dictionary),
                                  gameLogic: GameLogic(), progressManager: progress,
                                  statsManager: StatsManager(defaults: defaults),
                                  journeyProgressManager: JourneyProgressManager(defaults: defaults),
                                  tutorialProgressManager: TutorialProgressManager(defaults: defaults),
                                  tutorialMission: .ditch)

        #expect(model.tutorialRecoveryMessage?.contains("15 из 20") == true)
        #expect(!model.isLevelPassed)
        #expect(progress.loadProgress(pathMode: .tutorial)?.victoryRegistered == false)

        // Cancelling a replacement leaves the same party active and saved.
        model.resetGame()
        model.cancelPreparation()
        let savedAfterCancel = try #require(progress.loadProgress(pathMode: .tutorial))
        #expect(savedAfterCancel.activeGameID == savedID)
        #expect(savedAfterCancel.foundWords == ["ров"])
        #expect(savedAfterCancel.score == 5)

        model.resetGame()
        for _ in 0..<100 where model.isPreparing {
            try await Task.sleep(for: .milliseconds(20))
        }

        #expect(model.preparationFailed)
        #expect(model.preparationFailureMessage?.contains("15 из 20") == true)
        #expect(model.letters == Array("ров"))
        #expect(model.foundWords == ["ров"])
        let saved = try #require(progress.loadProgress(pathMode: .tutorial))
        #expect(saved.activeGameID == savedID)
        #expect(saved.letters == Array("ров"))
        #expect(saved.foundWords == ["ров"])
        #expect(saved.score == 5)

        // A second failed attempt also leaves the original intact.
        model.retryPreparation()
        for _ in 0..<100 where model.isPreparing {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(model.preparationFailed)
        let savedAfterRetry = try #require(progress.loadProgress(pathMode: .tutorial))
        #expect(savedAfterRetry.activeGameID == savedID)
        #expect(savedAfterRetry.foundWords == ["ров"])
        #expect(savedAfterRetry.score == 5)

        // A successful replacement uses current author settings, then replaces
        // the old snapshot while leaving the other active mode untouched.
        settings.enabledAuthors = Set(SettingsManager.supportedAuthors)
        model.retryPreparation()
        for _ in 0..<150 where model.isPreparing {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(!model.preparationFailed)
        #expect(model.tutorialRecoveryMessage == nil)
        let replacement = try #require(progress.loadProgress(pathMode: .tutorial))
        #expect(replacement.activeGameID != savedID)
        #expect(replacement.foundWords.isEmpty)
        #expect(replacement.score == 0)
        #expect(progress.loadProgress()?.activeGameID == activeFreeID)
    }

    @Test @MainActor func sixLegacyCampaignSnapshotsAreCheckedAgainstTheirStoredWordBanks() {
        let cases: [(Int, [String])] = [
            (4, ["вор", "ор", "ров"]),
            (4, ["во", "вор", "ров"]),
            (6, ["перец", "цеп", "цеце"]),
            (7, ["озеро", "ор"]),
            (7, ["ер", "зеро", "озеро", "ре"]),
            (8, ["веер", "ветер", "те", "тетерев"])
        ]

        for (missionNumber, oldWords) in cases {
            let (defaults, suite) = makeDefaults()
            defer { defaults.removePersistentDomain(forName: suite) }
            let settings = SettingsManager(defaults: defaults)
            settings.enabledAuthors = Set(SettingsManager.supportedAuthors)
            let dictionary = DictionaryManager(settings: settings, dictionaryURL: readOnlyDictionarySourceURL())
            let progress = GameProgressManager(defaults: defaults)
            let mission = AtlasTutorialMission(rawValue: missionNumber)!
            let score = OrdinaryVictoryRules.baseScore(foundWords: oldWords, validWords: oldWords)
            let snapshot = GameSnapshot(letters: mission.letters, foundWords: oldWords,
                                       validWords: oldWords, score: score, level: 1,
                                       isLegacy: true, pathMode: .tutorial,
                                       tutorialMission: mission, activeGameID: UUID())
            progress.saveProgress(snapshot)
            let model = GameViewModel(dictionaryManager: dictionary,
                                      generator: LetterSetGenerator(dictionary: dictionary),
                                      gameLogic: GameLogic(), progressManager: progress,
                                      statsManager: StatsManager(defaults: defaults),
                                      journeyProgressManager: JourneyProgressManager(defaults: defaults),
                                      tutorialProgressManager: TutorialProgressManager(defaults: defaults),
                                      tutorialMission: mission)

            #expect(snapshot.canResumeTutorial(mission), "Exhausted mission \(missionNumber) should remain openable")
            #expect(model.tutorialRecoveryMessage != nil,
                    "Mission \(missionNumber), stored words \(oldWords)")
            #expect(!model.isLevelPassed)
            #expect(progress.loadProgress(pathMode: .tutorial)?.victoryRegistered == false)
            #expect(progress.loadProgress(pathMode: .tutorial)?.score == score)
        }
    }

    @Test @MainActor func restoredMissionsThreeAndFiveDoNotRequireOptionalCoreWords() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        settings.enabledAuthors = Set(SettingsManager.supportedAuthors)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: readOnlyDictionarySourceURL())
        let wordPool = dictionary.getWords()

        for missionNumber in [3, 5] {
            let mission = AtlasTutorialMission(rawValue: missionNumber)!
            let matching = AtlasTutorialMission.matchingWords(for: mission, from: wordPool)
            let answer = try #require(mission.riddleAnswer(validWords: Array(matching)))
            let optionalCore = try #require(mission.coreWords.subtracting([answer]).first)
            let storedWords = matching.subtracting([optionalCore])
            let maximumStars = OrdinaryVictoryRules.baseScore(foundWords: storedWords,
                                                               validWords: storedWords)

            #expect(mission.meetsGoal(foundWords: Array(storedWords), validWords: Array(storedWords),
                                      score: maximumStars, independentWordFound: true))
            #expect(mission.reachabilityIssues(matchingWords: storedWords)
                .contains("Не хватает основных слов миссии."))
            #expect(mission.restoredSnapshotRecoveryIssues(matchingWords: storedWords).isEmpty)

            let found = Array(storedWords.subtracting([answer]).prefix(1))
            let snapshot = GameSnapshot(letters: mission.letters, foundWords: found,
                                       validWords: Array(storedWords), score: 0, level: 1,
                                       pathMode: .tutorial, tutorialMission: mission)
            let progress = GameProgressManager(defaults: defaults)
            progress.saveProgress(snapshot)
            let model = GameViewModel(dictionaryManager: dictionary,
                                      generator: LetterSetGenerator(dictionary: dictionary),
                                      gameLogic: GameLogic(), progressManager: progress,
                                      statsManager: StatsManager(defaults: defaults),
                                      journeyProgressManager: JourneyProgressManager(defaults: defaults),
                                      tutorialProgressManager: TutorialProgressManager(defaults: defaults),
                                      tutorialMission: mission)

            #expect(model.tutorialRecoveryMessage == nil,
                    "Restored mission \(missionNumber) can still meet its authored goal without \(optionalCore)")
        }
    }

    @Test func filteredDictionaryStillSupportsSevenAndNineLetterFreeFlightTargets() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let dictionary = DictionaryManager(settings: SettingsManager(defaults: defaults),
                                           dictionaryURL: readOnlyDictionarySourceURL())
        let words = dictionary.getWords()
        for (seed, target) in [("простак", 200), ("обскурант", 350)] {
            let matching = Set(words.filter {
                $0.count >= 2 && GameWordEligibility.isPlayable($0) && Set($0).isSubset(of: Set(seed))
            })
            #expect(matching.contains(seed))
            #expect(OrdinaryVictoryRules.threshold(words: matching,
                                                   letterCount: seed.count,
                                                   seedWord: seed) == target)
        }
    }

    @Test func allWordsCompletionUsesNormalizedNonemptyWordSetsAndOldFullArchivesRecover() throws {
        #expect(GameSnapshot.wordsAreComplete(found: ["КОТ", "кот ", " то ", "то"], valid: ["кот", "то"]))
        #expect(GameSnapshot.wordsAreComplete(found: ["ёлка"], valid: ["е\u{0308}лка"]))
        #expect(!GameSnapshot.wordsAreComplete(found: ["кот", "кот"], valid: ["кот", "то"]))
        #expect(!GameSnapshot.wordsAreComplete(found: ["кот"], valid: ["кот", "то"]))
        #expect(!GameSnapshot.wordsAreComplete(found: ["кот"], valid: []))

        let legacy = Data(#"{"letterStrings":["к","о","т"],"foundWords":["кот","то"],"validWords":["кот","то"],"score":20,"level":1,"postWinMode":"normal","isSurrendered":false,"isLevelPassed":true,"showWinDialog":false,"victoryRegistered":true,"isLegacy":false,"activeGameID":"00000000-0000-0000-0000-000000000013"}"#.utf8)
        let decoded = try JSONDecoder().decode(GameSnapshot.self, from: legacy)
        #expect(decoded.hasFoundAllWordsAchievement)
        #expect(decoded.activeGameID == UUID(uuidString: "00000000-0000-0000-0000-000000000013"))

        let surrendered = GameSnapshot(letters: Array("кот"), foundWords: ["кот"], validWords: ["кот", "то"],
                                       score: 5, level: 1, isSurrendered: true)
        #expect(!surrendered.hasFoundAllWordsAchievement)
    }

    @Test func surrenderedArchiveRevealsKnownSeedAndMatchingMissionAnswerOnly() {
        let seedRecord = GameSnapshot(letters: Array("карта"), foundWords: ["ка", "ар"],
                                      validWords: ["карта", "ка", "ар"], score: 10, level: 1,
                                      isSurrendered: true, seedWord: "карта", seedWordFound: false)
        #expect(seedRecord.solvedSourceWord == nil)
        #expect(seedRecord.archiveDisplaySourceWord == "карта")

        let missionRecord = GameSnapshot(letters: AtlasTutorialMission.firstStars.letters,
                                         foundWords: ["нос", "он"], validWords: ["сон", "нос", "он"],
                                         score: 10, level: 1, isSurrendered: true,
                                         pathMode: .tutorial, tutorialMission: .firstStars)
        #expect(missionRecord.solvedSourceWord == nil)
        #expect(missionRecord.archiveDisplaySourceWord == "сон")

        let unknownLegacy = GameSnapshot(letters: Array("дом"), foundWords: ["до"],
                                         validWords: ["дом", "до"], score: 5, level: 1,
                                         isSurrendered: true)
        #expect(unknownLegacy.archiveDisplaySourceWord == nil)
    }

    @Test @MainActor func findingLastWordArchivesOnceAndReentryDoesNotCelebrateAgain() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let progress = GameProgressManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: SettingsManager(defaults: defaults), dictionaryURL: nil)
        let stats = StatsManager(defaults: defaults)
        let journey = JourneyProgressManager(defaults: defaults)
        let id = UUID(uuidString: "00000000-0000-0000-0000-000000000113")!
        let old = GameSnapshot(letters: Array("кот"), foundWords: ["ок", "то"],
                              validWords: ["кот", "ок", "то"], score: 10, level: 1,
                              victoryRegistered: true, pathMode: .journey,
                              chapterLetterCount: 3, activeGameID: id)
        progress.saveProgress(old)
        let archived = try #require(progress.wonGame(id: id))
        let model = GameViewModel(dictionaryManager: dictionary, generator: LetterSetGenerator(dictionary: dictionary),
                                  gameLogic: GameLogic(), progressManager: progress, statsManager: stats,
                                  journeyProgressManager: journey, archivedSnapshot: archived)
        model.tryAddWord("кот")
        #expect(model.hasFoundAllValidWords)
        #expect(model.showAllWordsCelebration)
        #expect(progress.wonGames.count == 1)
        #expect(progress.wonGame(id: id)?.hasFoundAllWordsAchievement == true)

        let reopenedArchive = try #require(GameProgressManager(defaults: defaults).wonGame(id: id))
        let reopened = GameViewModel(dictionaryManager: dictionary, generator: LetterSetGenerator(dictionary: dictionary),
                                     gameLogic: GameLogic(), progressManager: GameProgressManager(defaults: defaults),
                                     statsManager: stats, journeyProgressManager: journey,
                                     archivedSnapshot: reopenedArchive)
        #expect(reopened.hasFoundAllValidWords)
        #expect(!reopened.showAllWordsCelebration)
        #expect(reopened.archiveStatusLabel == "Все слова")
        #expect(reopenedArchive.activeGameID == id)
    }

    @Test @MainActor func findingLastWordTogetherWithOrdinaryVictoryUsesOnlyVictoryDialog() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let progress = GameProgressManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: SettingsManager(defaults: defaults), dictionaryURL: nil)
        let id = UUID()
        progress.saveProgress(GameSnapshot(letters: Array("кот"), foundWords: ["ок", "то"],
                                           validWords: ["кот", "ок", "то"], score: 10, level: 1,
                                           activeGameID: id))
        let model = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        let points = (0..<3).map {
            AtlasTracePoint(normalized: CGPoint(x: 0.2 + Double($0) * 0.3, y: 0.5),
                            in: CGSize(width: 100, height: 100))
        }
        let trace = AtlasGestureTrace(word: "кот", visitedIndices: [0, 1, 2],
                                      letterPositions: points, pathPoints: points)
        model.tryAddWord("кот", gestureTrace: trace)
        #expect(model.hasFoundAllValidWords)
        #expect(model.showWinDialog)
        #expect(!model.showAllWordsCelebration)
        #expect(progress.wonGames.count == 1)
        #expect(progress.wonGames[0].hasFoundAllWordsAchievement)
        #expect(progress.wonGames[0].activeGameID == id)
        #expect(progress.wonGames[0].gestureTraces == [trace])
    }

    @Test @MainActor func completedPartyCannotBeConvertedToSurrender() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let progress = GameProgressManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: SettingsManager(defaults: defaults), dictionaryURL: nil)
        let id = UUID(uuidString: "00000000-0000-0000-0000-000000000313")!
        progress.saveProgress(GameSnapshot(letters: Array("кот"), foundWords: ["кот", "то", "ок", "кот "],
                                           validWords: ["кот", "то", "ок"], score: 20, level: 1,
                                           isLevelPassed: true, victoryRegistered: true, activeGameID: id))
        let model = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        #expect(model.hasFoundAllValidWords)
        #expect(model.remainingValidWordCount == 0)
        model.surrender()
        #expect(!model.isSurrendered)
        #expect(progress.wonGame(id: id)?.isSurrendered == false)
        #expect(progress.wonGame(id: id)?.hasFoundAllWordsAchievement == true)
    }

    @Test @MainActor func surrenderAfterVictoryPreservesAnswersWithoutInventingFullSetAchievement() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let progress = GameProgressManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: SettingsManager(defaults: defaults), dictionaryURL: nil)
        let id = UUID(uuidString: "00000000-0000-0000-0000-000000000213")!
        progress.saveProgress(GameSnapshot(letters: Array("кот"), foundWords: ["ок"],
                                           validWords: ["кот", "ок", "то"], score: 5, level: 1,
                                           victoryRegistered: true, activeGameID: id))
        let archived = try #require(progress.wonGame(id: id))
        let model = GameViewModel(dictionaryManager: dictionary, generator: LetterSetGenerator(dictionary: dictionary),
                                  gameLogic: GameLogic(), progressManager: progress,
                                  statsManager: StatsManager(defaults: defaults),
                                  journeyProgressManager: JourneyProgressManager(defaults: defaults),
                                  archivedSnapshot: archived)
        model.surrender()
        let surrendered = try #require(progress.wonGame(id: id))
        #expect(surrendered.isSurrendered)
        #expect(surrendered.foundWords == ["ок"])
        #expect(!surrendered.hasFoundAllWordsAchievement)
        #expect(model.archiveStatusLabel == "Ответы раскрыты")
        #expect(!model.showAllWordsCelebration)
    }

    private func supportingFiveLetterWords(for answer: String, count: Int) -> Set<String> {
        var candidates = Set<String>()
        func build(_ prefix: [Character], _ remaining: [Character]) {
            if prefix.count == 5 {
                candidates.insert(String(prefix))
                return
            }
            for index in remaining.indices {
                var tail = remaining
                let letter = tail.remove(at: index)
                build(prefix + [letter], tail)
            }
        }
        build([], Array(Set(answer)).sorted())
        return Set(candidates.sorted().prefix(count))
    }

    private func readOnlyDictionarySourceURL() -> URL {
        let projectRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return projectRoot.appendingPathComponent("Word Star/dictionary.json")
    }

    private func makeReadOnlyDictionaryFixture(alphabets: [[Character]]) throws -> URL {
        let source = readOnlyDictionarySourceURL()
        let allItems = try JSONDecoder().decode([DictionaryItem].self, from: Data(contentsOf: source))
        let authors = Set(SettingsManager.supportedAuthors)
        let allowedAlphabets = alphabets.map(Set.init)
        let filtered = allItems.filter { item in
            let word = item.word.lowercased()
            let itemAuthors = item.author.components(separatedBy: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }
            guard !itemAuthors.contains("нет") else { return false }
            guard itemAuthors.contains(where: authors.contains), word.count >= 2,
                  GameWordEligibility.isPlayable(word) else { return false }
            let symbols = Set(word)
            return allowedAlphabets.contains { symbols.isSubset(of: $0) }
        }
        let fixture = FileManager.default.temporaryDirectory
            .appendingPathComponent("WordStar.WS007.Missions.\(UUID().uuidString).json")
        try JSONEncoder().encode(filtered).write(to: fixture, options: .atomic)
        return fixture
    }

    @Test func denseLetterTargetsGrowOnlyForSevenAndNineAndPickTheNearestCenter() {
        for count in [3, 5] {
            let geometry = AtlasBoardGeometry(size: CGSize(width: 220, height: 220), count: count)
            #expect(geometry.targetDiameter == 52)
            #expect(geometry.hitRadius == 26)
            #expect(geometry.points[0].y == 42)
        }

        for count in [7, 9] {
            let geometry = AtlasBoardGeometry(size: CGSize(width: 220, height: 220), count: count)
            #expect(geometry.targetDiameter == 59)
            #expect(geometry.hitRadius == 29.5)
            let centers = geometry.points
            let a = centers[0]
            let bIndex = 1
            let b = centers[bIndex]
            let dx = b.x - a.x
            let dy = b.y - a.y
            let separation = hypot(dx, dy)
            let edgeAlongA = CGPoint(x: a.x - dy / separation * 29,
                                     y: a.y + dx / separation * 29)
            #expect(geometry.nearest(to: edgeAlongA) == 0)
            if count == 9 {
                let midpoint = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
                let towardB = CGPoint(x: midpoint.x + dx / 100,
                                      y: midpoint.y + dy / 100)
                let towardA = CGPoint(x: midpoint.x - dx / 100,
                                      y: midpoint.y - dy / 100)
                #expect(geometry.nearest(to: towardB) == bIndex)
                #expect(geometry.nearest(to: towardA) == 0)
            }
        }
    }

    @Test func nineLetterCircleExpandsWithoutChangingTargetsOrSevenLetterGeometry() {
        for side in [CGFloat(240), CGFloat(281)] {
            let nine = AtlasBoardGeometry(size: CGSize(width: side, height: side), count: 9)
            let seven = AtlasBoardGeometry(size: CGSize(width: side, height: side), count: 7)
            let baselineRadius = side / 2 - 29.5 - 2
            let expandedRadius = baselineRadius + 6
            #expect(nine.targetDiameter == 59)
            #expect(nine.hitRadius == 29.5)
            #expect(nine.gestureOutset == 6)
            #expect(seven.targetDiameter == 59)
            #expect(seven.hitRadius == 29.5)
            #expect(seven.gestureOutset == 0)

            let maximumChord: (AtlasBoardGeometry) -> CGFloat = { geometry in
                geometry.points.indices.flatMap { first in
                    geometry.points.indices.dropFirst(first + 1).map { second in
                        hypot(geometry.points[first].x - geometry.points[second].x,
                              geometry.points[first].y - geometry.points[second].y)
                    }
                }.max() ?? 0
            }
            #expect(abs(maximumChord(nine) - 2 * expandedRadius * CGFloat(cos(Double.pi / 18))) < 0.001)
            #expect(abs(maximumChord(seven) - 2 * baselineRadius * CGFloat(cos(Double.pi / 14))) < 0.001)

            let inside = CGPoint(x: nine.points[0].x, y: nine.points[0].y - 29.4)
            let outside = CGPoint(x: nine.points[0].x, y: nine.points[0].y - 29.6)
            #expect(nine.nearest(to: inside) == 0)
            #expect(nine.nearest(to: outside) == nil)
        }
    }

    @Test func fixtureGeneratorMeetsEachChapterGoal() {
        let alphabet = Array("абвгдежзи")
        for count in AtlasJourney.chapterCounts {
            let symbols = Array(alphabet.prefix(count))
            var words = Set([String(symbols)])
            for first in symbols.indices {
                for second in symbols.indices where second > first {
                    words.insert(String([symbols[first], symbols[second]]))
                }
            }
            if count == 7 { words.formUnion(supportingFiveLetterWords(for: String(symbols), count: 10)) }
            if count == 9 { words.formUnion(supportingFiveLetterWords(for: String(symbols), count: 18)) }

            let set = LetterSetGenerator.generateSet(from: words, letterCount: count)
            #expect(set != nil)
            #expect(set?.letters.count == count)
            #expect((set?.words.filter { $0.count >= 2 }.count ?? 0) >= count)
            #expect(set?.words.contains(where: { $0.count >= count }) == true)
            if let set {
                #expect(OrdinaryVictoryRules.threshold(words: set.words, letterCount: count,
                                                       seedWord: set.seedWord) > 0)
            }
        }
    }

    @Test func generatorCarriesExactBaseWordAsSeed() {
        let set = LetterSetGenerator.generateSet(from: ["кот", "ко", "ок", "то"], letterCount: 3)
        #expect(set?.seedWord == "кот")
        #expect(set?.letters == Array("кот"))
    }

    @Test func sevenAndNineLetterGeneratorSeparatesSeedFromEveryPhysicalReading() {
        for answer in ["деревня", "мороженое"] {
            let symbols = Array(answer)
            var words: Set<String> = [answer]
            for first in symbols.indices {
                for second in symbols.indices where second != first {
                    words.insert(String([symbols[first], symbols[second]]))
                }
            }
            words.formUnion(supportingFiveLetterWords(for: answer, count: answer.count == 7 ? 10 : 18))
            let set = LetterSetGenerator.generateSet(from: words, letterCount: answer.count)
            #expect(set?.seedWord == answer)
            #expect(set?.letters.count == answer.count)
            #expect(set?.letters.sorted() == symbols.sorted())
            if let letters = set?.letters {
                #expect(!AtlasBoardGeometry.readsAnswerAroundBoard(answer, letters: letters))
            }
        }
    }

    @Test func generatorSkipsSevenAndNineLetterSeedsWithNoSafePermutation() {
        struct Seeded: RandomNumberGenerator {
            var state: UInt64
            mutating func next() -> UInt64 {
                state = state &* 6364136223846793005 &+ 1442695040888963407
                return state
            }
        }

        for answer in ["деревня", "мороженое"] {
            let count = answer.count
            let impossible = String(repeating: "а", count: count)
            var words: Set<String> = [impossible, answer]
            for length in 2...(count + 1) { words.insert(String(repeating: "а", count: length)) }
            let symbols = Array(answer)
            for first in symbols.indices {
                for second in symbols.indices where second != first {
                    words.insert(String([symbols[first], symbols[second]]))
                }
            }
            words.formUnion(supportingFiveLetterWords(for: answer, count: count == 7 ? 10 : 18))

            var impossibleRandom = Seeded(state: 17)
            #expect(AtlasBoardGeometry.safeRandomLayout(letters: Array(impossible), answer: impossible,
                                                         using: &impossibleRandom) == nil)
            let candidateOrder = [impossible, answer].sorted()
            let seed = (0..<128).first { value in
                var random = Seeded(state: UInt64(value))
                return candidateOrder.shuffled(using: &random).first == impossible
            }
            #expect(seed != nil)
            var random = Seeded(state: UInt64(seed ?? 0))
            let set = LetterSetGenerator.generateSet(from: words, letterCount: count, using: &random)
            #expect(set?.seedWord == answer)
            #expect(set?.letters.sorted() == symbols.sorted())
            if let letters = set?.letters {
                #expect(!AtlasBoardGeometry.readsAnswerAroundBoard(answer, letters: letters))
            }
        }
    }

    @Test func savedSevenAndNineLetterLayoutsAreCorrectedOnceAndKeepProgress() throws {
        for answer in ["деревня", "мороженое"] {
            let (defaults, suite) = makeDefaults()
            defer { defaults.removePersistentDomain(forName: suite) }
            let settings = SettingsManager(defaults: defaults)
            let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
            let progress = GameProgressManager(defaults: defaults)
            let companion = String(Array(answer).dropFirst())
            progress.saveProgress(letters: Array(answer), foundWords: [companion],
                                  validWords: [answer, companion], score: 73, level: 4,
                                  seedWord: answer, seedWordFound: false)

            let resumed = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
            let corrected = try #require(progress.loadProgress())
            #expect(resumed.letters.count == answer.count)
            #expect(resumed.letters.sorted() == Array(answer).sorted())
            #expect(!AtlasBoardGeometry.readsAnswerAroundBoard(answer, letters: resumed.letters))
            #expect(corrected.letters == resumed.letters)
            #expect(corrected.foundWords == [companion])
            #expect(corrected.score == 73)
            #expect(corrected.level == 4)
            #expect(corrected.seedWord == answer)

            let reopened = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
            #expect(reopened.letters == resumed.letters)
            #expect(progress.loadProgress()?.letters == resumed.letters)
            #expect(progress.loadProgress()?.score == 73)
            #expect(progress.loadProgress()?.foundWords == [companion])
        }
    }

    @Test func campaignSavedSevenAndNineLetterAnswersComeFromTheirMission() throws {
        for mission in [AtlasTutorialMission.mission16, .mission26] {
            let (defaults, suite) = makeDefaults()
            defer { defaults.removePersistentDomain(forName: suite) }
            let settings = SettingsManager(defaults: defaults)
            let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
            let progress = GameProgressManager(defaults: defaults)
            let answer = try #require(mission.riddleAnswer)
            let found = String(Array(answer).dropLast())
            progress.saveProgress(letters: Array(answer), foundWords: [found],
                                  validWords: [answer, found], score: 41, level: 2,
                                  pathMode: .tutorial, tutorialMission: mission)

            let resumed = GameViewModel(dictionaryManager: dictionary,
                                        generator: LetterSetGenerator(dictionary: dictionary),
                                        gameLogic: GameLogic(), progressManager: progress,
                                        statsManager: StatsManager(defaults: defaults),
                                        journeyProgressManager: JourneyProgressManager(defaults: defaults),
                                        tutorialProgressManager: TutorialProgressManager(defaults: defaults),
                                        tutorialMission: mission)
            #expect(resumed.letters.count == mission.chapterLetterCount)
            #expect(!AtlasBoardGeometry.readsAnswerAroundBoard(answer, letters: resumed.letters))
            #expect(progress.loadProgress(pathMode: .tutorial)?.score == 41)
            #expect(progress.loadProgress(pathMode: .tutorial)?.foundWords == [found])
            #expect(progress.loadProgress(pathMode: .tutorial)?.tutorialMission == mission)
        }
    }

    @Test func correctedJourneyLayoutRetainsItsConstellationHistoryAndMissionState() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let answer = "деревня"
        let size = CGSize(width: 500, height: 500)
        let geometry = AtlasBoardGeometry(size: size, count: answer.count)
        let positions = geometry.points.map { AtlasTracePoint(normalized: $0, in: size) }
        let trace = AtlasGestureTrace(word: "дерев", visitedIndices: [0, 1, 2, 3, 4],
                                      letterPositions: positions, pathPoints: Array(positions.prefix(5)))
        progress.saveProgress(letters: Array(answer), foundWords: ["дерев"],
                              validWords: [answer, "дерев"], score: 88, level: 3,
                              postWinMode: .challenge, isSurrendered: true,
                              isLevelPassed: true, showWinDialog: true, victoryRegistered: true,
                              gestureTraces: [trace],
                              pathMode: .journey, chapterLetterCount: 7,
                              seedWord: answer, seedWordFound: true, challengeBonusGranted: true)
        let model = GameViewModel(dictionaryManager: dictionary,
                                  generator: LetterSetGenerator(dictionary: dictionary),
                                  gameLogic: GameLogic(), journeyChapterLetterCount: 7,
                                  progressManager: progress,
                                  statsManager: StatsManager(defaults: defaults),
                                  journeyProgressManager: JourneyProgressManager(defaults: defaults))

        let corrected = try #require(progress.loadProgress(pathMode: .journey))
        #expect(!AtlasBoardGeometry.readsAnswerAroundBoard(answer, letters: model.letters))
        #expect(corrected.letters == model.letters)
        #expect(corrected.gestureTraces == [trace])
        #expect(corrected.pathMode == .journey)
        #expect(corrected.chapterLetterCount == 7)
        #expect(corrected.isLevelPassed)
        #expect(corrected.showWinDialog)
        #expect(corrected.isSurrendered)
        #expect(corrected.postWinMode == .challenge)
        #expect(corrected.victoryRegistered)
        #expect(corrected.score == 88)
        #expect(corrected.foundWords == ["дерев"])
        #expect(corrected.seedWord == answer)
        #expect(corrected.seedWordFound == true)
        #expect(corrected.challengeBonusGranted == true)
        #expect(corrected.isLegacy == false)
    }

    @Test func savedSafeLayoutAndAmbiguousSeedlessLegacyLayoutRemainUntouched() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let safe = Array("недерев")
        progress.saveProgress(letters: safe, foundWords: [], validWords: ["деревня", "деревье"],
                              score: 8, level: 1)
        let before = try #require(progress.loadProgress())
        _ = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        let after = try #require(progress.loadProgress())
        #expect(after.letters == before.letters)
        #expect(after.score == before.score)

        let ambiguous = Array("деревня")
        progress.saveProgress(letters: ambiguous, foundWords: [],
                              validWords: ["деревня", "древеня"], score: 9, level: 1)
        _ = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        #expect(progress.loadProgress()?.letters == ambiguous)
        #expect(progress.loadProgress()?.score == 9)
    }

    @Test func seedlessLegacySevenLetterSaveUsesItsUniqueExactValidWord() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let answer = "деревня"
        progress.saveProgress(letters: Array(answer), foundWords: ["дерев"],
                              validWords: [answer, "дерев"], score: 12, level: 1)

        _ = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        let saved = progress.loadProgress()
        #expect(saved?.letters.count == 7)
        #expect(saved?.letters.sorted() == Array(answer).sorted())
        #expect(!AtlasBoardGeometry.readsAnswerAroundBoard(answer, letters: saved?.letters ?? []))
        #expect(saved?.score == 12)
        #expect(saved?.foundWords == ["дерев"])
    }

    @Test func correctedLegacySnapshotKeepsItsCompletionMigrationFlags() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let answer = "деревня"
        let found = [answer, "машина", "дорога", "молоко", "корона"]
        defaults.set(Array(answer).map(String.init), forKey: "progress_letters")
        defaults.set(found, forKey: "progress_foundWords")
        defaults.set(found, forKey: "progress_validWords")
        defaults.set(125, forKey: "progress_score")
        defaults.set(3, forKey: "progress_level")
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)

        _ = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        let saved = progress.loadProgress()
        #expect(saved?.letters.count == 7)
        #expect(saved?.letters.sorted() == Array(answer).sorted())
        #expect(!AtlasBoardGeometry.readsAnswerAroundBoard(answer, letters: saved?.letters ?? []))
        #expect(saved?.foundWords == found)
        #expect(saved?.score == 125)
        #expect(saved?.level == 3)
        #expect(saved?.isLevelPassed == true)
        #expect(saved?.victoryRegistered == true)
        #expect(saved?.isLegacy == false)
    }

    @Test func constellationGeometryUsesVisitedCentersAndKeepsReturns() {
        let p0 = AtlasTracePoint(normalized: CGPoint(x: 0.1, y: 0.2), in: CGSize(width: 1, height: 1))
        let p1 = AtlasTracePoint(normalized: CGPoint(x: 0.8, y: 0.3), in: CGSize(width: 1, height: 1))
        let p2 = AtlasTracePoint(normalized: CGPoint(x: 0.4, y: 0.9), in: CGSize(width: 1, height: 1))
        let trace = AtlasGestureTrace(word: "кок", visitedIndices: [0, 0, 1, 0],
                                      letterPositions: [p0, p1, p2],
                                      pathPoints: [p0, p2, p2, p1, p0])

        #expect(trace.constellationSegments == [
            AtlasTraceSegment(start: p0, end: p1),
            AtlasTraceSegment(start: p1, end: p0)
        ])
        #expect(trace.uniqueVisitedIndices == [0, 1])
    }

    @Test func firstStarsTriangleGeometryKeepsTheDemonstratedRoute() {
        let geometry = AtlasBoardGeometry(size: CGSize(width: 260, height: 260), count: 3)
        let points = geometry.points
        #expect(points[0].y < points[1].y)
        #expect(abs(points[1].y - points[2].y) < 1)
        #expect(points[2].x < points[0].x && points[0].x < points[1].x)
        var selection = AtlasGestureSelection()
        let letters = AtlasTutorialMission.firstStars.letters
        let route = points.compactMap { selection.visit(geometry.nearest(to: $0)).map { letters[$0] } }
        #expect(String(route) == "сон")
        #expect(selection.visit(2) == nil)
        #expect(selection.indices == [0, 1, 2])
    }

    @Test func staleTutorialFlagsCannotCompleteAnUnfinishedPartyAndRevealDoesNotGrantCredit() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let progress = GameProgressManager(defaults: defaults)
        let campaign = TutorialProgressManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: SettingsManager(defaults: defaults), dictionaryURL: nil)
        let layout = Array("нос")
        progress.saveProgress(letters: layout, foundWords: ["сон"], validWords: ["сон", "нос"],
                              score: 999, level: 1, isLevelPassed: true, showWinDialog: true,
                              victoryRegistered: true, pathMode: .tutorial, tutorialMission: .firstStars,
                              tutorialGoalReached: true)
        let model = GameViewModel(dictionaryManager: dictionary, generator: LetterSetGenerator(dictionary: dictionary),
                                  gameLogic: GameLogic(), progressManager: progress,
                                  statsManager: StatsManager(defaults: defaults),
                                  journeyProgressManager: JourneyProgressManager(defaults: defaults),
                                  tutorialProgressManager: campaign, tutorialMission: .firstStars)
        #expect(!model.tutorialGoalReached)
        #expect(!model.showWinDialog)
        model.finishTutorialStage()
        model.surrender()
        #expect(campaign.openMission == .firstStars)
        #expect(!model.hasRecordedTutorialVictory)
        let saved = try #require(progress.loadProgress(pathMode: .tutorial))
        #expect(saved.matchesTutorialBoard(.firstStars))
        #expect(saved.letters == layout)
        #expect(saved.foundWords == ["сон"])
        #expect(saved.score == 999)
        #expect(saved.isSurrendered)
    }

    @Test func campaignLayoutsAvoidReadableCircularAnswersForEveryMission() {
        struct Seeded: RandomNumberGenerator {
            var state: UInt64
            mutating func next() -> UInt64 {
                state = state &* 6364136223846793005 &+ 1442695040888963407
                return state
            }
        }

        for mission in AtlasTutorialMission.allCases {
            var seen = Set<String>()
            let answer = mission.riddleAnswer ?? String(mission.letters)
            for seed in 0..<16 {
                var random = Seeded(state: UInt64(seed))
                let tiles = mission.shuffledBoard(using: &random)
                seen.insert(String(tiles))
                #expect(tiles.sorted() == mission.letters.sorted())
                let clockwise = AtlasBoardGeometry.clockwiseIndices(count: tiles.count).map { tiles[$0] }
                #expect(!AtlasTutorialMission.readsAroundCircle(answer, from: clockwise))
                if tiles.count >= 5 {
                    #expect(!AtlasTutorialMission.readsAroundCircle(answer, from: Array(clockwise.reversed())))
                }
            }
            #expect(seen.count > 1)
        }
    }

    @Test func triangleVertexRouteCanCompleteLongCampaignAnswer() throws {
        let mission = AtlasTutorialMission.arch
        let geometry = AtlasBoardGeometry(size: CGSize(width: 300, height: 300), count: 3)
        #expect(geometry.points.count == 3)
        // Model the vertex visits from a continuous triangle path A → R → K → A.
        let route = [0, 1, 2, 0]
        var selection = AtlasGestureSelection()
        let characters = route.compactMap { selection.visit($0).map { mission.letters[$0] } }
        let word = String(characters)
        #expect(word == "арка")
        let set = try #require(AtlasTutorialMission.makeSet(for: mission, from: [word, "рак", "кара"]))
        #expect(set.words.contains(word))

        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let campaign = TutorialProgressManager(defaults: defaults)
        progress.saveProgress(letters: set.letters, foundWords: [], validWords: set.words.sorted(), score: 0,
                              level: 1, pathMode: .tutorial, tutorialMission: mission)
        let viewModel = GameViewModel(dictionaryManager: dictionary,
                                      generator: LetterSetGenerator(dictionary: dictionary),
                                      gameLogic: GameLogic(), progressManager: progress,
                                      statsManager: StatsManager(defaults: defaults),
                                      journeyProgressManager: JourneyProgressManager(defaults: defaults),
                                      tutorialProgressManager: campaign, tutorialMission: mission)
        viewModel.tryAddWord(word)
        #expect(viewModel.foundWords == [word])
        #expect(!viewModel.tutorialGoalReached)
        viewModel.tryAddWord("рак")
        #expect(!viewModel.tutorialGoalReached)
        viewModel.tryAddWord("кара")
        #expect(viewModel.tutorialGoalReached)
    }

    @Test func threeLetterMissionTwoStillRejectsItsClockwiseReadyAnswer() {
        struct Seeded: RandomNumberGenerator {
            var state: UInt64
            mutating func next() -> UInt64 {
                state = state &* 6364136223846793005 &+ 1442695040888963407
                return state
            }
        }
        let mission = AtlasTutorialMission.arch
        let answer = "арка"
        #expect(AtlasBoardGeometry.readsAroundCircle(answer, from: Array("арк")))
        #expect(AtlasBoardGeometry.readsAnswerAroundBoard(answer, letters: Array("арк"), checksReverse: false))

        for seed in 0..<32 {
            var random = Seeded(state: UInt64(seed))
            let letters = mission.shuffledBoard(using: &random)
            let clockwise = AtlasBoardGeometry.clockwiseIndices(count: letters.count).map { letters[$0] }
            #expect(letters.sorted() == mission.letters.sorted())
            #expect(!AtlasTutorialMission.readsAroundCircle(answer, from: clockwise))
        }
    }

    @Test func corruptVisitedIndexBreaksDirectRouteWithoutInventingNodes() {
        let positions = (0..<3).map { AtlasTracePoint(normalized: CGPoint(x: 0.2 + Double($0) * 0.3, y: 0.5),
                                                       in: CGSize(width: 1, height: 1)) }
        let trace = AtlasGestureTrace(word: "кот", visitedIndices: [0, 1, 9, 2],
                                      letterPositions: positions,
                                      pathPoints: Array(positions.reversed()))

        #expect(trace.constellationSegments == [AtlasTraceSegment(start: positions[0], end: positions[1])])
        #expect(trace.uniqueVisitedIndices == [0, 1, 2])
    }

    @Test @MainActor func acceptedWordPersistsItsGestureAtomicallyAndRejectsBadOrDuplicateInput() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let activeID = UUID(uuidString: "00000000-0000-0000-0000-000000000417")!
        progress.saveProgress(letters: Array("кот"), foundWords: [], validWords: ["кот", "ок", "то"],
                              score: 0, level: 1, activeGameID: activeID)
        let vm = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        let points = (0..<2).map {
            AtlasTracePoint(normalized: CGPoint(x: 0.2 + Double($0) * 0.3, y: 0.5),
                            in: CGSize(width: 100, height: 100))
        }
        let trace = AtlasGestureTrace(word: "ок", visitedIndices: [0, 1],
                                      letterPositions: points, pathPoints: points)

        vm.tryAddWord("ок", gestureTrace: trace)

        let saved = try #require(progress.loadProgress())
        #expect(saved.activeGameID == activeID)
        #expect(saved.letters == Array("кот"))
        #expect(Set(saved.validWords) == Set(["кот", "ок", "то"]))
        #expect(saved.foundWords == ["ок"])
        #expect(saved.score == 5)
        #expect(saved.level == 1)
        #expect(saved.pathMode == nil)
        #expect(saved.gestureTraces == [trace])

        let mismatchedTrace = AtlasGestureTrace(word: "то", visitedIndices: [1, 2],
                                                letterPositions: points, pathPoints: points)
        vm.tryAddWord("абв", gestureTrace: AtlasGestureTrace(word: "абв", visitedIndices: [0],
                                                              letterPositions: points, pathPoints: points))
        vm.tryAddWord("ок", gestureTrace: mismatchedTrace)
        let afterRejectedInputs = try #require(progress.loadProgress())
        #expect(afterRejectedInputs.foundWords == ["ок"])
        #expect(afterRejectedInputs.score == 5)
        #expect(afterRejectedInputs.gestureTraces == [trace])

        let plainSuite = "WordStar.UnitTest.PlainInput.\(UUID().uuidString)"
        let plainDefaults = UserDefaults(suiteName: plainSuite)!
        defer { plainDefaults.removePersistentDomain(forName: plainSuite) }
        let plainProgress = GameProgressManager(defaults: plainDefaults)
        plainProgress.saveProgress(letters: Array("кот"), foundWords: [], validWords: ["кот", "ок", "то"],
                                   score: 0, level: 1)
        let plainVM = makeViewModel(dictionary: DictionaryManager(settings: SettingsManager(defaults: plainDefaults),
                                                                  dictionaryURL: nil),
                                    progress: plainProgress, defaults: plainDefaults)
        plainVM.tryAddWord("ок")
        #expect(plainProgress.loadProgress()?.gestureTraces?.isEmpty == true)
        #expect(plainProgress.loadProgress()?.foundWords == ["ок"])
    }

    @Test @MainActor func gestureAddedToArchivedGameKeepsItsIDAndDoesNotReplaceCurrentParty() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let archiveID = UUID(uuidString: "00000000-0000-0000-0000-000000000418")!
        let currentID = UUID(uuidString: "00000000-0000-0000-0000-000000000419")!
        let archived = GameSnapshot(letters: Array("кот"), foundWords: ["кот"],
                                    validWords: ["кот", "ок"], score: 5, level: 1,
                                    victoryRegistered: true, activeGameID: archiveID)
        let current = GameSnapshot(letters: Array("сон"), foundWords: [],
                                   validWords: ["сон", "нос"], score: 0, level: 3,
                                   activeGameID: currentID)
        progress.saveProgress(archived)
        progress.saveProgress(current)
        let points = (0..<2).map {
            AtlasTracePoint(normalized: CGPoint(x: 0.25 + Double($0) * 0.25, y: 0.5),
                            in: CGSize(width: 100, height: 100))
        }
        let trace = AtlasGestureTrace(word: "ок", visitedIndices: [0, 1],
                                      letterPositions: points, pathPoints: points)
        let vm = GameViewModel(dictionaryManager: dictionary,
                               generator: LetterSetGenerator(dictionary: dictionary),
                               gameLogic: GameLogic(), progressManager: progress,
                               statsManager: StatsManager(defaults: defaults),
                               journeyProgressManager: JourneyProgressManager(defaults: defaults),
                               archivedSnapshot: try #require(progress.wonGame(id: archiveID)))

        vm.tryAddWord("ок", gestureTrace: trace)

        let updatedArchive = try #require(progress.wonGame(id: archiveID))
        let stillCurrent = try #require(progress.loadProgress())
        #expect(updatedArchive.activeGameID == archiveID)
        #expect(updatedArchive.foundWords == ["кот", "ок"])
        #expect(updatedArchive.gestureTraces == [trace])
        #expect(stillCurrent.activeGameID == currentID)
        #expect(stillCurrent.letters == Array("сон"))
        #expect(stillCurrent.foundWords.isEmpty)
    }

    @Test func seedWordGetsOneExactBonusAndPersistsAfterResume() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        progress.saveProgress(letters: Array("кот"), foundWords: [],
                              validWords: ["кот", "кокк", "ок", "то"], score: 0, level: 1,
                              seedWord: "кот", seedWordFound: false)
        let vm = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)

        vm.tryAddWord("кокк")
        #expect(vm.score == 10)
        #expect(vm.seedWordFound == false)
        vm.tryAddWord("кот")
        #expect(vm.score == 25)
        #expect(vm.seedWordFound)
        #expect(vm.sourceWordMessage == "Исходное слово · +10 ★")
        let saved = progress.loadProgress()
        #expect(saved?.seedWord == "кот")
        #expect(saved?.seedWordFound == true)

        vm.tryAddWord("кот")
        #expect(vm.score == 25)
        let resumed = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        resumed.tryAddWord("кот")
        #expect(resumed.score == 25)
        #expect(resumed.seedWordFound)
    }

    @Test func legacyExplorerSaveKeepsScoreAndFutureAnswersUseOrdinaryScoring() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let words = ["кот", "ток", "ок", "то"]

        progress.saveProgress(letters: Array("кот"), foundWords: [], validWords: words,
                              score: 0, level: 1, postWinMode: .challenge,
                              seedWord: "кот", seedWordFound: false)
        let challenge = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        challenge.tryAddWord("кот")
        #expect(challenge.score == 15)
        #expect(challenge.seedWordFound)

        progress.saveProgress(letters: Array("кот"), foundWords: [], validWords: words,
                              score: 0, level: 1, postWinMode: .explorer,
                              seedWord: "кот", seedWordFound: false)
        let explorer = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        #expect(explorer.score == 0)
        explorer.tryAddWord("кот")
        #expect(explorer.score == 15)
        #expect(explorer.seedWordFound)
        #expect(explorer.sourceWordMessage == "Исходное слово · +10 ★")
        explorer.selectPostWinMode(.challenge)
        explorer.tryAddWord("ток")
        #expect(explorer.score == 20)
        #expect(progress.loadProgress()?.seedWordFound == true)
    }

    @Test func olderSnapshotHasUnknownSeedAndNeverInfersItFromLetters() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let oldSnapshot = Data(#"{"letterStrings":["к","о","т"],"foundWords":[],"validWords":["кот","ток","ок","то"],"score":0,"level":1,"postWinMode":"normal","isSurrendered":false,"isLevelPassed":false,"showWinDialog":false,"victoryRegistered":false,"isLegacy":false}"#.utf8)
        defaults.set(oldSnapshot, forKey: "progress_snapshot_v1")
        let progress = GameProgressManager(defaults: defaults)
        let restored = try #require(progress.loadProgress())
        #expect(restored.seedWord == nil)
        #expect(restored.seedWordFound == nil)

        let settings = SettingsManager(defaults: defaults)
        let vm = makeViewModel(dictionary: DictionaryManager(settings: settings, dictionaryURL: nil),
                               progress: progress, defaults: defaults)
        vm.tryAddWord("кот")
        #expect(vm.seedWord == nil)
        #expect(vm.seedWordFound == false)
        #expect(vm.score == 5)
        #expect(vm.sourceWordMessage == nil)
    }

    @Test func journeyUnlocksAreSequentialAndIdempotent() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let journey = JourneyProgressManager(defaults: defaults)

        #expect(journey.openChapters == [3])
        #expect(journey.nextOpenChapter(after: 3) == nil)
        journey.unlockNext(after: 3)
        journey.unlockNext(after: 3)
        #expect(journey.openChapters == [3, 5])
        #expect(journey.nextOpenChapter(after: 3) == 5)
        journey.unlockNext(after: 5)
        #expect(journey.openChapters == [3, 5, 7])
        #expect(journey.nextOpenChapter(after: 5) == 7)
        #expect(journey.nextOpenChapter(after: 9) == nil)
    }

    @Test func corruptJourneyProgressFallsBackToChapterThree() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set([5, 9], forKey: "journey_open_chapters_v1")

        let journey = JourneyProgressManager(defaults: defaults)
        #expect(journey.openChapters == [3])
    }

    @Test @MainActor func journeyVictoryWritesOnlyIsolatedPathStatsAndUnlocksOnce() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let stats = StatsManager(defaults: defaults)
        let journey = JourneyProgressManager(defaults: defaults)
        let historicalStats = Data(#"{"historic":{"normal":[4,2]}}"#.utf8)
        defaults.set(historicalStats, forKey: "gameStats")
        let words = ["кот", "ок", "то"]
        progress.saveProgress(letters: Array("кот"), foundWords: ["ок", "то"], validWords: words,
                              score: 10, level: 1, pathMode: .journey, chapterLetterCount: 3)
        let vm = GameViewModel(dictionaryManager: dictionary,
                               generator: LetterSetGenerator(dictionary: dictionary),
                               gameLogic: GameLogic(), progressManager: progress,
                               statsManager: stats, journeyProgressManager: journey)

        vm.tryAddWord("кот")
        #expect(vm.showWinDialog)
        #expect(progress.loadProgress()?.victoryRegistered == true)
        #expect(stats.journeyGameStats[3]?.wins == 1)
        #expect(defaults.data(forKey: "journey:3") != nil)
        #expect(defaults.data(forKey: "gameStats") == historicalStats)
        #expect(journey.openChapters == [3, 5])

        #expect(vm.score == 30)
        #expect(vm.challengeBonusGranted)
        #expect(stats.journeyGameStats[3]?.wins == 1)
        #expect(journey.openChapters == [3, 5])
        #expect(vm.nextChapterLetterCount == 5)
        vm.startNextChapter()
        #expect(vm.isPreparing)
        vm.cancelPreparation()
    }

    @Test @MainActor func nextChapterStartRequiresSharedUnlockRuleAndPreservesPriorUnlocks() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let journey = JourneyProgressManager(defaults: defaults)
        progress.saveProgress(letters: Array("кот"), foundWords: ["кот"], validWords: ["кот", "ток"],
                              score: 5, level: 1, isSurrendered: true,
                              pathMode: .journey, chapterLetterCount: 3)
        let vm = GameViewModel(dictionaryManager: dictionary,
                               generator: LetterSetGenerator(dictionary: dictionary),
                               gameLogic: GameLogic(), progressManager: progress,
                               statsManager: StatsManager(defaults: defaults),
                               journeyProgressManager: journey)

        #expect(vm.nextChapterLetterCount == nil)
        vm.startNextChapter()
        #expect(!vm.isPreparing)
        #expect(vm.chapterLetterCount == 3)
        #expect(progress.loadProgress()?.chapterLetterCount == 3)

        journey.unlockNext(after: 3)
        #expect(vm.nextChapterLetterCount == 5)
        vm.startNextChapter()
        #expect(vm.isPreparing)
        vm.cancelPreparation()
    }

    @Test func journeyGoalProgressCanContinueAfterScoreVictory() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let words = ["карта", "кара", "арта", "кар", "кат", "рак", "так"]
        progress.saveProgress(letters: Array("карта"), foundWords: ["карта", "кара", "арта", "кар", "кат"], validWords: words,
                              score: 50, level: 1, pathMode: .journey, chapterLetterCount: 5)
        let vm = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)

        #expect(vm.chapterGoalDescription == "Цель главы: 5 разных слов и не меньше 30 ★")
        #expect(vm.chapterGoalProgress == "Слова: 5/5 · 30/30 ★")
        #expect(vm.remainingValidWordCount == 2)
        #expect(vm.showWinDialog)
        vm.tryAddWord("рак")
        #expect(vm.showWinDialog)
        #expect(vm.remainingValidWordCount == 1)
        #expect(!vm.hasFoundAllValidWords)
        let capBeforeContinue = vm.maximumStars
        vm.continueAfterVictory()
        #expect(!vm.showWinDialog)
        #expect(vm.maximumStars == capBeforeContinue)
    }

    @Test @MainActor func legacyChapterGoalProgressIncludesSourceBonusLikeVictory() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let seed = "кот"
        let words = [seed, "ток", "кто", "окт", "тко", "отк", "ок"]
        progress.saveProgress(letters: Array(seed), foundWords: [], validWords: words, score: 0, level: 1,
                              pathMode: .journey, chapterLetterCount: 3,
                              seedWord: seed, seedWordFound: false)
        let vm = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)

        vm.tryAddWord(seed)
        vm.tryAddWord("ток")
        vm.tryAddWord("кто")
        #expect(vm.victoryProgressScore == 25)
        #expect(vm.chapterGoalProgress == "Слова: 3/3 · 25/30 ★")
        #expect(!vm.showWinDialog)

        vm.tryAddWord("окт")
        #expect(vm.victoryProgressScore == 30)
        #expect(vm.chapterGoalProgress == "Слова: 3/3 · 30/30 ★")
        #expect(vm.showWinDialog)
    }

    @Test func journeyVictoryDoesNotRequireLongWordWhenScoreIsReached() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let words = ["карта", "кара", "арта", "кар", "кат", "рак", "так"]
        progress.saveProgress(letters: Array("карта"), foundWords: ["кара", "арта", "кар"], validWords: words,
                              score: 25, level: 1, pathMode: .journey, chapterLetterCount: 5)
        let vm = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)

        vm.tryAddWord("кат")
        #expect(vm.chapterProgress == 4)
        #expect(!vm.showWinDialog)
        vm.tryAddWord("рак")
        #expect(vm.chapterProgress == 5)
        #expect(vm.showWinDialog)
        #expect(vm.score == 35)
    }

    @Test func journeyCannotSelectChallengeAfterSetIsCompleteButStartedChallengeGetsFinalBonus() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let words = ["кот", "ток", "ок", "то"]

        progress.saveProgress(letters: Array("кот"), foundWords: words, validWords: words,
                              score: 20, level: 1, isLevelPassed: true,
                              pathMode: .journey, chapterLetterCount: 3)
        let completed = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        #expect(completed.remainingValidWordCount == 0)
        #expect(completed.hasFoundAllValidWords)
        completed.selectPostWinMode(.challenge)
        #expect(completed.postWinMode == .normal)
        #expect(completed.score == 20)

        progress.saveProgress(letters: Array("кот"), foundWords: ["кот", "ток", "ок"], validWords: words,
                              score: 15, level: 1, postWinMode: .challenge, isLevelPassed: true,
                              pathMode: .journey, chapterLetterCount: 3, challengeBonusGranted: false)
        let activeChallenge = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        #expect(activeChallenge.remainingValidWordCount == 1)
        activeChallenge.tryAddWord("то")
        #expect(activeChallenge.score == 40)
        #expect(progress.loadProgress()?.challengeBonusGranted == true)
    }

    @Test @MainActor func cancellingResetPreservesSavedPartyAndTrace() async {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let stats = StatsManager(defaults: defaults)
        let journey = JourneyProgressManager(defaults: defaults)
        let point = AtlasTracePoint(normalized: CGPoint(x: 0.2, y: 0.4), in: CGSize(width: 100, height: 100))
        let trace = AtlasGestureTrace(word: "ок", visitedIndices: [0, 1],
                                      letterPositions: [point, point], pathPoints: [point])
        progress.saveProgress(letters: Array("кот"), foundWords: ["ок"], validWords: ["кот", "ок"],
                              score: 15, level: 1, gestureTraces: [trace],
                              pathMode: .journey, chapterLetterCount: 3,
                              seedWord: "кот", seedWordFound: true)
        let vm = GameViewModel(dictionaryManager: dictionary,
                               generator: LetterSetGenerator(dictionary: dictionary),
                               gameLogic: GameLogic(), progressManager: progress,
                               statsManager: stats, journeyProgressManager: journey)

        vm.resetGame()
        #expect(vm.isPreparing)
        vm.cancelPreparation()
        await Task.yield()

        let saved = progress.loadProgress()
        #expect(saved?.letters == Array("кот"))
        #expect(saved?.foundWords == ["ок"])
        #expect(saved?.score == 15)
        #expect(saved?.gestureTraces == [trace])
        #expect(saved?.pathMode == .journey)
        #expect(saved?.chapterLetterCount == 3)
        #expect(saved?.seedWord == "кот")
        #expect(saved?.seedWordFound == true)
    }

    @Test @MainActor func failedPreparationPreservesSeedFlagAndScore() async {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        progress.saveProgress(letters: Array("кот"), foundWords: ["ок"], validWords: ["кот", "ок"],
                              score: 27, level: 1, seedWord: "кот", seedWordFound: true)
        let vm = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)

        vm.startNewGame()
        for _ in 0..<100 where vm.isPreparing {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }

        #expect(vm.preparationFailed)
        let saved = progress.loadProgress()
        #expect(saved?.letters == Array("кот"))
        #expect(saved?.foundWords == ["ок"])
        #expect(saved?.score == 27)
        #expect(saved?.seedWord == "кот")
        #expect(saved?.seedWordFound == true)
    }

    @Test @MainActor func successfulResetUsesNewSeedAndClearsReward() async throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let progress = GameProgressManager(defaults: defaults)
        progress.saveProgress(letters: Array("дубок"), foundWords: ["дубок"], validWords: ["дубок", "дуб"],
                              score: 30, level: 1, seedWord: "дубок", seedWordFound: true)

        let words = ["карта", "кара", "тара", "ар", "ра", "та"]
        let items = words.map { DictionaryItem(word: $0, definition: "test", author: "С. И. Ожегов") }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("WordStar.SeedUnit.\(UUID().uuidString).json")
        try JSONEncoder().encode(items).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: url)
        let vm = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)

        vm.resetGame()
        for _ in 0..<200 where vm.isPreparing {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }

        #expect(vm.preparationFailed == false)
        #expect(vm.seedWord == "карта")
        #expect(vm.seedWordFound == false)
        #expect(vm.score == 0)
        #expect(progress.loadProgress()?.seedWord == "карта")
        #expect(progress.loadProgress()?.seedWordFound == false)
    }

    @Test @MainActor func repeatingSevenAndNineLetterFreeGamesKeepsTheRequestedLength() async throws {
        for answer in ["деревня", "мороженое"] {
            let (defaults, suite) = makeDefaults()
            defer { defaults.removePersistentDomain(forName: suite) }
            let settings = SettingsManager(defaults: defaults)
            let url = try makeReadOnlyDictionaryFixture(alphabets: [Array(answer)])
            defer { try? FileManager.default.removeItem(at: url) }
            let dictionary = DictionaryManager(settings: settings, dictionaryURL: url)
            let progress = GameProgressManager(defaults: defaults)
            let model = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)

            model.startNewGame(letterCount: answer.count)
            for _ in 0..<200 where model.isPreparing {
                try? await Task.sleep(nanoseconds: 10_000_000)
            }
            #expect(model.preparationFailed == false)
            #expect(model.letters.count == answer.count)
            #expect(progress.loadProgress()?.letters.count == answer.count)
            #expect(!AtlasBoardGeometry.readsAnswerAroundBoard(answer, letters: model.letters))

            model.resetGame()
            for _ in 0..<200 where model.isPreparing {
                try? await Task.sleep(nanoseconds: 10_000_000)
            }
            #expect(model.preparationFailed == false)
            #expect(model.letters.count == answer.count)
            #expect(progress.loadProgress()?.letters.count == answer.count)
            #expect(!AtlasBoardGeometry.readsAnswerAroundBoard(model.seedWord ?? "", letters: model.letters))
        }
    }

    @Test @MainActor func freeThreeResetKeepsThreeLettersAfterResume() async throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let words = ["кот", "ток", "ок", "то"]
        let items = words.map { DictionaryItem(word: $0, definition: "test", author: "С. И. Ожегов") }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("WordStar.FreeThree.\(UUID().uuidString).json")
        try JSONEncoder().encode(items).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: url)
        let progress = GameProgressManager(defaults: defaults)
        let stats = StatsManager(defaults: defaults)
        let journey = JourneyProgressManager(defaults: defaults)
        let tutorial = TutorialProgressManager(defaults: defaults)
        progress.saveProgress(letters: Array("кот"), foundWords: ["ок"], validWords: words,
                              score: 5, level: 1, pathMode: .freeThree)

        let vm = GameViewModel(dictionaryManager: dictionary,
                               generator: LetterSetGenerator(dictionary: dictionary),
                               gameLogic: GameLogic(), progressManager: progress,
                               statsManager: stats, journeyProgressManager: journey,
                               tutorialProgressManager: tutorial, freeLetterCount: 3, resumeLegacyFreeThree: true)
        #expect(vm.pathMode == .freeThree)
        vm.resetGame()
        for _ in 0..<200 where vm.isPreparing {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }

        #expect(vm.preparationFailed == false)
        #expect(vm.letters.count == 3)
        #expect(progress.loadProgress(pathMode: .freeThree)?.letters.count == 3)
        #expect(progress.loadProgress(pathMode: .freeThree)?.pathMode == .freeThree)

        let resumed = GameViewModel(dictionaryManager: dictionary,
                                    generator: LetterSetGenerator(dictionary: dictionary),
                                    gameLogic: GameLogic(), progressManager: progress,
                                    statsManager: stats, journeyProgressManager: journey,
                                    tutorialProgressManager: tutorial, freeLetterCount: 3, resumeLegacyFreeThree: true)
        #expect(resumed.pathMode == .freeThree)
        #expect(resumed.letters.count == 3)
    }

    @Test func legacySnapshotDefaultsToFreeFiveAndKeepsProgress() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        progress.saveProgress(letters: Array("карта"), foundWords: ["карта"], validWords: ["карта", "кат"],
                              score: 20, level: 4, gestureTraces: [])

        let vm = GameViewModel(dictionaryManager: dictionary,
                               generator: LetterSetGenerator(dictionary: dictionary),
                               gameLogic: GameLogic(), progressManager: progress,
                               statsManager: StatsManager(defaults: defaults),
                               journeyProgressManager: JourneyProgressManager(defaults: defaults))
        #expect(vm.pathMode == .free)
        #expect(vm.chapterLetterCount == nil)
        #expect(vm.letters == Array("карта"))
        #expect(vm.foundWords == ["карта"])
        #expect(vm.score == 20)
        #expect(vm.level == 4)
    }

    @Test func scoreScaleAndMaximumUseTheSameScoringFunction() {
        #expect((2...8).map(GameViewModel.stars(forLength:)) == [5, 5, 10, 20, 30, 50, 60])
        let words = ["до", "кот", "арка", "сонник"]
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        progress.saveProgress(letters: Array("кот"), foundWords: [], validWords: words,
                              score: 0, level: 1, seedWord: "кот")
        let vm = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        #expect(vm.maximumStars == 5 + 5 + 10 + 30 + 10 + (words.count * 5))
        let before = vm.maximumStars
        settings.enabledAuthors = ["С. И. Ожегов"]
        #expect(vm.maximumStars == before)
        #expect(vm.validWords.count == words.count)
    }

    @Test @MainActor func fullSetBonusAppliesToFreeFlightButNotTutorialMissions() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let stats = StatsManager(defaults: defaults)
        let journey = JourneyProgressManager(defaults: defaults)
        let tutorial = TutorialProgressManager(defaults: defaults)
        let words = ["кот", "ток", "ок", "то"]

        progress.saveProgress(letters: Array("кот"), foundWords: ["кот", "ток", "ок"], validWords: words,
                              score: 15, level: 1, pathMode: .freeThree)
        let freeFlight = GameViewModel(dictionaryManager: dictionary,
                                       generator: LetterSetGenerator(dictionary: dictionary),
                                       gameLogic: GameLogic(), progressManager: progress,
                                       statsManager: stats, journeyProgressManager: journey,
                                       tutorialProgressManager: tutorial, freeLetterCount: 3, resumeLegacyFreeThree: true)
        #expect(freeFlight.pathMode == .freeThree)
        #expect(freeFlight.maximumStars == 40)
        freeFlight.tryAddWord("то")
        #expect(freeFlight.score == 40)
        #expect(freeFlight.challengeBonusGranted)

        progress.saveProgress(letters: Array("кот"), foundWords: [], validWords: words,
                              score: 0, level: 1, pathMode: .tutorial, tutorialMission: .anagrams)
        let lesson = GameViewModel(dictionaryManager: dictionary,
                                   generator: LetterSetGenerator(dictionary: dictionary),
                                   gameLogic: GameLogic(), progressManager: progress,
                                   statsManager: stats, journeyProgressManager: journey,
                                   tutorialProgressManager: tutorial, tutorialMission: .anagrams)
        #expect(lesson.maximumStars == 20)
        lesson.tryAddWord("кот")
        lesson.tryAddWord("ток")
        lesson.tryAddWord("ок")
        lesson.tryAddWord("то")
        #expect(lesson.score == 20)
        #expect(!lesson.challengeBonusGranted)
    }

    @Test func fullSetBonusIsAwardedAutomaticallyOnlyAfterEverySavedWord() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let words = ["кот", "ток", "ок", "то"]
        progress.saveProgress(letters: Array("кот"), foundWords: [], validWords: words,
                              score: 0, level: 1, postWinMode: .challenge, seedWord: "кот")
        let vm = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        vm.tryAddWord("кот")
        vm.tryAddWord("ток")
        vm.tryAddWord("ок")
        #expect(vm.score == 25)
        vm.tryAddWord("то")
        #expect(vm.score == 50)
        #expect(vm.maximumStars == 50)
        #expect(vm.challengeBonusGranted)
        #expect(progress.loadProgress()?.challengeBonusGranted == true)
        vm.tryAddWord("то")
        #expect(vm.score == 50)
    }

    @Test func automaticFullSetBonusIsIdempotentAndNotRetroactiveOnCompleteSnapshot() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let words = ["кот", "ток", "ок", "то"]
        progress.saveProgress(letters: Array("кот"), foundWords: [], validWords: words,
                              score: 0, level: 1)
        let vm = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        for word in words { vm.tryAddWord(word) }
        #expect(vm.score == 40)
        #expect(vm.challengeBonusGranted)

        let resumed = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        #expect(resumed.score == 40)
        #expect(resumed.challengeBonusGranted)

        progress.saveProgress(letters: Array("кот"), foundWords: words, validWords: words,
                              score: 40, level: 1, isLevelPassed: true)
        let completedOldSave = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        #expect(completedOldSave.score == 40)
        #expect(completedOldSave.challengeBonusGranted == false)
        #expect(completedOldSave.maximumStars == 20)
        #expect(progress.loadProgress()?.score == 40)
    }

    @Test func oldCompletedExplorerAndChallengeSnapshotsKeepScoresAndBonusState() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let explorerSnapshot = Data(#"{"letterStrings":["к","о","т"],"foundWords":["кот","ток","ок","то"],"validWords":["кот","ток","ок","то"],"score":40,"level":1,"postWinMode":"explorer","isSurrendered":false,"isLevelPassed":false,"showWinDialog":false,"victoryRegistered":true,"isLegacy":false,"pathMode":"journey","chapterLetterCount":3}"#.utf8)
        defaults.set(explorerSnapshot, forKey: "progress_snapshot_v1")
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let explorer = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        #expect(explorer.score == 40)
        #expect(explorer.postWinMode == .explorer)
        #expect(explorer.challengeBonusGranted == false)
        #expect(explorer.maximumStars == 20)
        #expect(progress.loadProgress()?.score == 40)

        let challengeSnapshot = Data(#"{"letterStrings":["к","о","т"],"foundWords":["кот","ток","ок","то"],"validWords":["кот","ток","ок","то"],"score":40,"level":1,"postWinMode":"challenge","isSurrendered":false,"isLevelPassed":true,"showWinDialog":false,"victoryRegistered":true,"isLegacy":false,"pathMode":"journey","chapterLetterCount":3,"challengeBonusGranted":true}"#.utf8)
        defaults.set(challengeSnapshot, forKey: "progress_snapshot_v1")
        let challenge = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        #expect(challenge.score == 40)
        #expect(challenge.postWinMode == .challenge)
        #expect(challenge.challengeBonusGranted)
        #expect(challenge.maximumStars == 40)
        challenge.tryAddWord("кот")
        #expect(challenge.score == 40)
    }

    @Test func tutorialMissionsUnlockInOrderAndPersistIncompleteParty() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: readOnlyDictionarySourceURL())
        let progress = GameProgressManager(defaults: defaults)
        let campaign = TutorialProgressManager(defaults: defaults)
        let stats = StatsManager(defaults: defaults)
        let journey = JourneyProgressManager(defaults: defaults)

        #expect(campaign.openMission == .firstStars)
        #expect(campaign.freeFlightLetterCounts.isEmpty)
        progress.saveProgress(letters: Array("карта"), foundWords: ["карта"],
                              validWords: ["карта", "кат"], score: 20, level: 4)
        progress.saveProgress(letters: Array("сон"), foundWords: ["сон"],
                              validWords: ["сон", "нос", "он"], score: 5, level: 1,
                              pathMode: .tutorial, tutorialMission: .firstStars)
        let resumed = GameViewModel(dictionaryManager: dictionary,
                                    generator: LetterSetGenerator(dictionary: dictionary),
                                    gameLogic: GameLogic(), progressManager: progress,
                                    statsManager: stats, journeyProgressManager: journey,
                                    tutorialProgressManager: campaign, tutorialMission: .firstStars)
        #expect(resumed.score == 5)
        #expect(resumed.foundWords == ["сон"])
        resumed.tryAddWord("нос")
        #expect(resumed.showWinDialog)
        #expect(resumed.tutorialGoalReached)
        #expect(campaign.openMission == .arch)
        #expect(progress.wonGames.count == 1)
        resumed.continueTutorialAfterGoal()
        #expect(progress.loadProgress(pathMode: .tutorial)?.tutorialGoalReached == true)
        resumed.finishTutorialStage()
        #expect(campaign.openMission == .arch)
        #expect(campaign.freeFlightLetterCounts.isEmpty)
        #expect(progress.loadProgress()?.pathMode == nil)
        #expect(progress.loadProgress()?.letters == Array("карта"))
        #expect(progress.loadProgress(pathMode: .tutorial)?.tutorialMission == .firstStars)
        // A repeated completion callback must not consume the next mission.
        resumed.finishTutorialStage()
        #expect(campaign.openMission == .arch)
        let restoredAfterRepeat = TutorialProgressManager(defaults: defaults)
        #expect(restoredAfterRepeat.openMission == .arch)
        restoredAfterRepeat.finishLesson(.firstStars)
        #expect(restoredAfterRepeat.openMission == .arch)

        let flightMilestones = [(letters: 3, lastMission: 5), (letters: 5, lastMission: 15),
                                (letters: 7, lastMission: 25), (letters: 9, lastMission: 35)]
        for mission in AtlasTutorialMission.allCases.dropFirst() {
            #expect(campaign.openMission == mission)
            let unlockedBefore = flightMilestones.filter { $0.lastMission < mission.rawValue }.map(\.letters)
            #expect(campaign.freeFlightLetterCounts == unlockedBefore)
            let set = try #require(AtlasTutorialMission.makeSet(for: mission, from: dictionary.getWords()))
            let answer = try #require(mission.riddleAnswer)
            let wordGoal = AtlasJourney.campaignWordGoal(mission.chapterLetterCount)
            let starGoal = AtlasJourney.campaignStarGoal(mission.chapterLetterCount)
            var selectedWords = [answer]
            var selectedStars = GameViewModel.stars(forLength: answer.count)
            let candidates = set.words.subtracting([answer]).sorted {
                let leftStars = GameViewModel.stars(forLength: $0.count)
                let rightStars = GameViewModel.stars(forLength: $1.count)
                return leftStars == rightStars ? $0 < $1 : leftStars > rightStars
            }
            for word in candidates {
                guard selectedWords.count < wordGoal || selectedStars < starGoal else { break }
                selectedWords.append(word)
                selectedStars += GameViewModel.stars(forLength: word.count)
            }
            #expect(selectedWords.count >= wordGoal)
            #expect(selectedStars >= starGoal)
            progress.saveProgress(letters: mission.letters, foundWords: [], validWords: set.words.sorted(),
                                  score: 0, level: 1, pathMode: .tutorial, tutorialMission: mission)
            let vm = GameViewModel(dictionaryManager: dictionary,
                                   generator: LetterSetGenerator(dictionary: dictionary),
                                   gameLogic: GameLogic(), progressManager: progress,
                                   statsManager: stats, journeyProgressManager: journey,
                                   tutorialProgressManager: campaign, tutorialMission: mission)
            vm.tryAddWord(answer)
            #expect(!vm.tutorialGoalReached)
            #expect(campaign.freeFlightLetterCounts == unlockedBefore)
            for word in selectedWords.dropFirst() { vm.tryAddWord(word) }
            #expect(vm.tutorialGoalReached)
            #expect(vm.showWinDialog)
            let expectedNext = AtlasTutorialMission(rawValue: mission.rawValue + 1)
            #expect(campaign.openMission == expectedNext)
            #expect(progress.wonGames.count == mission.rawValue)
            let unlockedAfter = flightMilestones.filter { $0.lastMission <= mission.rawValue }.map(\.letters)
            #expect(campaign.freeFlightLetterCounts == unlockedAfter)
            vm.finishTutorialStage()
            #expect(campaign.openMission == expectedNext)
            #expect(campaign.freeFlightLetterCounts == unlockedAfter)
            #expect(progress.loadProgress(pathMode: .tutorial)?.isLevelPassed == true)
            let restored = TutorialProgressManager(defaults: defaults)
            restored.finishLesson(mission)
            #expect(restored.openMission == expectedNext)
            #expect(restored.completedMissions == Set(1...mission.rawValue))
            #expect(restored.freeFlightLetterCounts == unlockedAfter)
        }
        #expect(campaign.freeFlightLetterCounts == [3, 5, 7, 9])
        #expect(campaign.phase == .complete)
        let restoredCampaign = TutorialProgressManager(defaults: defaults)
        #expect(restoredCampaign.completedMissions == Set(1...35))
    }

    @Test func firstStarsRequiresANewWordAfterDemonstrationAndRepairsOldPrematureWin() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let campaign = TutorialProgressManager(defaults: defaults)
        let stats = StatsManager(defaults: defaults)
        let journey = JourneyProgressManager(defaults: defaults)
        let words = ["со", "сон", "нос", "он"]

        progress.saveProgress(letters: Array("сон"), foundWords: [], validWords: words,
                              score: 0, level: 1, pathMode: .tutorial,
                              tutorialMission: .firstStars, tutorialGoalReached: false,
                              tutorialIndependentWordFound: false)
        var vm = GameViewModel(dictionaryManager: dictionary,
                               generator: LetterSetGenerator(dictionary: dictionary),
                               gameLogic: GameLogic(), progressManager: progress,
                               statsManager: stats, journeyProgressManager: journey,
                               tutorialProgressManager: campaign, tutorialMission: .firstStars)

        vm.tryAddWord("со")
        vm.tryAddWord("нос")
        vm.tryAddWord("он")
        #expect(vm.foundWords.isEmpty)
        #expect(vm.score == 0)
        #expect(!vm.tutorialGoalReached)
        #expect(!vm.showWinDialog)
        #expect(vm.tutorialIndependentWordFound == false)
        #expect(stats.foundWords.isEmpty)
        #expect(progress.loadProgress(pathMode: .tutorial)?.foundWords.isEmpty == true)

        vm.tryAddWord("сон")
        #expect(vm.foundWords == ["сон"])
        #expect(vm.score == 5)
        #expect(!vm.tutorialGoalReached)
        #expect(!vm.showWinDialog)
        #expect(vm.tutorialIndependentWordFound == false)
        #expect(stats.foundWords["сон"] == 1)

        vm.tryAddWord("нос")
        #expect(vm.foundWords == ["сон", "нос"])
        #expect(vm.score == 10)
        #expect(vm.tutorialIndependentWordFound)
        #expect(vm.tutorialGoalReached)
        #expect(vm.showWinDialog)

        progress.saveProgress(letters: Array("сон"), foundWords: ["сон"], validWords: words,
                              score: 5, level: 1, pathMode: .tutorial,
                              tutorialMission: .firstStars, tutorialGoalReached: false,
                              tutorialIndependentWordFound: false)
        let postDemoShortWordVM = GameViewModel(dictionaryManager: dictionary,
                                               generator: LetterSetGenerator(dictionary: dictionary),
                                               gameLogic: GameLogic(), progressManager: progress,
                                               statsManager: stats, journeyProgressManager: journey,
                                               tutorialProgressManager: campaign, tutorialMission: .firstStars)
        postDemoShortWordVM.tryAddWord("со")
        #expect(postDemoShortWordVM.foundWords == ["сон", "со"])
        #expect(postDemoShortWordVM.score == 10)
        #expect(!postDemoShortWordVM.tutorialGoalReached)
        #expect(stats.foundWords["со"] == 1)
        postDemoShortWordVM.tryAddWord("нос")
        #expect(postDemoShortWordVM.tutorialGoalReached)

        progress.saveProgress(letters: Array("сон"), foundWords: ["сон"], validWords: words,
                              score: 5, level: 1, pathMode: .tutorial,
                              tutorialMission: .firstStars, tutorialGoalReached: false,
                              tutorialIndependentWordFound: false)
        let onVM = GameViewModel(dictionaryManager: dictionary,
                                 generator: LetterSetGenerator(dictionary: dictionary),
                                 gameLogic: GameLogic(), progressManager: progress,
                                 statsManager: stats, journeyProgressManager: journey,
                                 tutorialProgressManager: campaign, tutorialMission: .firstStars)
        onVM.tryAddWord("он")
        #expect(onVM.score == 10)
        #expect(onVM.foundWords == ["сон", "он"])
        #expect(!onVM.tutorialGoalReached)
        #expect(!onVM.showWinDialog)

        // Old Atlas Старт save: СО before СОН passed the former score-only goal.
        let stale = Data(#"{"letterStrings":["с","о","н"],"foundWords":["со","сон"],"validWords":["со","сон","нос","он"],"score":10,"level":1,"postWinMode":"normal","isSurrendered":false,"isLevelPassed":true,"showWinDialog":true,"victoryRegistered":false,"isLegacy":false,"pathMode":"tutorial","tutorialMission":1,"tutorialGoalReached":true}"#.utf8)
        defaults.set(stale, forKey: "tutorial_progress_snapshot_v1")
        let migrated = GameViewModel(dictionaryManager: dictionary,
                                     generator: LetterSetGenerator(dictionary: dictionary),
                                     gameLogic: GameLogic(), progressManager: progress,
                                     statsManager: stats, journeyProgressManager: journey,
                                     tutorialProgressManager: campaign, tutorialMission: .firstStars)
        #expect(migrated.foundWords == ["со", "сон"])
        #expect(migrated.score == 10)
        #expect(!migrated.tutorialGoalReached)
        #expect(!migrated.showWinDialog)
        #expect(!migrated.isLevelPassed)
        migrated.tryAddWord("нос")
        #expect(migrated.tutorialGoalReached)
    }

    @Test func guidedFiveLetterIntroductionKeepsGoalPartyAndAwardsFullSetOnce() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        defaults.set(Array(1...5), forKey: "tutorial_constellation_missions_v3_v1")
        defaults.set(TutorialFlowPhase.fiveLetterIntro.rawValue, forKey: "tutorial_flow_phase_v1")
        let campaign = TutorialProgressManager(defaults: defaults)
        #expect(campaign.openMission == .mission06)
        #expect(campaign.phase == .fiveLetterIntro)
        campaign.beginTraining()

        let set = AtlasFiveLetterIntroduction.makeSet(from: [])
        #expect(set.letters == Array("хобот"))
        #expect(set.words == AtlasFiveLetterIntroduction.authoredWords)
        #expect(set.words.isSuperset(of: ["об", "от", "то", "бо", "бот", "тот", "хобот"]))
        progress.saveProgress(letters: set.letters, foundWords: [], validWords: set.words.sorted(),
                              score: 0, level: 1, pathMode: .guidedFive, seedWord: "хобот",
                              seedWordFound: false, challengeBonusGranted: false, tutorialGoalReached: false)
        var vm = GameViewModel(dictionaryManager: dictionary,
                               generator: LetterSetGenerator(dictionary: dictionary),
                               gameLogic: GameLogic(), progressManager: progress,
                               statsManager: StatsManager(defaults: defaults),
                               journeyProgressManager: JourneyProgressManager(defaults: defaults),
                               tutorialProgressManager: campaign, guidedFiveIntroduction: true)
        vm.tryAddWord("об")
        vm.tryAddWord("бот")
        vm.tryAddWord("тот")
        #expect(vm.score == 15)
        #expect(vm.tutorialGoalReached)
        #expect(vm.showWinDialog)
        #expect(campaign.phase == .fiveLetterIntro)
        #expect(campaign.freeFlightLetterCounts == [3])
        #expect(vm.maximumStars == 95)

        vm.continueTutorialAfterGoal()
        #expect(!vm.showWinDialog)
        vm = GameViewModel(dictionaryManager: dictionary,
                           generator: LetterSetGenerator(dictionary: dictionary),
                           gameLogic: GameLogic(), progressManager: progress,
                           statsManager: StatsManager(defaults: defaults),
                           journeyProgressManager: JourneyProgressManager(defaults: defaults),
                           tutorialProgressManager: campaign, guidedFiveIntroduction: true)
        #expect(vm.tutorialGoalReached)
        #expect(vm.score == 15)
        #expect(vm.foundWords.count == 3)
        for word in ["от", "то", "бо", "хобот"] { vm.tryAddWord(word) }
        #expect(vm.hasFoundAllValidWords)
        #expect(vm.score == 95)
        #expect(vm.challengeBonusGranted)
        #expect(vm.showWinDialog)
        #expect(campaign.phase == .fiveLetterIntro)
        vm.finishTutorialStage()
        #expect(campaign.phase == .lessons)
        #expect(campaign.freeFlightLetterCounts == [3])
    }

    @Test func thirtyFiveMissionBankIsFixedPlayableAndAllowsReusingLetters() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let dictionary = DictionaryManager(settings: SettingsManager(defaults: defaults),
                                           dictionaryURL: readOnlyDictionarySourceURL())
        let availableWords = dictionary.getWords()

        #expect(AtlasConstellationMissionBank.records.count == 35)
        #expect(AtlasConstellationMissionBank.records.map(\.id) == Array(1...35))
        #expect(Dictionary(grouping: AtlasConstellationMissionBank.records, by: \.chapterIndex)
            .mapValues(\.count) == [1: 5, 2: 10, 3: 10, 4: 10])
        let positions = AtlasConstellationMissionBank.records.map { String($0.letters) }
        #expect(Set(positions).count == 35)

        for mission in AtlasTutorialMission.allCases {
            let set = try #require(AtlasTutorialMission.makeSet(for: mission, from: availableWords))
            #expect(mission.coreWords.isSubset(of: set.words))
            for word in set.words {
                #expect(Set(word).isSubset(of: Set(set.letters)))
            }
        }
        #expect(AtlasTutorialMission.makeSet(for: .arch, from: AtlasTutorialMission.arch.coreWords) == nil)
        let repeated = AtlasTutorialMission.makeSet(for: .firstStars,
                                                    from: ["сон", "нос", "снос", "сонно", "сносно", "снег"])
        #expect(repeated?.words == Set(["сон", "нос", "снос", "сонно", "сносно"]))
    }

    @Test func extraTutorialWordsDoNotAdvanceCoreProgressOrChangeCoreMaximum() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let mission = AtlasTutorialMission.mission06
        let set = try #require(AtlasTutorialMission.makeSet(for: mission,
                                from: ["перец", "пер", "репер", "цеп", "цеце", "ре"]))
        let extra = "пер"
        let progress = GameProgressManager(defaults: defaults)
        let campaign = TutorialProgressManager(defaults: defaults)
        progress.saveProgress(letters: set.letters, foundWords: [], validWords: set.words.sorted(), score: 0, level: 1,
                              pathMode: .tutorial, tutorialMission: mission)
        let vm = GameViewModel(dictionaryManager: dictionary,
                               generator: LetterSetGenerator(dictionary: dictionary),
                               gameLogic: GameLogic(), progressManager: progress,
                               statsManager: StatsManager(defaults: defaults),
                               journeyProgressManager: JourneyProgressManager(defaults: defaults),
                               tutorialProgressManager: campaign, tutorialMission: mission)
        let mainMaximum = vm.tutorialCoreMaximumStars
        vm.tryAddWord(extra)
        #expect(vm.score > 0)
        #expect(vm.tutorialBonusWordsFound == 1)
        #expect(vm.tutorialMissionProgress == 0)
        #expect(vm.tutorialCoreProgress == "Основные слова: 0/1 · 0%")
        #expect(vm.tutorialCoreMaximumStars == mainMaximum)
        #expect(!vm.tutorialGoalReached)
        for word in ["репер", "цеп", "цеце", "ре"] { vm.tryAddWord(word) }
        #expect(vm.tutorialObjectiveProgress?.contains("Слова: 5/5") == true)
        #expect(vm.tutorialMissionProgress == 0)
        #expect(!vm.tutorialGoalReached)
        vm.tryAddWord(try #require(mission.riddleAnswer))
        #expect(vm.tutorialMissionProgress == 1)
        #expect(vm.tutorialCoreProgress == "Основные слова: 1/1 · 100%")
        #expect(vm.tutorialGoalReached)
    }

    @Test func aResumedRiddleKeepsTheBoardButCannotReuseItsFormerVictoryFlag() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let mission = AtlasTutorialMission.mission06
        let progress = GameProgressManager(defaults: defaults)
        let campaign = TutorialProgressManager(defaults: defaults)
        AtlasTutorialMission.allCases.prefix(5).forEach { campaign.complete($0) }
        let dictionary = DictionaryManager(settings: SettingsManager(defaults: defaults), dictionaryURL: nil)
        let layout = Array("перце")
        let known = ["перец", "ре", "цеп", "цеце", "репер"]
        progress.saveProgress(letters: layout, foundWords: ["перец"], validWords: known,
                              score: 20, level: 1, isLevelPassed: true, showWinDialog: true,
                              victoryRegistered: true, pathMode: .tutorial, tutorialMission: mission,
                              tutorialGoalReached: true)
        #expect(progress.loadProgress(pathMode: .tutorial)?.canResumeTutorial(mission) == true)
        let vm = GameViewModel(dictionaryManager: dictionary, generator: LetterSetGenerator(dictionary: dictionary),
                               gameLogic: GameLogic(), progressManager: progress,
                               statsManager: StatsManager(defaults: defaults),
                               journeyProgressManager: JourneyProgressManager(defaults: defaults),
                               tutorialProgressManager: campaign, tutorialMission: mission)
        #expect(vm.letters == layout)
        #expect(vm.score == 20)
        #expect(vm.foundWords == ["перец"])
        #expect(!vm.showWinDialog)
        vm.finishTutorialStage()
        #expect(campaign.openMission == mission)
        for word in known.dropFirst() { vm.tryAddWord(word) }
        #expect(vm.tutorialGoalReached)
        vm.finishTutorialStage()
        #expect(campaign.openMission == .mission07)
    }

    @Test func savedWinMigrationRecoversOrdinarySlotsWithoutCreatingGamesFromCredits() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let campaign = TutorialProgressManager(defaults: defaults)
        let journey = JourneyProgressManager(defaults: defaults)
        let stats = StatsManager(defaults: defaults)
        campaign.complete(.firstStars)
        stats.registerGame(level: "1", mode: .normal, won: true)

        let lost = GameSnapshot(letters: Array("дом"), foundWords: ["до"], validWords: ["дом", "до"],
                                score: 5, level: 1, isSurrendered: true, pathMode: .freeThree)
        let won = GameSnapshot(letters: Array("карта"), foundWords: ["кат", "так", "ар"],
                               validWords: ["кат", "так", "ар", "карта"], score: 15, level: 1,
                               isSurrendered: true, victoryRegistered: true, seedWord: "карта")
        defaults.set(try JSONEncoder().encode(lost), forKey: "free_three_progress_snapshot_v1")
        defaults.set(try JSONEncoder().encode(won), forKey: "progress_snapshot_v1")

        let progress = GameProgressManager(defaults: defaults)
        progress.migrateSavedWins(campaign: campaign, journey: journey)
        let recovered = try #require(progress.wonGames.first)
        let id = try #require(recovered.activeGameID)
        #expect(progress.wonGames.count == 1)
        #expect(recovered.solvedSourceWord == nil)
        #expect(recovered.isSurrendered)
        #expect(progress.loadProgress()?.activeGameID == id)
        #expect(progress.loadProgress(pathMode: .freeThree)?.isSurrendered == true)
        #expect(progress.loadProgress(pathMode: .freeThree)?.activeGameID == nil)
        #expect(stats.gameStats["1"]?[.normal]?.wins == 1)
        #expect(campaign.completedMissions == [1])

        let reopened = GameProgressManager(defaults: defaults)
        reopened.migrateSavedWins(campaign: campaign, journey: journey)
        #expect(reopened.wonGames.map(\.activeGameID) == [id])
    }

    @Test func damagedWonArchiveKeepsReadableWinsAcrossMigrationAndNewVictory() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let campaign = TutorialProgressManager(defaults: defaults)
        let journey = JourneyProgressManager(defaults: defaults)
        let firstID = UUID(uuidString: "00000000-0000-0000-0000-000000000501")!
        let secondID = UUID(uuidString: "00000000-0000-0000-0000-000000000502")!
        let first = GameSnapshot(letters: Array("кот"), foundWords: ["кот", "то"],
                                 validWords: ["кот", "ток", "то"], score: 35, level: 1,
                                 victoryRegistered: true, activeGameID: firstID)
        let second = GameSnapshot(letters: Array("нос"), foundWords: ["нос", "сон"],
                                  validWords: ["нос", "сон", "но"], score: 45, level: 1,
                                  victoryRegistered: true, activeGameID: secondID)
        let encoder = JSONEncoder()
        let firstBytes = try encoder.encode(first)
        let secondBytes = try encoder.encode(second)
        let secondText = try #require(String(data: secondBytes, encoding: .utf8))
        let damagedText = secondText.replacingOccurrences(of: "\"postWinMode\":\"normal\"",
                                                          with: "\"postWinMode\":\"futureMode\"")
        #expect(damagedText != secondText)
        let damagedArchive = Data("[\(String(decoding: firstBytes, as: UTF8.self)),\(damagedText)]".utf8)
        defaults.set(damagedArchive, forKey: "won_games_archive_v1")
        defaults.set(try encoder.encode(second), forKey: "progress_snapshot_v1")

        let progress = GameProgressManager(defaults: defaults)
        #expect(progress.wonGamesArchiveState == .partiallyUnreadable(readableRecords: 1, unreadableRecords: 1))
        #expect(progress.wonGames.map(\.activeGameID) == [firstID])
        #expect(progress.wonGames.first?.foundWords == first.foundWords)
        #expect(progress.wonGames.first?.score == first.score)

        progress.migrateSavedWins(campaign: campaign, journey: journey)
        #expect(progress.wonGames.map(\.activeGameID).contains(firstID))
        #expect(progress.wonGame(id: secondID)?.foundWords == second.foundWords)
        #expect(progress.wonGame(id: secondID)?.score == second.score)
        #expect(defaults.data(forKey: "won_games_archive_v1_protected_original") == damagedArchive)
        let repairedBytes = try #require(defaults.data(forKey: "won_games_archive_v1"))
        #expect(repairedBytes != damagedArchive)

        let nextID = UUID(uuidString: "00000000-0000-0000-0000-000000000503")!
        let nextWin = GameSnapshot(letters: Array("мак"), foundWords: ["мак", "кам"],
                                   validWords: ["мак", "кам", "ам"], score: 55, level: 1,
                                   victoryRegistered: true, activeGameID: nextID)
        progress.saveProgress(nextWin)
        let protectedOriginal = defaults.data(forKey: "won_games_archive_v1_protected_original")

        let reopened = GameProgressManager(defaults: defaults)
        #expect(reopened.wonGamesArchiveState == .readable)
        reopened.migrateSavedWins(campaign: campaign, journey: journey)
        #expect(reopened.wonGames.count == 3)
        #expect(reopened.wonGame(id: firstID)?.foundWords == first.foundWords)
        #expect(reopened.wonGame(id: firstID)?.score == first.score)
        #expect(reopened.wonGame(id: secondID)?.foundWords == second.foundWords)
        #expect(reopened.wonGame(id: nextID)?.score == nextWin.score)
        #expect(defaults.data(forKey: "won_games_archive_v1_protected_original") == protectedOriginal)
    }

    @Test func unreadableWonArchiveIsProtectedAndOrdinaryDuplicatesAreDeduplicated() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let original = Data("not a JSON archive".utf8)
        defaults.set(original, forKey: "won_games_archive_v1")
        let campaign = TutorialProgressManager(defaults: defaults)
        let journey = JourneyProgressManager(defaults: defaults)
        let win = GameSnapshot(letters: Array("дом"), foundWords: ["дом", "од"],
                               validWords: ["дом", "од", "до"], score: 25, level: 1,
                               victoryRegistered: true,
                               activeGameID: UUID(uuidString: "00000000-0000-0000-0000-000000000504")!)
        defaults.set(try JSONEncoder().encode(win), forKey: "progress_snapshot_v1")

        let unreadable = GameProgressManager(defaults: defaults)
        #expect(unreadable.wonGamesArchiveState == .unreadable)
        unreadable.migrateSavedWins(campaign: campaign, journey: journey)
        #expect(defaults.data(forKey: "won_games_archive_v1_protected_original") == original)
        #expect(defaults.data(forKey: "won_games_archive_v1") != original)
        #expect(unreadable.wonGame(id: win.activeGameID!)?.score == win.score)

        let cleanDefaults = UserDefaults(suiteName: "\(suite).ordinary")!
        defer { cleanDefaults.removePersistentDomain(forName: "\(suite).ordinary") }
        let duplicate = win
        cleanDefaults.set(try JSONEncoder().encode([win, duplicate]), forKey: "won_games_archive_v1")
        let ordinary = GameProgressManager(defaults: cleanDefaults)
        #expect(ordinary.wonGamesArchiveState == .readable)
        #expect(ordinary.wonGames.count == 1)
        #expect(cleanDefaults.data(forKey: "won_games_archive_v1_protected_original") == nil)

        let missingDefaults = UserDefaults(suiteName: "\(suite).missing")!
        defer { missingDefaults.removePersistentDomain(forName: "\(suite).missing") }
        #expect(GameProgressManager(defaults: missingDefaults).wonGamesArchiveState == .missing)
        missingDefaults.set(try JSONEncoder().encode([GameSnapshot]()), forKey: "won_games_archive_v1")
        #expect(GameProgressManager(defaults: missingDefaults).wonGamesArchiveState == .empty)
    }

    @Test @MainActor func correctingOlderWinningBoardDoesNotOverwriteItsNewVictory() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let progress = GameProgressManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: SettingsManager(defaults: defaults), dictionaryURL: nil)
        let id = UUID()
        let words = ["карта", "кар", "кат", "ар", "ак", "так", "рак", "арт"]
        progress.saveProgress(letters: Array("карта"), foundWords: Array(words.prefix(3)),
                              validWords: words, score: 40, level: 1,
                              seedWord: "карта", seedWordFound: true, activeGameID: id)

        let model = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        let active = try #require(progress.loadProgress())
        let won = try #require(progress.wonGame(id: id))
        #expect(!AtlasBoardGeometry.readsAnswerAroundBoard("карта", letters: model.letters))
        #expect(active.letters == model.letters)
        #expect(active.victoryRegistered)
        #expect(active.activeGameID == id)
        #expect(won.letters == active.letters)
        #expect(won.score == 40)

        let reopened = GameProgressManager(defaults: defaults)
        _ = makeViewModel(dictionary: dictionary, progress: reopened, defaults: defaults)
        #expect(reopened.wonGames.count == 1)
        #expect(StatsManager(defaults: defaults).gameStats["1"]?[.normal]?.wins == 1)
    }

    @Test func rawLegacyBoardRequiresEvidenceOfItsHistoricalWin() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let campaign = TutorialProgressManager(defaults: defaults)
        let journey = JourneyProgressManager(defaults: defaults)
        let progress = GameProgressManager(defaults: defaults)
        let words = ["карта", "кат", "рак", "так", "акт", "ар"]
        defaults.set(Array("карта").map(String.init), forKey: "progress_letters")
        defaults.set(words, forKey: "progress_validWords")
        defaults.set(Array(words.dropFirst()), forKey: "progress_foundWords")
        defaults.set(100, forKey: "progress_score")
        defaults.set(1, forKey: "progress_level")
        progress.migrateSavedWins(campaign: campaign, journey: journey)
        #expect(progress.wonGames.isEmpty)

        defaults.set(Array(words.dropLast()), forKey: "progress_foundWords")
        progress.migrateSavedWins(campaign: campaign, journey: journey)
        #expect(progress.wonGames.count == 1)
        #expect(progress.wonGames.first?.foundWords == Array(words.dropLast()))
        #expect(progress.wonGames.first?.score == 100)
        #expect(progress.loadProgress()?.isUnfinished == false)
    }

    @Test func campaignMigrationImportsOnlyRetainedWinsAndIsIdempotent() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(Array(1...34), forKey: "tutorial_constellation_missions_v3_v1")
        defaults.set("complete", forKey: "tutorial_flow_phase_v1")
        let campaign = TutorialProgressManager(defaults: defaults)
        let journey = JourneyProgressManager(defaults: defaults)
        let progress = GameProgressManager(defaults: defaults)

        let oldWin = GameSnapshot(letters: Array("нос"), foundWords: ["сон", "нос"],
                                  validWords: ["сон", "нос", "он"], score: 10, level: 1,
                                  isSurrendered: true, isLevelPassed: true, victoryRegistered: true,
                                  pathMode: .tutorial, tutorialMission: .firstStars)
        let data = try JSONEncoder().encode(oldWin)
        defaults.set(data, forKey: "tutorial_legacy_party_archive_v1")
        defaults.set([data], forKey: "tutorial_additional_party_archives_v1")
        progress.saveProgress(letters: Array("кот"), foundWords: ["то"], validWords: ["то", "кот"],
                              score: 5, level: 1, pathMode: .freeThree)
        #expect(campaign.freeFlightLetterCounts == [3, 5, 7])
        #expect(campaign.openMission == .mission35)

        progress.migrateSavedWins(campaign: campaign, journey: journey)
        let first = try #require(progress.wonGames.first)
        #expect(progress.wonGames.count == 1)
        #expect(first.letters == oldWin.letters)
        #expect(first.validWords == oldWin.validWords)
        #expect(first.foundWords == oldWin.foundWords)
        #expect(first.isSurrendered)
        #expect(first.score == 10)
        #expect(progress.loadProgress(pathMode: .freeThree)?.foundWords == ["то"])

        // Simulate PR #8 exiting mission 35 after the winning word, before pressing Finish.
        let mission = AtlasTutorialMission.mission35
        let words = ["окружение", "жук", "нож", "рок", "кино", "окно", "урок", "ужин", "крик"]
        let last = GameSnapshot(letters: Array(mission.letters.reversed()), foundWords: words,
                                validWords: words + ["уже"], score: 135, level: 1,
                                pathMode: .tutorial, tutorialMission: mission)
        progress.saveProgress(last)
        let reopened = GameProgressManager(defaults: defaults)
        reopened.migrateSavedWins(campaign: campaign, journey: journey)
        reopened.migrateSavedWins(campaign: campaign, journey: journey)
        #expect(reopened.wonGames.count == 2)
        #expect(reopened.wonGame(id: try #require(first.activeGameID))?.letters == oldWin.letters)
        #expect(reopened.wonGames.first { $0.tutorialMission == mission }?.letters == last.letters)
        #expect(campaign.freeFlightLetterCounts == [3, 5, 7, 9])
        defaults.set("lessons", forKey: "tutorial_flow_phase_v1")
        let migratedCampaign = TutorialProgressManager(defaults: defaults)
        #expect(migratedCampaign.freeFlightLetterCounts == [3, 5, 7, 9])
        #expect(migratedCampaign.phase == .complete)
    }

    @Test func archivedCampaignPlayAndSurrenderLeaveTheActiveMissionUnchanged() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let campaign = TutorialProgressManager(defaults: defaults)
        let journey = JourneyProgressManager(defaults: defaults)
        let progress = GameProgressManager(defaults: defaults)
        let stats = StatsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: SettingsManager(defaults: defaults), dictionaryURL: nil)
        let layout = Array("нос")
        let words = ["сон", "нос", "он", "со"]
        progress.saveProgress(letters: layout, foundWords: ["сон"], validWords: words, score: 5, level: 1,
                              pathMode: .tutorial, tutorialMission: .firstStars)
        let mission = GameViewModel(dictionaryManager: dictionary, generator: LetterSetGenerator(dictionary: dictionary),
                                    gameLogic: GameLogic(), progressManager: progress, statsManager: stats,
                                    journeyProgressManager: journey, tutorialProgressManager: campaign,
                                    tutorialMission: .firstStars)
        mission.tryAddWord("нос")
        #expect(campaign.completedMissions == [1])
        let first = try #require(progress.wonGames.first)
        #expect(first.foundWords == ["сон", "нос"])
        #expect(first.letters == layout)
        #expect(first.score == 10)
        #expect(progress.wonGames.count == 1)
        mission.continueTutorialAfterGoal()
        mission.tryAddWord("он")
        let updated = try #require(progress.wonGames.first)
        #expect(updated.activeGameID == first.activeGameID)
        #expect(updated.foundWords == ["сон", "нос", "он"])
        #expect(updated.score == 15)

        progress.saveProgress(letters: Array("рак"), foundWords: ["рак"], validWords: ["рак", "арка"],
                              score: 5, level: 1, pathMode: .tutorial, tutorialMission: .arch, activeGameID: UUID())
        let before = defaults.data(forKey: "tutorial_progress_snapshot_v1")
        let resume = GameViewModel(dictionaryManager: dictionary, generator: LetterSetGenerator(dictionary: dictionary),
                                    gameLogic: GameLogic(), progressManager: progress, statsManager: stats,
                                    journeyProgressManager: journey, tutorialProgressManager: campaign,
                                    archivedSnapshot: updated)
        #expect(resume.letters == layout)
        resume.tryAddWord("он")
        #expect(resume.score == 15)
        #expect(stats.foundWords["он"] == 1)
        resume.surrender()
        resume.tryAddWord("со")
        resume.finishTutorialStage()
        #expect(resume.score == 15)
        #expect(campaign.completedMissions == [1])
        #expect(campaign.openMission == .arch)
        #expect(defaults.data(forKey: "tutorial_progress_snapshot_v1") == before)
        let reloaded = GameProgressManager(defaults: defaults)
        #expect(reloaded.wonGames.count == 1)
        #expect(reloaded.wonGames.first?.isSurrendered == true)
        #expect(reloaded.wonGames.first?.foundWords == ["сон", "нос", "он"])
    }

    @Test func expandingCampaignPreservesCompatibleOldCreditsWithoutFalseCompletion() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set([1, 2, 3, 4, 5], forKey: "tutorial_completed_missions_v1")
        defaults.set(TutorialFlowPhase.complete.rawValue, forKey: "tutorial_flow_phase_v1")
        let campaign = TutorialProgressManager(defaults: defaults)
        #expect(campaign.completedMissions == [1, 2, 3, 4, 5])
        #expect(campaign.openMission == .mission06)
        #expect(campaign.phase == .lessons)
        #expect(campaign.freeFlightLetterCounts == [3])
        campaign.finishLesson(.mission06)
        #expect(campaign.openMission == .mission07)
        #expect(campaign.phase == .lessons)
        #expect(defaults.array(forKey: "tutorial_completed_missions_v1") as? [Int] == [1, 2, 3, 4, 5])
    }

    @Test func savedFlightAccessRequiresTheExactMissionIDsOfEachConstellation() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let storedKey = "tutorial_constellation_missions_v3_v1"
        defaults.set(Array(1...4) + Array(6...15) + Array(17...25) + [36, 37, 38], forKey: storedKey)
        let campaign = TutorialProgressManager(defaults: defaults)
        #expect(campaign.openMission == .freeFlight)
        #expect(campaign.freeFlightLetterCounts == [5])
        #expect(!campaign.isFreeFlightUnlocked(letterCount: 6))

        defaults.set(Array(6...14) + Array(26...35), forKey: storedKey)
        let restored = TutorialProgressManager(defaults: defaults)
        #expect(restored.openMission == .firstStars)
        #expect(restored.freeFlightLetterCounts == [9])
    }

    @Test func replacingALegacyPartyArchivesItsExactSnapshot() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let progress = GameProgressManager(defaults: defaults)
        progress.saveProgress(letters: Array("пир"), foundWords: ["пир"], validWords: ["пир"],
                              score: 5, level: 2, pathMode: .tutorial, tutorialMission: .arch)
        progress.archiveTutorialPartyBeforeReplacing()
        progress.saveProgress(letters: Array("арк"), foundWords: [], validWords: ["арка"],
                              score: 0, level: 1, pathMode: .tutorial, tutorialMission: .arch)
        let archived = try #require(defaults.data(forKey: "tutorial_legacy_party_archive_v1"))
        let restored = try JSONDecoder().decode(GameSnapshot.self, from: archived)
        #expect(restored.letters == Array("пир"))
        #expect(restored.foundWords == ["пир"])
        #expect(restored.score == 5)
        #expect(progress.loadProgress(pathMode: .tutorial)?.letters == Array("арк"))

        progress.saveProgress(letters: Array("лук"), foundWords: ["лук"], validWords: ["лук"],
                              score: 5, level: 1, pathMode: .tutorial, tutorialMission: .ditch)
        let retired = try #require(progress.loadProgress(pathMode: .tutorial))
        #expect(!retired.matchesTutorialBoard(.ditch))
        progress.archiveTutorialPartyBeforeReplacing()
        progress.archiveTutorialPartyBeforeReplacing()
        let further = try #require(defaults.array(forKey: "tutorial_additional_party_archives_v1") as? [Data])
        #expect(further.count == 1)
        #expect(try JSONDecoder().decode(GameSnapshot.self, from: further[0]).foundWords == ["лук"])
        #expect(defaults.data(forKey: "tutorial_legacy_party_archive_v1") == archived)
    }

    @Test func firstLaunchAutoStartsOnceButExistingSavesAreNotForcedIntoTutorial() {
        let (freshDefaults, freshSuite) = makeDefaults()
        defer { freshDefaults.removePersistentDomain(forName: freshSuite) }
        let freshTutorial = TutorialProgressManager(defaults: freshDefaults)
        #expect(freshTutorial.consumeAutomaticStart())
        #expect(!freshTutorial.consumeAutomaticStart())
        #expect(freshTutorial.shouldContinueTraining)

        let (existingDefaults, existingSuite) = makeDefaults()
        defer { existingDefaults.removePersistentDomain(forName: existingSuite) }
        GameProgressManager(defaults: existingDefaults).saveProgress(letters: Array("карта"), foundWords: [],
                                                                      validWords: ["карта"], score: 0, level: 1)
        let existingTutorial = TutorialProgressManager(defaults: existingDefaults)
        #expect(!existingTutorial.consumeAutomaticStart())
        #expect(!existingTutorial.shouldContinueTraining)
        #expect(existingTutorial.phase == .lessons)
    }

    @Test func oldSnapshotDecodesWithNewTutorialFieldsAbsent() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let oldSnapshot = Data(#"{"letterStrings":["к","о","т"],"foundWords":["кот"],"validWords":["кот","ток"],"score":5,"level":1,"postWinMode":"normal","isSurrendered":false,"isLevelPassed":false,"showWinDialog":false,"victoryRegistered":false,"isLegacy":false}"#.utf8)
        defaults.set(oldSnapshot, forKey: "progress_snapshot_v1")
        let loaded = try #require(GameProgressManager(defaults: defaults).loadProgress())
        #expect(loaded.tutorialMission == nil)
        #expect(loaded.pathMode == nil)
        #expect(loaded.challengeBonusGranted == nil)
        #expect(loaded.validWords == ["кот", "ток"])
        #expect(loaded.victoryThreshold == 0)
    }

    @Test @MainActor func ordinaryVictoryNeedsOnlyThirtyPointsAndArchivesWithoutSeedOrLongWord() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let shortWords = ["ка", "ат", "ак", "та", "кат", "акт", "так"]
        progress.saveProgress(letters: Array("кат"), foundWords: ["ка", "ат", "ак", "та", "кат"],
                              validWords: shortWords, score: 25, level: 1,
                              seedWord: "так", seedWordFound: false)
        let vm = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)

        vm.tryAddWord("акт")
        #expect(vm.score == GameViewModel.ordinaryVictoryScore)
        #expect(vm.seedWordFound == false)
        #expect(vm.showWinDialog)
        #expect(vm.foundWords.count == 6)
        #expect(!vm.foundWords.contains(where: { $0.count >= 5 }))
        #expect(progress.wonGames.count == 1)
        #expect(progress.wonGames[0].foundWords == vm.foundWords)
        #expect(Set(progress.wonGames[0].validWords) == Set(shortWords))

        let reopenedProgress = GameProgressManager(defaults: defaults)
        let archived = try #require(reopenedProgress.wonGames.first)
        let resumed = GameViewModel(dictionaryManager: dictionary,
                                    generator: LetterSetGenerator(dictionary: dictionary),
                                    gameLogic: GameLogic(), progressManager: reopenedProgress,
                                    statsManager: StatsManager(defaults: defaults),
                                    journeyProgressManager: JourneyProgressManager(defaults: defaults),
                                    archivedSnapshot: archived.hidingVictoryPrompt())
        #expect(resumed.letters == Array("кат"))
        #expect(resumed.foundWords == vm.foundWords)
        #expect(resumed.score == 30)
        #expect(!resumed.showWinDialog)

        resumed.continueAfterVictory()
        #expect(resumed.isLevelPassed)
        #expect(!resumed.showWinDialog)
        #expect(reopenedProgress.wonGames.count == 1)
    }

    @Test func ordinaryThresholdUsesOnlyNonSeedShortAndMediumWords() {
        let threeLetterExample = ["кот", "ок", "то", "от"]
        #expect(OrdinaryVictoryRules.shortMediumPoints(words: threeLetterExample,
                                                       letterCount: 3, seedWord: "кот") == 15)
        #expect(OrdinaryVictoryRules.threshold(words: threeLetterExample,
                                               letterCount: 3, seedWord: "кот") == 15)

        let fiveLetterWords = ["карта", "кат", "кар", "ка", "ар", "так"]
        #expect(OrdinaryVictoryRules.threshold(words: fiveLetterWords,
                                               letterCount: 5, seedWord: "карта") == 25)

        let sevenLetterWords = ["деревня", "дерев", "дереве", "дерево", "дерн", "дер"]
        #expect(OrdinaryVictoryRules.threshold(words: sevenLetterWords,
                                               letterCount: 7, seedWord: "деревня") == 0)

        let nineLetterWords = ["телевизор", "телевиз", "телевизо", "лето", "тело", "тир", "зело", "взор"]
        #expect(OrdinaryVictoryRules.threshold(words: nineLetterWords,
                                               letterCount: 9, seedWord: "телевизор") == 0)

        #expect(OrdinaryVictoryRules.threshold(words: ["котокот", "тототот"],
                                               letterCount: 3, seedWord: "кот") == 0)
    }

    @Test func ws007VictoryRulesRequireDistinctWordsAndBaseStarsWithoutBonuses() {
        #expect(OrdinaryVictoryRules.target(for: 7) == 200)
        #expect(OrdinaryVictoryRules.target(for: 9) == 350)
        #expect(OrdinaryVictoryRules.minimumDistinctWords(for: 7) == 7)
        #expect(OrdinaryVictoryRules.minimumDistinctWords(for: 9) == 9)
        #expect(OrdinaryVictoryRules.baseScore(foundWords: ["деревня", "река", "карта"],
                                                validWords: ["деревня", "река"]) == 60)

        let seven = ["абонент", "абоне", "абоет", "абнот", "абнет", "аноте",
                     "абеон", "обнет", "боент", "беона", "етона"]
        #expect(OrdinaryVictoryRules.threshold(words: seven, letterCount: 7, seedWord: "абонент") == 200)
        #expect(OrdinaryVictoryRules.threshold(words: Array(seven.prefix(6)), letterCount: 7, seedWord: "абонент") == 0)
    }

    @Test @MainActor func sevenLetterVictoryCountsSeedButNotFullSetBonusAndNeedsSevenWords() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let seed = "абонент"
        let tenShortWords = supportingFiveLetterWords(for: seed, count: 10)
        let allWords = Set([seed]).union(tenShortWords)
        progress.saveProgress(GameSnapshot(letters: Array(seed), foundWords: [], validWords: Array(allWords),
                                           score: 0, level: 1, seedWord: seed, seedWordFound: false))
        let vm = GameViewModel(dictionaryManager: dictionary,
                               generator: LetterSetGenerator(dictionary: dictionary),
                               gameLogic: GameLogic(), progressManager: progress,
                               statsManager: StatsManager(defaults: defaults),
                               journeyProgressManager: JourneyProgressManager(defaults: defaults))
        #expect(vm.victoryThreshold == 200)
        vm.tryAddWord(seed)
        for word in tenShortWords.sorted().prefix(6) { vm.tryAddWord(word) }
        #expect(vm.victoryProgressScore == 180)
        #expect(!vm.isLevelPassed)
        vm.tryAddWord(tenShortWords.sorted()[6])
        #expect(vm.isLevelPassed)
        #expect(vm.foundWords.count == 8)
        #expect(vm.victoryProgressScore == 200)

        let bonusDefaultsPair = makeDefaults()
        defer { bonusDefaultsPair.0.removePersistentDomain(forName: bonusDefaultsPair.1) }
        let bonusDefaults = bonusDefaultsPair.0
        let bonusDictionary = DictionaryManager(settings: SettingsManager(defaults: bonusDefaults), dictionaryURL: nil)
        let bonusProgress = GameProgressManager(defaults: bonusDefaults)
        let sevenShortWords = Set(tenShortWords.sorted().prefix(6))
        bonusProgress.saveProgress(GameSnapshot(letters: Array(seed), foundWords: [],
                                               validWords: Array(sevenShortWords.union([seed])), score: 0, level: 1,
                                               seedWord: seed, seedWordFound: false))
        let bonusVM = GameViewModel(dictionaryManager: bonusDictionary,
                                    generator: LetterSetGenerator(dictionary: bonusDictionary),
                                    gameLogic: GameLogic(), progressManager: bonusProgress,
                                    statsManager: StatsManager(defaults: bonusDefaults),
                                    journeyProgressManager: JourneyProgressManager(defaults: bonusDefaults))
        for word in (sevenShortWords.union([seed])).sorted() { bonusVM.tryAddWord(word) }
        #expect(bonusVM.challengeBonusGranted)
        #expect(bonusVM.victoryThreshold == 0)
        #expect(bonusVM.score > bonusVM.victoryProgressScore)
        #expect(!bonusVM.isLevelPassed, "The full-set bonus must not create a reachable victory")
    }

    @Test @MainActor func ordinarySevenLetterVictoryRequiresBothStarsAndWordCount() {
        func model(found: [String], valid: [String], score: Int, seed: String? = nil) -> GameViewModel {
            let (defaults, _) = makeDefaults()
            let dictionary = DictionaryManager(settings: SettingsManager(defaults: defaults), dictionaryURL: nil)
            let progress = GameProgressManager(defaults: defaults)
            progress.saveProgress(GameSnapshot(letters: Array("абонент"), foundWords: found, validWords: valid,
                                               score: score, level: 1, seedWord: seed,
                                               seedWordFound: seed.map(found.contains)))
            return GameViewModel(dictionaryManager: dictionary,
                                 generator: LetterSetGenerator(dictionary: dictionary),
                                 gameLogic: GameLogic(), progressManager: progress,
                                 statsManager: StatsManager(defaults: defaults),
                                 journeyProgressManager: JourneyProgressManager(defaults: defaults))
        }
        let short = supportingFiveLetterWords(for: "абонент", count: 10)
        let longFound = ["абонент", "абонент1", "абонент2", "абонент3", "абонент4", "абонент5"]
        let starOnly = model(found: longFound, valid: longFound + Array(short), score: 300)
        #expect(starOnly.victoryThreshold == 200)
        #expect(!starOnly.isLevelPassed, "Enough stars without seven distinct words must not win")

        let wordOnly = model(found: Array(short.prefix(7)), valid: Array(short), score: 35)
        #expect(wordOnly.victoryThreshold == 200)
        #expect(!wordOnly.isLevelPassed, "Seven distinct words without 200 qualifying stars must not win")
    }

    @Test @MainActor func savedFullSetBonusCannotSatisfyOrdinaryStarGoal() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let seed = "абонент"
        let shorts = supportingFiveLetterWords(for: seed, count: 10).sorted()
        let found = Array(shorts.prefix(7))
        let progress = GameProgressManager(defaults: defaults)
        progress.saveProgress(GameSnapshot(letters: Array(seed), foundWords: found,
                                           validWords: [seed] + shorts, score: 250, level: 1,
                                           challengeBonusGranted: true))
        let dictionary = DictionaryManager(settings: SettingsManager(defaults: defaults), dictionaryURL: nil)
        let vm = GameViewModel(dictionaryManager: dictionary, generator: LetterSetGenerator(dictionary: dictionary),
                               gameLogic: GameLogic(), progressManager: progress,
                               statsManager: StatsManager(defaults: defaults),
                               journeyProgressManager: JourneyProgressManager(defaults: defaults))
        #expect(vm.victoryThreshold == 200)
        #expect(vm.score == 250)
        #expect(vm.victoryProgressScore == 140)
        #expect(!vm.isLevelPassed, "A saved full-set bonus does not count toward the goal")
    }

    @Test @MainActor func campaignShortWordCanFinishIndependentStarGoalAfterAnswerAndWordGoal() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let mission = AtlasTutorialMission(rawValue: 6)!
        let fixtureURL = try makeReadOnlyDictionaryFixture(alphabets: [mission.letters])
        defer { try? FileManager.default.removeItem(at: fixtureURL) }
        let dictionary = DictionaryManager(settings: SettingsManager(defaults: defaults), dictionaryURL: fixtureURL)
        let words = ["перец", "цеп", "ер", "ре", "пре", "пере"]
        #expect(Set(dictionary.getWords()).isSuperset(of: words))
        let progress = GameProgressManager(defaults: defaults)
        progress.saveProgress(GameSnapshot(letters: mission.letters, foundWords: [], validWords: words,
                                           score: 0, level: 1, pathMode: .tutorial,
                                           tutorialMission: mission))
        let vm = GameViewModel(dictionaryManager: dictionary, generator: LetterSetGenerator(dictionary: dictionary),
                               gameLogic: GameLogic(), progressManager: progress,
                               statsManager: StatsManager(defaults: defaults),
                               journeyProgressManager: JourneyProgressManager(defaults: defaults),
                               tutorialProgressManager: TutorialProgressManager(defaults: defaults, enablesFirstLaunchAutoStart: false),
                               tutorialMission: mission)
        for word in ["перец", "цеп", "ер", "ре", "пре"] { vm.tryAddWord(word) }
        #expect(vm.foundWords.count == 5)
        #expect(vm.tutorialMissionProgress == 1)
        #expect(vm.tutorialObjectiveProgress?.contains("40/45") == true)
        #expect(!vm.tutorialGoalReached)
        vm.tryAddWord("пере")
        #expect(vm.tutorialGoalReached)
    }

    @Test func campaignMissionGoalsPreserveSonAndGroupAllThirtyFiveMissions() {
        #expect(AtlasTutorialMission.firstStars.goalDescription == "Найдите основные слова и наберите 10 звёзд.")
        #expect(AtlasJourney.campaignWordGoal(3) == 3)
        #expect(AtlasJourney.campaignWordGoal(5) == 5)
        #expect(AtlasJourney.campaignWordGoal(7) == 7)
        #expect(AtlasJourney.campaignWordGoal(9) == 9)
        #expect(AtlasJourney.campaignStarGoal(3) == 20)
        #expect(AtlasJourney.campaignStarGoal(5) == 45)
        #expect(AtlasJourney.campaignStarGoal(7) == 90)
        #expect(AtlasJourney.campaignStarGoal(9) == 125)
        #expect([1, 2, 3, 4].map { AtlasJourney.campaignMissions(inChapter: $0).count } == [5, 10, 10, 10])
        #expect(!AtlasTutorialMission.arch.goalDescription.contains("длин"))
    }

    @Test func debugCampaignResetPreservesWordsStatsArchivesAndUnfinishedOrdinaryGame() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let progress = GameProgressManager(defaults: defaults)
        let normal = GameSnapshot(letters: Array("карта"), foundWords: ["ка"],
                                  validWords: ["карта", "ка", "ар", "та"], score: 5, level: 2,
                                  activeGameID: UUID())
        let won = GameSnapshot(letters: Array("кот"), foundWords: ["кот", "ок", "то"],
                               validWords: ["кот", "ок", "то"], score: 20, level: 1,
                               isLevelPassed: true, victoryRegistered: true, activeGameID: UUID())
        let campaign = GameSnapshot(letters: Array("деревня"), foundWords: ["дер"],
                                    validWords: ["дер", "деревня"], score: 5, level: 1,
                                    pathMode: .tutorial, tutorialMission: .mission16)
        progress.saveProgress(won)
        progress.saveProgress(normal)
        progress.saveProgress(campaign)
        defaults.set(Data([1, 2, 3]), forKey: "guided_five_progress_snapshot_v1")
        let stats = StatsManager(defaults: defaults)
        stats.registerFound(word: "сохранено")
        stats.registerGame(level: "2", mode: .normal, won: true)
        let journeyRecord = try JSONEncoder().encode(JourneyWinRecord(wins: 2))
        defaults.set(journeyRecord, forKey: "journey:3")
        let foundWordsBefore = defaults.data(forKey: "foundWords")
        let gameStatsBefore = defaults.data(forKey: "gameStats")
        let normalSaveBefore = defaults.data(forKey: "progress_snapshot_v1")
        let archiveBefore = defaults.data(forKey: "won_games_archive_v1")

        let tutorial = TutorialProgressManager(defaults: defaults, enablesFirstLaunchAutoStart: false)
        (1...5).forEach { tutorial.complete(AtlasTutorialMission(rawValue: $0)!) }
        let journey = JourneyProgressManager(defaults: defaults)
        journey.unlockNext(after: 3)
        journey.unlockNext(after: 5)
        let legacyChaptersBefore = defaults.array(forKey: "journey_open_chapters_v1") as? [Int]
        defaults.set([2, 4, 5], forKey: "tutorial_constellation_missions_v2_v1")
        defaults.set([1, 2, 3, 4, 5], forKey: "tutorial_completed_missions_v1")

        #expect(!AtlasDebugCampaignReset.applyIfRequested(arguments: [], defaults: defaults))
        #expect(AtlasDebugCampaignReset.applyIfRequested(arguments: [AtlasDebugCampaignReset.launchArgument], defaults: defaults))

        #expect(defaults.data(forKey: "progress_snapshot_v1") == normalSaveBefore)
        #expect(defaults.data(forKey: "won_games_archive_v1") == archiveBefore)
        #expect(GameProgressManager(defaults: defaults).loadProgress()?.letters == normal.letters)
        #expect(GameProgressManager(defaults: defaults).loadProgress(pathMode: .tutorial)?.letters.isEmpty == nil)
        #expect(GameProgressManager(defaults: defaults).loadProgress(pathMode: .guidedFive)?.letters.isEmpty == nil)
        #expect(GameProgressManager(defaults: defaults).wonGames.count == 1)
        #expect(defaults.data(forKey: "foundWords") == foundWordsBefore)
        #expect(defaults.data(forKey: "gameStats") == gameStatsBefore)
        #expect(defaults.data(forKey: "journey:3") == journeyRecord)
        #expect(defaults.array(forKey: "journey_open_chapters_v1") as? [Int] == legacyChaptersBefore)
        #expect(JourneyProgressManager(defaults: defaults).openChapters == [3, 5, 7])
        let resetTutorial = TutorialProgressManager(defaults: defaults, enablesFirstLaunchAutoStart: false)
        #expect(resetTutorial.completedMissions.isEmpty)
        #expect(!resetTutorial.hasPendingAutomaticStart)
        #expect(defaults.object(forKey: "tutorial_progress_snapshot_v1") == nil)
        #expect(defaults.object(forKey: "guided_five_progress_snapshot_v1") == nil)
        #expect(defaults.object(forKey: "tutorial_constellation_missions_v2_v1") == nil)
        #expect(defaults.object(forKey: "tutorial_completed_missions_v1") == nil)
    }

    @Test @MainActor func legacySevenLetterSaveWithUnavailableGoalIsPreservedForExplicitReplacement() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let seed = "абонент"
        let savedWords = ["абонент", "абоне"]
        let progress = GameProgressManager(defaults: defaults)
        progress.saveProgress(GameSnapshot(letters: Array(seed), foundWords: savedWords,
                                           validWords: savedWords + ["абнот"], score: 55, level: 2,
                                           seedWord: seed, seedWordFound: true))
        let originalLetters = Array(seed)
        let dictionary = DictionaryManager(settings: SettingsManager(defaults: defaults), dictionaryURL: nil)
        let vm = GameViewModel(dictionaryManager: dictionary, generator: LetterSetGenerator(dictionary: dictionary),
                               gameLogic: GameLogic(), progressManager: progress,
                               statsManager: StatsManager(defaults: defaults),
                               journeyProgressManager: JourneyProgressManager(defaults: defaults))
        #expect(vm.victoryThreshold == 0)
        #expect(!vm.hasAttainableVictoryThreshold)
        #expect(vm.foundWords == savedWords)
        #expect(!vm.isLevelPassed)
        let preserved = progress.loadProgress()
        #expect(vm.letters.sorted() == originalLetters.sorted())
        #expect(preserved?.letters.sorted() == originalLetters.sorted())
        #expect(Set(preserved?.foundWords ?? []) == Set(savedWords))
        #expect(preserved?.score == 55)
        #expect(preserved?.level == 2)
        #expect(preserved?.seedWord == seed)
    }

    @Test @MainActor func archivedResumeNeverOverwritesSameModeActiveGameAcrossRelaunch() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let activeID = UUID()
        let active = GameSnapshot(letters: Array("кот"), foundWords: ["ок"],
                                  validWords: ["кот", "ок", "то", "от"], score: 5, level: 2,
                                  pathMode: .freeThree, seedWord: "кот", seedWordFound: false,
                                  activeGameID: activeID)
        let archiveID = UUID()
        let archivedWords = ["кат", "так", "акт", "ка", "ат", "ак", "та", "тка"]
        let archived = GameSnapshot(letters: Array("кат"),
                                    foundWords: ["так", "акт", "ка", "ат", "ак", "та"],
                                    validWords: archivedWords, score: 30, level: 1,
                                    isLevelPassed: true, victoryRegistered: true,
                                    pathMode: .freeThree, seedWord: "кат", seedWordFound: false,
                                    activeGameID: archiveID)

        progress.saveProgress(archived)
        progress.saveProgress(active)
        let before = try #require(progress.loadProgress(pathMode: .freeThree))
        #expect(before.activeGameID == activeID)

        let resumed = GameViewModel(dictionaryManager: dictionary,
                                    generator: LetterSetGenerator(dictionary: dictionary),
                                    gameLogic: GameLogic(), progressManager: progress,
                                    statsManager: StatsManager(defaults: defaults),
                                    journeyProgressManager: JourneyProgressManager(defaults: defaults),
                                    archivedSnapshot: progress.wonGame(id: archiveID))
        resumed.tryAddWord("кат")
        #expect(resumed.score == 45)
        resumed.surrender()
        #expect(resumed.isSurrendered)
        resumed.dismissVictoryPrompt()

        let relaunchedProgress = GameProgressManager(defaults: defaults)
        let activeAfterRestart = try #require(relaunchedProgress.loadProgress(pathMode: .freeThree))
        #expect(activeAfterRestart.activeGameID == before.activeGameID)
        #expect(activeAfterRestart.letters == before.letters)
        #expect(activeAfterRestart.foundWords == before.foundWords)
        #expect(activeAfterRestart.validWords == before.validWords)
        #expect(activeAfterRestart.score == before.score)
        #expect(activeAfterRestart.level == before.level)
        #expect(activeAfterRestart.pathMode == before.pathMode)
        #expect(activeAfterRestart.seedWord == before.seedWord)
        #expect(activeAfterRestart.seedWordFound == before.seedWordFound)
        #expect(activeAfterRestart.isLevelPassed == before.isLevelPassed)
        #expect(activeAfterRestart.showWinDialog == before.showWinDialog)
        #expect(activeAfterRestart.victoryRegistered == before.victoryRegistered)
        #expect(activeAfterRestart.isSurrendered == before.isSurrendered)

        let archiveAfterRestart = try #require(relaunchedProgress.wonGame(id: archiveID))
        #expect(archiveAfterRestart.score == 45)
        #expect(archiveAfterRestart.seedWordFound == true)
        #expect(archiveAfterRestart.isSurrendered)
        #expect(archiveAfterRestart.foundWords.contains("кат"))
    }

    @Test @MainActor func ordinaryVictoryActuallyTransitionsAtThePerGameThreshold() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let words = ["карта", "кат", "кар", "ка", "ар", "так"]
        progress.saveProgress(letters: Array("карта"), foundWords: ["ка", "ар", "так", "кар"],
                              validWords: words, score: 20, level: 1,
                              seedWord: "карта", seedWordFound: false)
        let vm = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)

        #expect(vm.score < vm.victoryThreshold)
        #expect(vm.victoryThreshold == 25)
        #expect(!vm.showWinDialog)
        vm.tryAddWord("кат")
        #expect(vm.score == vm.victoryThreshold)
        #expect(vm.showWinDialog)
        #expect(vm.isLevelPassed)
    }

    @Test @MainActor func impossibleLegacySaveIsPreservedWithoutInventedVictory() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        defaults.set(["к", "о", "т"], forKey: "progress_letters")
        defaults.set(["ок"], forKey: "progress_foundWords")
        defaults.set(["кот", "кокок", "тотот", "коткот"], forKey: "progress_validWords")
        defaults.set(5, forKey: "progress_score")
        defaults.set(4, forKey: "progress_level")
        let progress = GameProgressManager(defaults: defaults)

        let vm = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        #expect(vm.letters == Array("кот"))
        #expect(vm.foundWords == ["ок"])
        #expect(vm.score == 5)
        #expect(vm.victoryThreshold == 0)
        #expect(!vm.isLevelPassed)
        #expect(progress.wonGames.isEmpty)

        let migrated = progress.loadProgress()
        #expect(migrated?.letters == Array("кот"))
        #expect(migrated?.foundWords == ["ок"])
        #expect(migrated?.score == 5)
        #expect(migrated?.victoryRegistered == false)
    }

    @Test @MainActor func seedWordBonusIsAddedOnceAndWinningGameCanBeSurrenderedForReading() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let words = ["карта", "ка", "ар", "рт", "та", "ат", "ра", "ак", "кр", "тр"]
        progress.saveProgress(letters: Array("карта"), foundWords: ["ка", "ар", "рт"],
                              validWords: words, score: 15, level: 1,
                              seedWord: "карта", seedWordFound: false)
        let vm = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)

        vm.tryAddWord("карта")
        #expect(vm.score == 45)
        #expect(vm.seedWordFound)
        #expect(progress.wonGames.count == 1)
        let scoreAfterSeed = vm.score
        vm.tryAddWord("карта")
        #expect(vm.score == scoreAfterSeed)
        #expect(progress.wonGames.count == 1)
        #expect(progress.wonGames[0].boardMaximumStars == 125)

        vm.surrender()
        #expect(vm.isLevelPassed)
        #expect(vm.isSurrendered)
        #expect(progress.wonGames[0].isSurrendered)
        #expect(progress.wonGames[0].foundWords == vm.foundWords)
        #expect(Set(progress.wonGames[0].validWords) == Set(words))
    }

    @Test @MainActor func surrenderBeforeVictoryCreatesNoArchiveAndDoesNotBlockNormalRedraw() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = SettingsManager(defaults: defaults)
        let dictionary = DictionaryManager(settings: settings, dictionaryURL: nil)
        let progress = GameProgressManager(defaults: defaults)
        let words: Set<String> = ["кот", "ок", "то", "от"]
        progress.saveProgress(letters: Array("кот"), foundWords: ["ок"], validWords: Array(words),
                              score: 5, level: 1, seedWord: "кот", seedWordFound: false)
        let vm = makeViewModel(dictionary: dictionary, progress: progress, defaults: defaults)
        vm.surrender()

        #expect(vm.isSurrendered)
        #expect(!vm.isLevelPassed)
        #expect(progress.wonGames.isEmpty)
        #expect(LetterSetGenerator.generateSet(from: words, letterCount: 3) != nil)
    }

    @Test func generatorSkipsBoardsWithNoNonSeedShortOrMediumWord() {
        let impossible: Set<String> = ["кот", "кокок", "тотот", "коткот"]
        #expect(LetterSetGenerator.generateSet(from: impossible, letterCount: 3) == nil)
        let viable: Set<String> = ["кот", "кок", "ок", "от"]
        #expect(LetterSetGenerator.generateSet(from: viable, letterCount: 3)?.seedWord != nil)
    }

    private func makeDefaults() -> (UserDefaults, String) {
        let suite = "WordStar.UnitTest.\(UUID().uuidString)"
        return (UserDefaults(suiteName: suite)!, suite)
    }

    private func makeViewModel(dictionary: DictionaryManager,
                               progress: GameProgressManager,
                               defaults: UserDefaults) -> GameViewModel {
        GameViewModel(dictionaryManager: dictionary,
                      generator: LetterSetGenerator(dictionary: dictionary),
                      gameLogic: GameLogic(),
                      progressManager: progress,
                      statsManager: StatsManager(defaults: defaults),
                      journeyProgressManager: JourneyProgressManager(defaults: defaults))
    }
}
