import Foundation
import SwiftUI

private enum GameSetPreparationResult: Sendable {
    case ready(LetterSet)
    case unreachable(String)
    case failed
}

enum PostWinMode: String, Codable, CaseIterable, Hashable {
    case normal
    case explorer
    case challenge
}

final class GameViewModel: ObservableObject {
    static let ordinaryVictoryScore = OrdinaryVictoryRules.target
    @Published var letters: [Character] = []
    @Published var level: Int = 1
    @Published var selectedLetters: [Character] = []
    @Published var result: String = ""
    @Published var validWords: [String] = []
    @Published var foundWords: [String] = []
    @Published var score: Int = 0
    @Published var scoringFeedback: String?
    @Published private(set) var tutorialIndependentWordFound = false
    @Published var showWinDialog = false
    @Published var lastResultSymbol: String?
    @Published var showOverlay = false
    @Published var isLevelPassed = false
    @Published var postWinMode: PostWinMode = .normal
    @Published var isSurrendered = false
    @Published private(set) var showAllWordsCelebration = false
    @Published private(set) var gestureTraces: [AtlasGestureTrace] = []
    @Published private(set) var seedWord: String?
    @Published private(set) var seedWordFound = false
    @Published private(set) var sourceWordMessage: String?
    @Published private(set) var isPreparing = false
    @Published private(set) var preparationFailed = false
    @Published private(set) var preparationFailureMessage: String?
    @Published private(set) var tutorialRecoveryMessage: String?

    private var tutorialSnapshotRecoveryReason: String?
    private var lastAddedChar: Character?
    private let dictionaryManager: DictionaryManager
    private let progressManager: GameProgressManager
    private let statsManager: StatsManager
    private let journeyProgressManager: JourneyProgressManager
    private let tutorialProgressManager: TutorialProgressManager
    private var victoryRegistered = false
    private var allWordsAchievementEarned = false
    private var activeGameID = UUID()
#if DEBUG
    var activeGameIdentifier: UUID { activeGameID }
#endif
    private var archivedGameID: UUID?
    private(set) var challengeBonusGranted = false
    private var requestID: UUID?
    private var preparationWorker: Task<GameSetPreparationResult, Never>?
    private var sourceWordMessageID = UUID()
    private var requestedPathMode: GamePathMode
    private var requestedChapterCount: Int?
    private var requestedTutorialMission: AtlasTutorialMission?
    private var requestedPostWinMode: PostWinMode = .normal

    let gameLogic: GameLogic
    private(set) var pathMode: GamePathMode = .free
    private(set) var chapterLetterCount: Int?
    private(set) var tutorialMission: AtlasTutorialMission?

    init(dictionaryManager: DictionaryManager, generator: LetterSetGenerator, gameLogic: GameLogic,
         forceNewGame: Bool = false, journeyChapterLetterCount: Int? = nil,
         progressManager: GameProgressManager = .shared,
         statsManager: StatsManager = .shared,
         journeyProgressManager: JourneyProgressManager = .shared,
         tutorialProgressManager: TutorialProgressManager = .shared,
         tutorialMission: AtlasTutorialMission? = nil,
         freeLetterCount: Int? = nil,
         guidedFiveIntroduction: Bool = false,
         resumeLegacyFreeThree: Bool = false,
         archivedSnapshot: GameSnapshot? = nil) {
        self.dictionaryManager = dictionaryManager
        self.gameLogic = gameLogic
        self.progressManager = progressManager
        self.statsManager = statsManager
        self.journeyProgressManager = journeyProgressManager
        self.tutorialProgressManager = tutorialProgressManager
        archivedGameID = archivedSnapshot?.activeGameID
        self.requestedPathMode = guidedFiveIntroduction ? .guidedFive
            : (tutorialMission != nil ? .tutorial : (resumeLegacyFreeThree ? .freeThree : (journeyChapterLetterCount == nil ? .free : .journey)))
        self.requestedChapterCount = journeyChapterLetterCount ?? (resumeLegacyFreeThree ? 3 : freeLetterCount)
        self.requestedTutorialMission = tutorialMission

        let savedProgress = archivedSnapshot
            ?? progressManager.loadProgress(pathMode: requestedPathMode == .free ? nil : requestedPathMode)
        if !forceNewGame, let saved = savedProgress {
            activeGameID = saved.activeGameID ?? UUID()
            letters = saved.letters
            validWords = Self.sortedWords(saved.validWords)
            foundWords = saved.foundWords
            score = saved.score
            level = saved.level
            postWinMode = saved.postWinMode
            isSurrendered = saved.isSurrendered
            allWordsAchievementEarned = saved.hasFoundAllWordsAchievement
            gestureTraces = saved.gestureTraces ?? []
            seedWord = saved.seedWord
            seedWordFound = saved.seedWord.map {
                saved.foundWords.contains($0) || (saved.seedWordFound ?? false)
            } ?? false
            isLevelPassed = saved.isLevelPassed
            showWinDialog = saved.showWinDialog && !isViewingArchivedGame
            victoryRegistered = saved.victoryRegistered
            challengeBonusGranted = saved.challengeBonusGranted ?? false
            tutorialIndependentWordFound = saved.hasTutorialIndependentWordAfterSON
            if saved.pathMode == .tutorial, let mission = saved.tutorialMission {
                pathMode = .tutorial
                self.tutorialMission = mission
                requestedTutorialMission = mission
                chapterLetterCount = nil
            } else if saved.pathMode == .freeThree {
                pathMode = .freeThree
                chapterLetterCount = nil
            } else if saved.pathMode == .guidedFive {
                pathMode = .guidedFive
                chapterLetterCount = nil
            } else if saved.pathMode == .journey,
               let count = saved.chapterLetterCount,
               AtlasJourney.chapterCounts.contains(count) {
                pathMode = .journey
                chapterLetterCount = count
            } else {
                pathMode = .free
                chapterLetterCount = nil
            }
            requestedPathMode = pathMode
            requestedChapterCount = chapterLetterCount
            requestedPostWinMode = postWinMode
            let keepCampaignLayout = pathMode == .tutorial && (isViewingArchivedGame || hasRecordedTutorialVictory)
            let correctedLetters = keepCampaignLayout ? nil : Self.correctedSavedLayout(saved: saved)
            if let correctedLetters { letters = correctedLetters }
            if !isViewingArchivedGame && isGuidedTutorialStage && !tutorialGoalReached && !hasRecordedTutorialVictory {
                // The saved flags describe presentation, not proof of a win.
                // Keep the words and stars and evaluate the current objective.
                showWinDialog = false
                isLevelPassed = false
                victoryRegistered = false
            }
            gameLogic.loadState(letters: letters, validWords: saved.validWords)

            if pathMode != .tutorial && hasFoundAllValidWords && !showWinDialog {
                // Surface old completed saves without changing their score or awarding a retroactive bonus.
                isLevelPassed = true
            }

            if !isViewingArchivedGame && saved.isLegacy && !saved.victoryRegistered {
                // Preserve the established migration result for old snapshots
                // that lack enough metadata to calculate a safe new threshold.
                let completed: Bool
                if pathMode == .tutorial {
                    // A legacy campaign save must satisfy its authored mission,
                    // not the unrelated free-play score threshold.
                    completed = tutorialGoalReached
                } else {
                    completed = hasAttainableVictoryThreshold
                        ? meetsCompletionCondition() : score >= Self.ordinaryVictoryScore
                }
                isLevelPassed = completed
                victoryRegistered = completed
                saveProgress()
            } else if !isViewingArchivedGame, pathMode != .tutorial, pathMode != .guidedFive,
                      !isSurrendered, !victoryRegistered, meetsCompletionCondition() {
                checkLevelCompletion(tutorialGoalWasReached: false)
                saveProgress()
            } else if let correctedLetters {
                progressManager.saveCorrectedLayout(from: saved, letters: correctedLetters,
                                                    archivedGameID: archivedGameID)
            }
            recalculateTutorialRecoveryIssues()
        }
    }

    private static func correctedSavedLayout(saved: GameSnapshot) -> [Character]? {
        let letters = saved.letters
        guard letters.count == 7 || letters.count == 9 else { return nil }

        let answer: String?
        if saved.pathMode == .tutorial, let mission = saved.tutorialMission {
            answer = mission.riddleAnswer(validWords: saved.validWords) ?? String(mission.letters)
        } else if let seedWord = saved.seedWord, seedWord.count == letters.count,
                  seedWord.sorted() == letters.sorted() {
            answer = seedWord
        } else {
            let candidates = Set(saved.validWords.filter {
                $0.count == letters.count && $0.sorted() == letters.sorted()
            })
            answer = candidates.count == 1 ? candidates.first : nil
        }

        guard let answer,
              AtlasBoardGeometry.readsAnswerAroundBoard(answer, letters: letters) else { return nil }
        var random = SystemRandomNumberGenerator()
        return AtlasBoardGeometry.safeRandomLayout(letters: letters, answer: answer, using: &random)
    }

    @MainActor func prepareInitialGameIfNeeded() {
        guard letters.isEmpty, !isPreparing else { return }
        requestNewSet(pathMode: requestedPathMode, chapterCount: requestedChapterCount,
                      postWinMode: requestedPostWinMode, tutorialMission: requestedTutorialMission)
    }

    @MainActor func retryPreparation() {
        guard preparationFailed else { return }
        requestNewSet(pathMode: requestedPathMode, chapterCount: requestedChapterCount,
                      postWinMode: requestedPostWinMode, tutorialMission: requestedTutorialMission)
    }

    @MainActor func cancelPreparation() {
        requestID = UUID()
        preparationWorker?.cancel()
        preparationWorker = nil
        isPreparing = false
        preparationFailed = false
        preparationFailureMessage = nil
    }

    @MainActor func startNewGame() {
        requestNewGame(letterCount: 5)
    }

    @MainActor func startNewGame(letterCount: Int) {
        requestNewGame(letterCount: letterCount)
    }

    @MainActor private func requestNewGame(letterCount: Int) {
        requestNewSet(pathMode: .free, chapterCount: letterCount, postWinMode: .normal,
                      freeLetterCount: letterCount)
    }

    @MainActor func startTutorialMission(_ mission: AtlasTutorialMission) {
        requestNewSet(pathMode: .tutorial, chapterCount: nil, postWinMode: .normal, tutorialMission: mission)
    }

    @MainActor func startNextChapter() {
        guard pathMode == .journey, let nextChapterLetterCount else { return }
        requestNewSet(pathMode: .journey, chapterCount: nextChapterLetterCount, postWinMode: .normal)
    }

    @MainActor func resetGame() {
        let resetLetterCount = pathMode == .free || pathMode == .freeThree ? letters.count : chapterLetterCount
        requestNewSet(pathMode: pathMode, chapterCount: resetLetterCount, postWinMode: postWinMode,
                      tutorialMission: tutorialMission)
    }

    @MainActor private func requestNewSet(pathMode newPathMode: GamePathMode, chapterCount: Int?, postWinMode newMode: PostWinMode,
                                          tutorialMission newMission: AtlasTutorialMission? = nil,
                                          freeLetterCount: Int? = nil) {
        guard archivedGameID == nil else { return }
        cancelPreparation()
        let request = UUID()
        requestID = request
        requestedPathMode = newPathMode
        requestedChapterCount = chapterCount
        requestedPostWinMode = newMode
        requestedTutorialMission = newMission
        preparationFailed = false
        preparationFailureMessage = nil
        isPreparing = true

        // DictionaryManager is read on the main actor; the worker receives only values.
        let wordSnapshot = dictionaryManager.getWords()
        let count = freeLetterCount ?? chapterCount ?? 5
        let worker = Task.detached(priority: .userInitiated) {
            if let newMission {
                let matching = AtlasTutorialMission.matchingWords(for: newMission, from: wordSnapshot)
                let reasons = newMission.reachabilityIssues(matchingWords: matching)
                if reasons.isEmpty,
                   let set = AtlasTutorialMission.makeSet(for: newMission, matchingWords: matching) {
                    return GameSetPreparationResult.ready(set)
                }
                return .unreachable(reasons.isEmpty
                    ? "Не удалось собрать поле для выбранных источников."
                    : reasons.joined(separator: " "))
            }
            if newPathMode == .guidedFive {
                return .ready(AtlasFiveLetterIntroduction.makeSet(from: wordSnapshot))
            }
            return LetterSetGenerator.generateSet(from: wordSnapshot, letterCount: count)
                .map(GameSetPreparationResult.ready) ?? .failed
        }
        preparationWorker = worker
        Task { @MainActor [weak self] in
            let result = await worker.value
            guard let self, self.requestID == request else { return }
            self.preparationWorker = nil
            self.isPreparing = false
            guard !Task.isCancelled else { return }
            guard case .ready(let prepared) = result else {
                self.preparationFailed = true
                if case .unreachable(let message) = result {
                    self.preparationFailureMessage = message
                }
                return
            }
            self.apply(prepared, pathMode: newPathMode, chapterCount: chapterCount, postWinMode: newMode,
                       tutorialMission: newMission)
        }
    }

    @MainActor private func apply(_ set: LetterSet, pathMode newPathMode: GamePathMode,
                       chapterCount: Int?, postWinMode newMode: PostWinMode,
                       tutorialMission newMission: AtlasTutorialMission? = nil) {
        gameLogic.load(set)
        letters = set.letters
        validWords = Self.sortedWords(set.words)
        foundWords = []
        activeGameID = UUID()
        gestureTraces = []
        seedWord = set.seedWord
        seedWordFound = false
        sourceWordMessage = nil
        sourceWordMessageID = UUID()
        score = 0
        scoringFeedback = nil
        level = 1
        result = ""
        showWinDialog = false
        tutorialIndependentWordFound = false
        allWordsAchievementEarned = false
        showAllWordsCelebration = false
        isSurrendered = false
        postWinMode = newMode
        isLevelPassed = false
        victoryRegistered = false
        challengeBonusGranted = false
        selectedLetters = []
        lastAddedChar = nil
        lastResultSymbol = nil
        showOverlay = false
        pathMode = newPathMode
        chapterLetterCount = newPathMode == .journey ? chapterCount : nil
        tutorialMission = newPathMode == .tutorial ? newMission : nil
        recalculateTutorialRecoveryIssues()
        saveProgress()
    }

    func selectPostWinMode(_ mode: PostWinMode) {
        guard pathMode != .tutorial, !isSurrendered, remainingValidWordCount > 0 else { return }
        postWinMode = mode
        isLevelPassed = false
        saveProgress()
    }

    func continueAfterVictory() {
        guard pathMode != .tutorial, !isSurrendered, remainingValidWordCount > 0 else { return }
        showAllWordsCelebration = false
        postWinMode = .normal
        showWinDialog = false
        saveProgress()
    }

    func dismissVictoryPrompt() {
        guard victoryRegistered else { return }
        showAllWordsCelebration = false
        showWinDialog = false
        saveProgress()
    }

    func continueTutorialAfterGoal() {
        guard isGuidedTutorialStage, !isViewingArchivedGame, tutorialGoalReached, remainingValidWordCount > 0 else { return }
        showWinDialog = false
        saveProgress()
    }

    var hasRecordedTutorialVictory: Bool {
        guard pathMode == .tutorial, let tutorialMission else { return false }
        return victoryRegistered && (isViewingArchivedGame
            || tutorialProgressManager.completedMissions.contains(tutorialMission.rawValue))
    }

    /// Full-bank reachability is independent of play and is recalculated only
    /// when a snapshot is loaded or a new set is applied.
    private func recalculateTutorialRecoveryIssues() {
        guard !isViewingArchivedGame, pathMode == .tutorial,
              let tutorialMission,
              !isSurrendered, !victoryRegistered, !hasRecordedTutorialVictory,
              !tutorialGoalReached else {
            tutorialSnapshotRecoveryReason = nil
            tutorialRecoveryMessage = nil
            return
        }

        let issues = tutorialMission.restoredSnapshotRecoveryIssues(matchingWords: Set(validWords))
        tutorialSnapshotRecoveryReason = issues.isEmpty ? nil : issues.joined(separator: " ")
        updateTutorialRecoveryPresentation()
    }

    /// Updates only the small current-state label; it does not rebuild the
    /// word set or recalculate its maximum score.
    private func updateTutorialRecoveryPresentation() {
        guard !isViewingArchivedGame, pathMode == .tutorial,
              !isSurrendered, !victoryRegistered, !hasRecordedTutorialVictory,
              !tutorialGoalReached else {
            tutorialRecoveryMessage = nil
            return
        }

        if let tutorialSnapshotRecoveryReason {
            tutorialRecoveryMessage = tutorialSnapshotRecoveryReason
        } else if remainingValidWordCount == 0 {
            tutorialRecoveryMessage = "Все слова из сохранённого набора уже найдены, но цель миссии не выполнена."
        } else {
            tutorialRecoveryMessage = nil
        }
    }

    var canDrawAnotherBoard: Bool {
        !isViewingArchivedGame && ((pathMode != .free && pathMode != .freeThree)
            || tutorialProgressManager.isFreeFlightUnlocked(letterCount: letters.count))
    }

    func finishTutorialStage() {
        guard isGuidedTutorialStage, !isViewingArchivedGame, !isSurrendered, tutorialGoalReached else { return }
        if pathMode == .tutorial {
            guard victoryRegistered || registerTutorialVictory() else { return }
        } else {
            tutorialProgressManager.finishFiveLetterIntroduction()
            victoryRegistered = true
        }
        isLevelPassed = true
        showWinDialog = false
        saveProgress()
    }

    @discardableResult
    private func registerTutorialVictory() -> Bool {
        guard !isViewingArchivedGame, !isSurrendered, tutorialGoalReached,
              let tutorialMission, tutorialProgressManager.openMission == tutorialMission else { return false }
        victoryRegistered = true
        return true
    }

    func surrender() {
        guard !isSurrendered, remainingValidWordCount > 0 else { return }
        if pathMode == .tutorial {
            if !victoryRegistered { registerTutorialVictory() }
            showWinDialog = false
        }
        isSurrendered = true
        updateTutorialRecoveryPresentation()
        saveProgress()
    }

    func dismissAllWordsCelebration() {
        showAllWordsCelebration = false
    }

    func confirmWinDialog() {
        showWinDialog = false
        isLevelPassed = true
        saveProgress()
    }

    private func saveProgress() {
        let snapshot = GameSnapshot(letters: letters, foundWords: foundWords, validWords: validWords,
                                    score: score, level: level, postWinMode: postWinMode,
                                    isSurrendered: isSurrendered, isLevelPassed: isLevelPassed,
                                    showWinDialog: showWinDialog, victoryRegistered: victoryRegistered,
                                    gestureTraces: gestureTraces,
                                    pathMode: pathMode == .free ? nil : pathMode,
                                    chapterLetterCount: chapterLetterCount,
                                    seedWord: seedWord, seedWordFound: seedWordFound,
                                    tutorialMission: tutorialMission,
                                    challengeBonusGranted: challengeBonusGranted,
                                    tutorialGoalReached: tutorialGoalReached,
                                    tutorialIndependentWordFound: tutorialIndependentWordFound,
                                    allWordsFoundByPlayer: allWordsAchievementEarned,
                                    activeGameID: activeGameID)
        let wasOpen = pathMode == .tutorial && tutorialProgressManager.openMission == tutorialMission
        let confirmed = pathMode == .tutorial && victoryRegistered
            && (hasRecordedTutorialVictory || (wasOpen && tutorialGoalReached))
        progressManager.saveProgress(snapshot, archivedGameID: archivedGameID, campaignVictoryConfirmed: confirmed)
        if !isViewingArchivedGame, wasOpen, confirmed, let tutorialMission {
            tutorialProgressManager.finishLesson(tutorialMission)
            if [5, 15, 25].contains(tutorialMission.rawValue) {
                journeyProgressManager.unlockNext(after: tutorialMission.chapterLetterCount)
            }
        }
    }

    func recordGestureTrace(_ trace: AtlasGestureTrace) {
        guard foundWords.contains(trace.word), !gestureTraces.contains(where: { $0.word == trace.word }) else { return }
        gestureTraces.append(trace)
        saveProgress()
    }

    func loadState(letters: [Character], validWords: [String], foundWords: Set<String>) {
        self.letters = letters
        self.validWords = Self.sortedWords(validWords)
        self.foundWords = Array(foundWords)
    }

    func validateWord() {
        let word = selectedLetters.map { String($0) }.joined()
        tryAddWord(word)
        clearSelection()
    }

    private func checkLevelCompletion(tutorialGoalWasReached: Bool) {
        guard !isViewingArchivedGame else { return }
        if isGuidedTutorialStage {
            if !tutorialGoalWasReached && tutorialGoalReached {
                if pathMode == .tutorial { registerTutorialVictory() }
                showWinDialog = true
            }
            return
        }
        guard meetsCompletionCondition(), !victoryRegistered else { return }
        victoryRegistered = true
        isLevelPassed = true
        showWinDialog = true

        if pathMode == .journey, let chapterLetterCount {
            statsManager.registerJourneyVictory(chapterCount: chapterLetterCount)
            journeyProgressManager.unlockNext(after: chapterLetterCount)
        } else {
            statsManager.registerGame(level: String(level), mode: .normal, won: true)
        }
    }

    private func meetsCompletionCondition() -> Bool {
        guard victoryThreshold > 0, victoryProgressScore >= victoryThreshold else { return false }
        let foundValidWords = Set(foundWords).intersection(validWords)
        let required = OrdinaryVictoryRules.minimumDistinctWords(for: letters.count)
        guard foundValidWords.count >= required else { return false }
        if pathMode == .journey, let chapterLetterCount, chapterLetterCount == 3 || chapterLetterCount == 5 {
            return foundValidWords.count >= chapterLetterCount
        }
        return true
    }

    var victoryThreshold: Int {
        OrdinaryVictoryRules.threshold(words: validWords, letterCount: letters.count, seedWord: seedWord)
    }

    var showsDistinctWordVictoryGoal: Bool {
        pathMode == .free && OrdinaryVictoryRules.minimumDistinctWords(for: letters.count) >= 7
    }

    var hasAttainableVictoryThreshold: Bool { victoryThreshold > 0 }
    private var baseFoundWordScore: Int {
        OrdinaryVictoryRules.baseScore(foundWords: foundWords, validWords: validWords)
    }
    /// Stars that count toward victory. Includes the normal source-word award,
    /// but deliberately excludes the full-set completion bonus.
    var victoryProgressScore: Int {
        baseFoundWordScore + (seedWordFound && seedWord.map(validWords.contains) == true ? 10 : 0)
    }
    var scorePresentation: GameScorePresentation {
        GameScorePresentation.make(earnedScore: score, foundWords: foundWords,
                                   validWords: validWords, seedWord: seedWord,
                                   seedWordFound: seedWordFound, pathMode: pathMode,
                                   victoryThreshold: victoryThreshold,
                                   fullSetBonusIsAvailable: challengeBonusGranted || remainingValidWordCount > 0,
                                   letterCount: letters.count,
                                   tutorialMission: tutorialMission,
                                   isVictory: isLevelPassed, victoryRegistered: victoryRegistered)
    }
    var isViewingArchivedGame: Bool { archivedGameID != nil }

    func tryAddWord(_ word: String) {
        guard !isSurrendered, pathMode != .tutorial || !isLevelPassed || isViewingArchivedGame else { return }
        if pathMode == .tutorial, tutorialMission == .firstStars, !isViewingArchivedGame,
           !foundWords.contains("сон"), word != "сон" {
            // The first move is a demonstration. Do not let a shorter valid word
            // advance the score, found-word list or the authored objective first.
            result = "Сначала соберите СОН"
            lastResultSymbol = "❌"
            return
        }
        if gameLogic.isValidWord(word), !foundWords.contains(word) {
            let tutorialGoalWasReached = tutorialGoalReached
            let demonstrationWasAlreadyFound = foundWords.contains("сон")
            let hadAllWordsBeforeAdding = allWordsAchievementEarned
            foundWords.append(word)
            if pathMode == .tutorial, tutorialMission == .firstStars,
               demonstrationWasAlreadyFound, word != "сон" {
                tutorialIndependentWordFound = true
            }
            let isNewSeedWord = seedWord != nil && word == seedWord && !seedWordFound
            let earned = Self.stars(forLength: word.count)
            score += earned
            if pathMode == .tutorial, tutorialMission == .firstStars {
                scoringFeedback = "+\(earned) ★ за «\(word)»"
            }
            result = "✅ \(word)"
            lastResultSymbol = "✅"
            statsManager.registerFound(word: word)

            if isNewSeedWord {
                seedWordFound = true
                score += 10
                showSourceWordMessage("Исходное слово · +10 ★")
            }

            if hasFoundAllValidWords {
                allWordsAchievementEarned = true
                if !hadAllWordsBeforeAdding { showAllWordsCelebration = true }
                if pathMode != .tutorial { awardFullSetBonusIfComplete() }
            }
            checkLevelCompletion(tutorialGoalWasReached: tutorialGoalWasReached)
            if !isViewingArchivedGame && isGuidedTutorialStage && hasFoundAllValidWords && tutorialGoalReached { showWinDialog = true }
            if showWinDialog { showAllWordsCelebration = false }
            if pathMode == .tutorial && (tutorialGoalReached || remainingValidWordCount == 0) {
                updateTutorialRecoveryPresentation()
            }
            saveProgress()
        } else {
            result = "❌"
            lastResultSymbol = "❌"
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { self.lastResultSymbol = nil }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in self?.scoringFeedback = nil }
    }

    private func awardFullSetBonusIfComplete() {
        guard !challengeBonusGranted, !validWords.isEmpty,
              Set(foundWords) == Set(validWords) else { return }
        let bonus = Set(validWords).count * 5
        score += bonus
        challengeBonusGranted = true
        result += " 🎁 +\(bonus) бонусных очков за полный набор!"
        scoringFeedback = "+\(bonus) ★ за полный набор"
    }

    static func stars(forLength length: Int) -> Int {
        switch length {
        case 2...3: 5
        case 4: 10
        case 5: 20
        case 6: 30
        case 7: 50
        case let n where n > 7: 50 + (n - 7) * 10
        default: 0
        }
    }

    var maximumStars: Int {
        scorePresentation.maximumEarnableScore
    }

    var isGuidedTutorialStage: Bool { pathMode == .tutorial || pathMode == .guidedFive }

    var tutorialMissionProgress: Int {
        Set(foundWords).intersection(tutorialCoreWords).count
    }

    var tutorialCoreWords: Set<String> {
        guard let mission = tutorialMission else { return [] }
        return mission.coreWords(for: letters, validWords: validWords) ?? []
    }

    var tutorialCoreProgress: String? {
        guard let mission = tutorialMission else { return nil }
        let total = tutorialCoreWords.count
        let found = tutorialMissionProgress
        let percent = total == 0 ? 0 : found * 100 / total
        return "Основные слова: \(found)/\(total) · \(percent)%"
    }

    var tutorialCoreMaximumStars: Int {
        tutorialCoreWords.reduce(0) { $0 + Self.stars(forLength: $1.count) }
    }

    var tutorialCoreBonusSummary: String? {
        guard tutorialMission != nil else { return nil }
        return "Дополнительных слов: \(tutorialBonusWordsFound) · основные слова до \(tutorialCoreMaximumStars) ★"
    }

    var tutorialBonusWordsFound: Int {
        guard tutorialMission != nil else { return 0 }
        return Set(foundWords).subtracting(tutorialCoreWords).count
    }

    var tutorialObjectiveProgress: String? {
        if pathMode == .guidedFive {
            let longWordFound = foundWords.contains { $0.count >= AtlasFiveLetterIntroduction.requiredLongWordLength }
            let longWordText = longWordFound ? "найдено" : "нужно одно от 3 букв"
            return "До цели: \(min(score, AtlasFiveLetterIntroduction.requiredStars))/15 ★ · слово от 3 букв: \(longWordText)"
        }
        guard let mission = tutorialMission else { return nil }
        if mission == .firstStars {
            return "До цели: \(min(score, 10))/10 ★ · основные слова: \(tutorialMissionProgress)/2"
        }
        let count = mission.chapterLetterCount
        let found = Set(foundWords)
        let riddle = mission.riddleAnswer(validWords: validWords).map(found.contains) == true ? "решена" : "не решена"
        let goalWords = AtlasJourney.campaignWordGoal(count)
        let stars = campaignBaseFoundScore
        let goalStars = AtlasJourney.campaignStarGoal(count)
        return "Слова: \(min(found.intersection(validWords).count, goalWords))/\(goalWords) · \(min(stars, goalStars))/\(goalStars) ★ · загадка \(riddle)"
    }

    var tutorialGoalReached: Bool {
        if pathMode == .guidedFive {
            return score >= AtlasFiveLetterIntroduction.requiredStars
                && foundWords.contains { $0.count >= AtlasFiveLetterIntroduction.requiredLongWordLength }
        }
        guard let mission = tutorialMission else { return false }
        return mission.meetsGoal(foundWords: foundWords, validWords: validWords, score: score,
                                 independentWordFound: tutorialIndependentWordFound)
    }

    private var campaignBaseFoundScore: Int {
        OrdinaryVictoryRules.baseScore(foundWords: foundWords, validWords: validWords)
    }

    private func showSourceWordMessage(_ message: String) {
        let messageID = UUID()
        sourceWordMessageID = messageID
        sourceWordMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) { [weak self] in
            guard let self, self.sourceWordMessageID == messageID else { return }
            self.sourceWordMessage = nil
        }
    }

    func addLetter(_ letter: Character) { selectedLetters.append(letter) }
    func clearSelection() { selectedLetters.removeAll(); result = ""; lastAddedChar = nil }
    func getFoundWordCount() -> Int { foundWords.count }
    func getTotalValidWordCount() -> Int { gameLogic.getValidWords().count }
    func getWord() -> String { selectedLetters.map { String($0) }.joined() }

    var chapterGoal: Int? { pathMode == .journey ? chapterLetterCount : nil }
    var nextChapterLetterCount: Int? {
        guard pathMode == .journey, let chapterLetterCount else { return nil }
        return journeyProgressManager.nextOpenChapter(after: chapterLetterCount)
    }
    var chapterProgress: Int { Set(foundWords).intersection(validWords).filter { $0.count >= 2 }.count }
    var chapterGoalDescription: String? {
        guard let chapterGoal else { return nil }
        return "Цель главы: \(chapterGoal) разных слов и не меньше \(victoryThreshold) ★"
    }
    var chapterGoalProgress: String? {
        guard let chapterGoal else { return nil }
        return "Слова: \(min(chapterProgress, chapterGoal))/\(chapterGoal) · \(min(victoryProgressScore, victoryThreshold))/\(victoryThreshold) ★"
    }

    var remainingValidWordCount: Int {
        Set(validWords.map(GameSnapshot.normalizeWord))
            .subtracting(Set(foundWords.map(GameSnapshot.normalizeWord))).count
    }
    var hasFoundAllValidWords: Bool {
        GameSnapshot.wordsAreComplete(found: foundWords, valid: validWords)
    }
    var archiveRevealedSourceWord: String? {
        guard isViewingArchivedGame else { return nil }
        return GameSnapshot.revealedSourceWord(isSurrendered: isSurrendered, seedWord: seedWord,
                                              validWords: validWords, tutorialMission: tutorialMission,
                                              letters: letters)
    }
    var archiveStatusLabel: String? {
        guard isViewingArchivedGame else { return nil }
        if isSurrendered { return "Ответы раскрыты" }
        return allWordsAchievementEarned ? "Все слова" : nil
    }

    private static func sortedWords<S: Sequence>(_ words: S) -> [String] where S.Element == String {
        words.sorted { $0.count == $1.count ? $0 < $1 : $0.count > $1.count }
    }
}
