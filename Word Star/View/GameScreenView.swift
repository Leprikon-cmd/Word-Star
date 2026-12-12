import SwiftUI

private struct AtlasConstellationBirthEvent: Equatable {
    let id: Int
    let word: String
}

struct GameScreenView: View {
    let forceNewGame: Bool
    let journeyChapterLetterCount: Int?
    let tutorialMission: AtlasTutorialMission?
    let guidedFiveIntroduction: Bool
    let freeLetterCount: Int?
    let onShowJourneyMap: () -> Void
    let onFinishTutorialStage: () -> Void
    let onSkipTutorial: () -> Void
    let onExitTutorialToHome: () -> Void
    let onExitArchive: () -> Void
    let onOpenSettings: () -> Void
    @StateObject private var viewModel: GameViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var showWordList = false
    @State private var confirmRestart = false
    @State private var confirmSurrender = false
    @State private var revealingConstellation = false
    @State private var clearTransientEffectsToken = 0
    @State private var meteorToken = 0
    @State private var constellationRequestToken = 0
    @State private var constellationBirthToken = 0
    @State private var constellationBirthEvent: AtlasConstellationBirthEvent?
    @State private var requestedConstellationWord: String?
    @State private var highlightedConstellationWord: String?
    @State private var requestedDefinitionWord: String?
    @State private var confirmNextChapterReplacement = false
    @State private var didFinishTutorialStage = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var shouldShowWinFlow: Bool {
        viewModel.showWinDialog && !revealingConstellation
    }

    init(forceNewGame: Bool, journeyChapterLetterCount: Int? = nil,
         tutorialMission: AtlasTutorialMission? = nil, freeLetterCount: Int? = nil,
         guidedFiveIntroduction: Bool = false,
         progressManager: GameProgressManager = .shared,
         statsManager: StatsManager = .shared,
         journeyProgressManager: JourneyProgressManager = .shared,
         tutorialProgressManager: TutorialProgressManager = .shared,
         dictionaryManager: DictionaryManager = .shared,
         archivedSnapshot: GameSnapshot? = nil,
         resumeLegacyFreeThree: Bool = false,
         onShowJourneyMap: @escaping () -> Void = {},
         onFinishTutorialStage: @escaping () -> Void = {},
         onSkipTutorial: @escaping () -> Void = {},
         onExitTutorialToHome: @escaping () -> Void = {},
         onExitArchive: @escaping () -> Void = {},
         onOpenSettings: @escaping () -> Void = {}) {
        self.forceNewGame = forceNewGame
        self.journeyChapterLetterCount = journeyChapterLetterCount
        self.tutorialMission = tutorialMission
        self.guidedFiveIntroduction = guidedFiveIntroduction
        self.freeLetterCount = freeLetterCount
        self.onShowJourneyMap = onShowJourneyMap
        self.onFinishTutorialStage = onFinishTutorialStage
        self.onSkipTutorial = onSkipTutorial
        self.onExitTutorialToHome = onExitTutorialToHome
        self.onExitArchive = onExitArchive
        self.onOpenSettings = onOpenSettings
        _viewModel = StateObject(wrappedValue: {
            return GameViewModel(dictionaryManager: dictionaryManager,
                                 generator: LetterSetGenerator(dictionary: dictionaryManager),
                                 gameLogic: GameLogic(), forceNewGame: forceNewGame,
                                 journeyChapterLetterCount: journeyChapterLetterCount,
                                 progressManager: progressManager,
                                 statsManager: statsManager,
                                 journeyProgressManager: journeyProgressManager,
                                 tutorialProgressManager: tutorialProgressManager,
                                 tutorialMission: tutorialMission,
                                 freeLetterCount: freeLetterCount,
                                 guidedFiveIntroduction: guidedFiveIntroduction,
                                 resumeLegacyFreeThree: resumeLegacyFreeThree,
                                 archivedSnapshot: archivedSnapshot)
        }())
    }

    #if DEBUG
    init(fixture: GameViewModel) {
        self.forceNewGame = false
        self.journeyChapterLetterCount = nil
        self.tutorialMission = nil
        self.guidedFiveIntroduction = false
        self.freeLetterCount = nil
        self.onShowJourneyMap = {}
        self.onFinishTutorialStage = {}
        self.onSkipTutorial = {}
        self.onExitTutorialToHome = {}
        self.onExitArchive = {}
        self.onOpenSettings = {}
        _viewModel = StateObject(wrappedValue: fixture)
    }
    #endif

    private var modeTitle: String {
        if let mission = viewModel.tutorialMission {
            return mission.rawValue <= 5
                ? "Первые звёзды · миссия \(mission.rawValue)"
                : "Миссия \(mission.rawValue) · \(AtlasJourney.letterCountLabel(mission.chapterLetterCount))"
        }
        if viewModel.pathMode == .guidedFive { return "Вводная партия · 5 букв" }
        if viewModel.pathMode == .freeThree { return "Свободный полёт · 3 буквы" }
        if viewModel.pathMode == .journey, let count = viewModel.chapterLetterCount {
            return AtlasJourney.chapterLabel(count)
        }
        return "Свободная игра · \(AtlasJourney.letterCountLabel(viewModel.letters.count))"
    }

    #if DEBUG
    private var e2eWordChoices: [String] {
        if let mission = viewModel.tutorialMission {
            if mission == .firstStars { return ["со", "сон", "нос", "он"] }
            return Array(mission.coreWords).sorted()
        } else if viewModel.pathMode == .guidedFive {
            return ["хобот"]
        } else {
            return []
        }
    }
    #endif

    private func finishTutorialStage() {
        guard !didFinishTutorialStage else { return }
        viewModel.finishTutorialStage()
        guard viewModel.pathMode == .tutorial ? viewModel.hasRecordedTutorialVictory : viewModel.isLevelPassed else { return }
        didFinishTutorialStage = true
        onFinishTutorialStage()
    }

    private var tutorialHint: String? {
        guard viewModel.tutorialMission == .firstStars, !viewModel.isViewingArchivedGame else { return nil }
        return viewModel.foundWords.contains("сон")
            ? "Теперь собери другое слово из этих букв."
            : "Первый ход: проведите по буквам С → О → Н."
    }

    var body: some View {
        ZStack {
            AtlasSky()
            AtlasMeteorEffect(token: meteorToken, reduceMotion: reduceMotion)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            ScrollViewReader { scrollProxy in
                GeometryReader { proxy in
                    ScrollView {
                        gameContent(size: proxy.size)
                            .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .top)
                    }
                    .scrollIndicators(.visible)
                }
                .onChange(of: constellationRequestToken) { _ in
                    guard let word = requestedConstellationWord,
                          let rowID = constellationRowID(containing: word, in: viewModel.foundWords) else { return }
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) {
                        scrollProxy.scrollTo(rowID, anchor: .bottom)
                    }
                }
            }
            if viewModel.showWinDialog && (!viewModel.isGuidedTutorialStage || viewModel.tutorialGoalReached)
                && !revealingConstellation && !viewModel.isPreparing && !viewModel.preparationFailed && !confirmNextChapterReplacement {
                AtlasModal(title: viewModel.pathMode == .tutorial ? "Миссия пройдена" : (viewModel.pathMode == .journey ? "Глава пройдена" : "Уровень пройден")) {
                    if viewModel.isGuidedTutorialStage {
                        Text(viewModel.hasFoundAllValidWords
                             ? "Все слова найдены! Найдено \(viewModel.foundWords.count) из \(viewModel.validWords.count). Положенные звёзды уже начислены."
                             : "Цель выполнена. Можно закончить этап или продолжить на этом поле.")
                            .font(.body).multilineTextAlignment(.center)
                        if viewModel.pathMode == .guidedFive {
                            Text("Цель вводной партии: 15 ★ и одно слово от 3 букв.")
                                .font(.caption).multilineTextAlignment(.center)
                                .accessibilityIdentifier("atlas-guided-five-objective")
                        }
                        if viewModel.hasFoundAllValidWords {
                            Button("Дальше") { finishTutorialStage() }
                                .buttonStyle(AtlasButtonStyle(primary: true))
                                .accessibilityIdentifier("atlas-tutorial-next")
                        } else if viewModel.tutorialGoalReached {
                            Button("Завершить миссию") { finishTutorialStage() }
                                .buttonStyle(AtlasButtonStyle(primary: true))
                                .accessibilityIdentifier("atlas-tutorial-finish")
                            Button(viewModel.pathMode == .tutorial
                                   ? "Продолжить · осталось \(remainingWordsCountLabel)"
                                   : "Доиграть · осталось \(remainingWordsCountLabel)") {
                                viewModel.continueTutorialAfterGoal()
                            }
                            .buttonStyle(AtlasButtonStyle())
                            .accessibilityIdentifier("atlas-tutorial-continue")
                        }
                        if viewModel.pathMode == .tutorial && !viewModel.isSurrendered
                            && viewModel.remainingValidWordCount > 0 {
                            Button("Открыть все слова") { confirmSurrender = true }
                                .buttonStyle(AtlasButtonStyle())
                                .accessibilityIdentifier("atlas-campaign-open-words")
                        }
                        if viewModel.tutorialMission == .firstStars || viewModel.pathMode == .guidedFive {
                            Button("Пропустить обучение", action: onSkipTutorial)
                                .buttonStyle(AtlasButtonStyle())
                        }
                    } else {
                        nonTutorialVictoryActions
                    }
                }
            } else if viewModel.isLevelPassed && viewModel.isGuidedTutorialStage && !viewModel.isViewingArchivedGame
                && !viewModel.isSurrendered
                && !revealingConstellation && !viewModel.isPreparing && !viewModel.preparationFailed {
                AtlasModal(title: "Этап завершён") {
                    Button("Дальше") { finishTutorialStage() }
                        .buttonStyle(AtlasButtonStyle(primary: true))
                        .accessibilityIdentifier("atlas-tutorial-resume-next")
                }
            }
            if viewModel.showAllWordsCelebration && !viewModel.showWinDialog
                && !revealingConstellation && !viewModel.isPreparing && !viewModel.preparationFailed {
                AtlasModal(title: "Все слова найдены!") {
                    Text("Найдено \(viewModel.foundWords.count) из \(viewModel.validWords.count).")
                        .font(.body).multilineTextAlignment(.center)
                        .accessibilityIdentifier("atlas-all-words-found")
                    Button("Список слов") { viewModel.dismissAllWordsCelebration(); showWordList = true }
                        .buttonStyle(AtlasButtonStyle())
                        .accessibilityIdentifier("atlas-all-words-list")
                    Button("Продолжить") { viewModel.dismissAllWordsCelebration() }
                        .buttonStyle(AtlasButtonStyle(primary: true))
                        .accessibilityIdentifier("atlas-all-words-continue")
                    if viewModel.isViewingArchivedGame {
                        Button("К пройденным партиям") { viewModel.dismissAllWordsCelebration(); onExitArchive() }
                            .buttonStyle(AtlasButtonStyle())
                    } else if viewModel.isLevelPassed {
                        Button("Завершить партию") {
                            viewModel.dismissAllWordsCelebration()
                            viewModel.dismissVictoryPrompt()
                            dismiss()
                        }
                        .buttonStyle(AtlasButtonStyle())
                    }
                }
            }
            if viewModel.isSurrendered && !viewModel.showWinDialog
                && !viewModel.isViewingArchivedGame
                && (!viewModel.isLevelPassed || viewModel.pathMode == .tutorial)
                && !viewModel.isPreparing && !viewModel.preparationFailed
                && !confirmNextChapterReplacement {
                AtlasModal(title: viewModel.hasFoundAllValidWords ? "Все слова найдены" : "Партия завершена") {
                    if viewModel.pathMode == .tutorial {
                        Text(viewModel.hasRecordedTutorialVictory
                             ? "Миссия зачтена. Ответы раскрыты."
                             : "Миссия сдана. Ответы раскрыты, прогресс кампании не изменился.")
                            .multilineTextAlignment(.center)
                        Button("Список слов") { showWordList = true }
                            .buttonStyle(AtlasButtonStyle())
                            .accessibilityIdentifier("atlas-terminal-word-list")
                        if viewModel.hasRecordedTutorialVictory {
                            Button("Дальше") { finishTutorialStage() }
                                .buttonStyle(AtlasButtonStyle(primary: true))
                                .accessibilityIdentifier("atlas-tutorial-next")
                        } else {
                            Button("Попробовать снова") { requestRestart() }
                                .buttonStyle(AtlasButtonStyle(primary: true))
                        }
                        Button("К списку миссий") { onShowJourneyMap() }
                            .buttonStyle(AtlasButtonStyle())
                            .accessibilityIdentifier("atlas-surrendered-campaign-map")
                    } else {
                        nonTutorialVictoryActions
                    }
                }
            }
            if viewModel.isPreparing {
                AtlasModal(title: "Собираем звёзды…") {
                    ProgressView().tint(AtlasTheme.gold)
                    Button("Отмена") {
                        viewModel.cancelPreparation()
                        if viewModel.letters.isEmpty { dismiss() }
                    }
                    .buttonStyle(AtlasButtonStyle())
                }
            } else if viewModel.preparationFailed {
                AtlasModal(title: viewModel.preparationFailureMessage == nil
                           ? "Не удалось подобрать набор с выбранными словарями"
                           : "Миссия недостижима с выбранными источниками") {
                    if let message = viewModel.preparationFailureMessage {
                        Text(message + " Включите дополнительные источники в настройках.")
                            .font(.body).multilineTextAlignment(.center)
                        Button("Настройки словарей", action: onOpenSettings)
                            .buttonStyle(AtlasButtonStyle(primary: true))
                            .accessibilityIdentifier("atlas-campaign-unreachable-settings")
                    } else {
                        Button("Повторить") { viewModel.retryPreparation() }
                            .buttonStyle(AtlasButtonStyle(primary: true))
                    }
                    Button(viewModel.letters.isEmpty ? "Назад" : "Вернуться к партии") {
                        viewModel.cancelPreparation()
                        if viewModel.letters.isEmpty { dismiss() }
                    }
                    .buttonStyle(AtlasButtonStyle())
                }
            }
            if confirmNextChapterReplacement {
                AtlasModal(title: "Начать следующую главу?") {
                    Text("Текущая партия будет заменена. Если подбор не удастся или его отменить, она сохранится.")
                        .font(.body).multilineTextAlignment(.center)
                    Button("Продолжить") {
                        confirmNextChapterReplacement = false
                        clearTransientEffectsToken += 1
                        viewModel.startNextChapter()
                    }
                    .buttonStyle(AtlasButtonStyle(primary: true))
                    Button("Отмена") { confirmNextChapterReplacement = false }
                        .buttonStyle(AtlasButtonStyle())
                }
            }
        }
        .foregroundStyle(AtlasTheme.ivory)
        .tint(AtlasTheme.ivory)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .sheet(isPresented: $showWordList) {
            // Preserve existing reveal/definition semantics until the reading-screen stage.
            WordListOverlay(viewModel: viewModel) { showWordList = false }
                .presentationDragIndicator(.visible)
        }
        .alert("Начать заново?", isPresented: $confirmRestart) {
            Button("Начать заново", role: .destructive) { clearTransientEffectsToken += 1; viewModel.resetGame() }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text(viewModel.tutorialRecoveryMessage == nil
                 ? "Слова и очки текущей партии будут сброшены."
                 : "Сначала подберём поле по выбранным словарям. Сохранённая партия останется, если подбор отменить или он не удастся.")
        }
        .alert("Раскрыть все слова?", isPresented: $confirmSurrender) {
            Button("Сдаться и открыть все слова", role: .destructive) {
                viewModel.surrender()
                showWordList = true
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("После сдачи ввод слов станет недоступен.")
        }
        .onChange(of: clearTransientEffectsToken) { _ in meteorToken = 0 }
        .onChange(of: viewModel.letters) { _ in
            meteorToken = 0
            constellationBirthEvent = nil
        }
        .onAppear {
            viewModel.prepareInitialGameIfNeeded()
        }
        .onDisappear {
            meteorToken = 0
            revealingConstellation = false
            constellationBirthEvent = nil
            if viewModel.isPreparing { viewModel.cancelPreparation() }
        }
    }

    @ViewBuilder private var nonTutorialVictoryActions: some View {
        if viewModel.hasFoundAllValidWords {
            Text("Все слова найдены! Найдено \(viewModel.foundWords.count) из \(viewModel.validWords.count).")
                .font(.body.weight(.medium))
                .accessibilityIdentifier("atlas-all-words-found")
        } else if viewModel.isSurrendered {
            Text("Партия сдана. Осталось \(remainingWordsCountLabel)")
                .font(.body).multilineTextAlignment(.center)
                .accessibilityIdentifier("atlas-surrendered-remaining")
        } else if viewModel.remainingValidWordCount > 0 {
            Text("Осталось слов: \(viewModel.remainingValidWordCount)")
                .font(.body.weight(.medium))
                .accessibilityIdentifier("atlas-remaining-words")
        }
        if !viewModel.isSurrendered && viewModel.remainingValidWordCount > 0 {
            Button("Доиграть · осталось \(remainingWordsCountLabel)") {
                clearTransientEffectsToken += 1
                viewModel.continueAfterVictory()
            }
            .buttonStyle(AtlasButtonStyle(primary: true))
            .accessibilityIdentifier("atlas-play-remaining")
        }
        if viewModel.isLevelPassed {
            Button("Завершить партию") {
                viewModel.dismissVictoryPrompt()
                if viewModel.isViewingArchivedGame { onExitArchive() }
                else { dismiss() }
            }
            .buttonStyle(AtlasButtonStyle())
            .accessibilityIdentifier("atlas-finish-won-game")
            if !viewModel.isSurrendered && viewModel.remainingValidWordCount > 0 {
                Button("Сдаться / Открыть все слова", role: .destructive) { confirmSurrender = true }
                    .buttonStyle(AtlasButtonStyle())
                    .accessibilityIdentifier("atlas-surrender-after-win")
            }
        }
        Button("Список слов") { showWordList = true }
            .buttonStyle(AtlasButtonStyle())
            .accessibilityIdentifier("atlas-terminal-word-list")

        if !viewModel.isViewingArchivedGame {
            if viewModel.pathMode == .journey {
                journeyNavigationButtons
            } else {
                if viewModel.canDrawAnotherBoard {
                    Button("Новая игра · \(AtlasJourney.letterCountLabel(viewModel.letters.count))") {
                        clearTransientEffectsToken += 1
                        viewModel.resetGame()
                    }
                    .buttonStyle(AtlasButtonStyle(primary: true))
                    .accessibilityIdentifier("atlas-next-game")
                }
                Button("К карте") { onShowJourneyMap() }
                    .buttonStyle(AtlasButtonStyle())
                    .accessibilityIdentifier("atlas-tutorial-map")
            }
        }
    }

    @ViewBuilder private var journeyNavigationButtons: some View {
        if viewModel.nextChapterLetterCount != nil {
            Button("Следующая глава") {
                confirmNextChapterReplacement = true
            }
            .buttonStyle(AtlasButtonStyle(primary: true))
            .accessibilityIdentifier("atlas-next-chapter")
        }
        Button("К карте") { onShowJourneyMap() }
            .buttonStyle(AtlasButtonStyle())
            .accessibilityIdentifier("atlas-journey-map")
    }

    private var remainingWordsCountLabel: String {
        let count = viewModel.remainingValidWordCount
        let lastTwo = count % 100
        let noun: String
        if (11...14).contains(lastTwo) {
            noun = "слов"
        } else {
            switch count % 10 {
            case 1: noun = "слово"
            case 2...4: noun = "слова"
            default: noun = "слов"
            }
        }
        return "\(count) \(noun)"
    }

    private var topBar: some View {
        HStack(spacing: 0) {
            Button {
                if viewModel.isViewingArchivedGame { onExitArchive() }
                else if viewModel.pathMode == .tutorial { onShowJourneyMap() }
                else if viewModel.isGuidedTutorialStage { onExitTutorialToHome() }
                else { dismiss() }
            } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }
                .accessibilityLabel(viewModel.isViewingArchivedGame ? "К пройденным партиям"
                                    : (viewModel.pathMode == .tutorial ? "К списку миссий" : "Назад"))
                .accessibilityIdentifier("atlas-back")
            Spacer(minLength: 4)
            Text(modeTitle)
                .font(.custom("CormorantGaramond-Regular", size: 24, relativeTo: .title2))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
#if DEBUG
                .accessibilityIdentifier("atlas-active-game-\(viewModel.activeGameIdentifier.uuidString)")
#endif
            Spacer(minLength: 4)
#if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--atlas-e2e-word-driver") {
                Menu {
                    ForEach(e2eWordChoices, id: \.self) { word in
                        Button("Подать «\(word.uppercased())»") { viewModel.tryAddWord(word) }
                            .accessibilityIdentifier("atlas-e2e-submit-\(word)")
                    }
                } label: {
                    Image(systemName: "testtube.2").frame(width: 36, height: 44)
                }
                .accessibilityLabel("E2E test answers")
                .accessibilityIdentifier("atlas-e2e-word-menu")
            }
#endif
            if viewModel.canDrawAnotherBoard && !viewModel.hasRecordedTutorialVictory {
                Button { requestRestart() } label: { Image(systemName: "arrow.clockwise").frame(width: 44, height: 44) }
                    .accessibilityLabel("Начать заново").accessibilityIdentifier("atlas-restart")
            }
            if (viewModel.pathMode == .tutorial || !viewModel.isGuidedTutorialStage)
                && !viewModel.isSurrendered && viewModel.remainingValidWordCount > 0 {
                Menu {
                    Button(viewModel.pathMode == .tutorial ? "Открыть все слова" : "Сдаться / Открыть все слова",
                           role: .destructive) { confirmSurrender = true }
                        .accessibilityIdentifier("atlas-campaign-open-words")
                } label: { Image(systemName: "ellipsis").frame(width: 44, height: 44) }
                    .accessibilityLabel("Дополнительные действия")
                    .accessibilityIdentifier("atlas-game-menu")
            }
        }
    }

    private func gameContent(size: CGSize) -> some View {
        VStack(spacing: 8) {
            topBar
            if let archiveStatus = viewModel.archiveStatusLabel {
                Text(archiveStatus)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AtlasTheme.gold)
                    .accessibilityLabel(archiveStatus == "Все слова" ? "Все слова найдены" : archiveStatus)
                    .accessibilityIdentifier(archiveStatus == "Все слова" ? "atlas-archive-detail-all-words" : "atlas-archive-detail-revealed")
            }
            if let revealedSourceWord = viewModel.archiveRevealedSourceWord {
                Text("Исходное слово: \(revealedSourceWord.uppercased())")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AtlasTheme.gold)
                    .accessibilityLabel("Исходное слово раскрыто: \(revealedSourceWord.uppercased())")
                    .accessibilityIdentifier("atlas-archive-revealed-source-word")
            }
        HStack(spacing: 12) {
                wordListButton
                Spacer(minLength: 8)
                score
            }
            .padding(.bottom, 2)
            if viewModel.showsDistinctWordVictoryGoal {
                Text(viewModel.scorePresentation.victoryProgressLabel)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AtlasTheme.secondary)
                    .frame(maxWidth: 500, alignment: .leading)
                    .accessibilityHidden(true)
                    .accessibilityIdentifier("atlas-flight-objective")
            }
            if (viewModel.pathMode == .free || viewModel.pathMode == .journey),
               (viewModel.letters.count == 7 || viewModel.letters.count == 9),
               !viewModel.hasAttainableVictoryThreshold {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Для этой сохранённой партии новая цель недостижима. Партия и найденные слова сохранены.")
                        .font(.caption)
                    if viewModel.canDrawAnotherBoard {
                        Button("Подобрать новый выполнимый набор") { requestRestart() }
                            .font(.caption.weight(.semibold))
                            .accessibilityIdentifier("atlas-unattainable-save-new-set")
                    }
                }
                .frame(maxWidth: 500, alignment: .leading)
                .foregroundStyle(AtlasTheme.secondary)
            }
            if let feedback = viewModel.scoringFeedback {
                Text(feedback)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AtlasTheme.gold)
                    .frame(maxWidth: 500, alignment: .trailing)
                    .accessibilityIdentifier("atlas-score-feedback")
            }
            if viewModel.seedWordFound || !dynamicTypeSize.isAccessibilitySize {
                Text(viewModel.sourceWordMessage ?? (viewModel.seedWordFound ? "★ Исходное слово найдено" : " "))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(AtlasTheme.gold)
                    .frame(maxWidth: 500, alignment: .leading)
                    .frame(minHeight: dynamicTypeSize.isAccessibilitySize ? 0 : 18, alignment: .leading)
                    .accessibilityIdentifier("atlas-seed-word-status")
                    .accessibilityHidden(!viewModel.seedWordFound)
            }
            if viewModel.chapterGoal != nil {
                VStack(alignment: .leading, spacing: 3) {
                    Text(viewModel.chapterGoalDescription ?? "Цель главы")
                        .accessibilityIdentifier("atlas-chapter-objective")
                    Text(viewModel.chapterGoalProgress ?? "")
                        .accessibilityIdentifier("atlas-chapter-progress")
                    Text("Осталось слов в партии: \(viewModel.remainingValidWordCount)")
                        .accessibilityIdentifier("atlas-chapter-remaining")
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(AtlasTheme.secondary)
            }
            if let mission = viewModel.tutorialMission {
                VStack(alignment: .leading, spacing: 4) {
                    Text(mission.goalDescription(validWords: viewModel.validWords)).font(.caption.weight(.medium))
                    if let progress = viewModel.tutorialObjectiveProgress { Text(progress).font(.caption) }
                    if let core = viewModel.tutorialCoreProgress { Text(core).font(.caption) }
                    if let bonus = viewModel.tutorialCoreBonusSummary { Text(bonus).font(.caption) }
                    if let tutorialHint {
                        Text(tutorialHint).font(.caption).foregroundStyle(AtlasTheme.gold)
                            .accessibilityIdentifier("atlas-guided-first-move")
                    }
                }
                .foregroundStyle(AtlasTheme.secondary)
                .frame(maxWidth: 500, alignment: .leading)
                .accessibilityElement(children: .combine)
                .accessibilityLabel([mission.goalDescription(validWords: viewModel.validWords), viewModel.tutorialObjectiveProgress,
                                     viewModel.tutorialCoreProgress, tutorialHint]
                    .compactMap { $0 }.joined(separator: " "))
                .accessibilityIdentifier("atlas-tutorial-objective")
                if mission == .firstStars && viewModel.foundWords.isEmpty {
                    Text("Звёзды за первое слово появятся у счётчика справа.")
                        .font(.caption).foregroundStyle(AtlasTheme.gold)
                    Text("Найденное слово появится в «Созвездиях» слева.")
                        .font(.caption).foregroundStyle(AtlasTheme.secondary)
                }
            } else if viewModel.pathMode == .guidedFive {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Вводная партия · 5 букв").font(.caption.weight(.semibold))
                    Text("Цель: 15 ★ и одно слово от 3 букв. Найти весь набор необязательно.")
                        .font(.caption)
                    if let progress = viewModel.tutorialObjectiveProgress { Text(progress).font(.caption) }
                }
                .foregroundStyle(AtlasTheme.secondary)
                .frame(maxWidth: 500, alignment: .leading)
                .accessibilityIdentifier("atlas-guided-five-objective")
            }
            if let recoveryMessage = viewModel.tutorialRecoveryMessage {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Сохранённая миссия не может быть зачтена.")
                        .font(.caption.weight(.semibold))
                    Text(recoveryMessage)
                        .font(.caption)
                    if viewModel.hasFoundAllValidWords {
                        Text("Полный набор этой партии собран. Это не означает, что миссия пройдена.")
                            .font(.caption.weight(.medium))
                            .accessibilityIdentifier("atlas-campaign-full-set-not-victory")
                    }
                    Button("Настройки словарей", action: onOpenSettings)
                        .font(.caption.weight(.semibold))
                        .accessibilityIdentifier("atlas-campaign-recovery-settings")
                    Button("Подобрать заново по настройкам") { requestRestart() }
                        .font(.caption.weight(.semibold))
                        .accessibilityIdentifier("atlas-campaign-recovery-retry")
                }
                .frame(maxWidth: 500, alignment: .leading)
                .foregroundStyle(AtlasTheme.secondary)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("atlas-campaign-recovery")
            }
            if viewModel.isGuidedTutorialStage && !viewModel.isViewingArchivedGame {
                if viewModel.tutorialGoalReached && !viewModel.showWinDialog && !viewModel.isLevelPassed
                    && viewModel.remainingValidWordCount > 0 {
                    Button("Завершить миссию") { finishTutorialStage() }
                        .buttonStyle(AtlasButtonStyle(primary: true))
                        .accessibilityIdentifier("atlas-finish-tutorial-stage")
                }
                if viewModel.tutorialMission == .firstStars || viewModel.pathMode == .guidedFive {
                    Button("Пропустить обучение", action: onSkipTutorial)
                        .font(.caption).buttonStyle(.plain)
                        .accessibilityIdentifier("atlas-skip-tutorial")
                }
            }
            GameBoardView(viewModel: viewModel,
                          fieldSide: max(240, min(size.width - 40, size.height * 0.37)),
                          requestedDefinitionWord: $requestedDefinitionWord,
                          onVictoryRevealChange: { revealingConstellation = $0 },
                          onNewWordFound: { publishConstellationBirth($0) },
                          onAlreadyFoundWord: { requestConstellationFocus($0) },
                          onRejectedWord: { meteorToken += 1 },
                          clearTransientEffectsToken: clearTransientEffectsToken,
                          pendingVictory: viewModel.showWinDialog,
                          guidedHintRoute: viewModel.tutorialMission == .firstStars
                            && !viewModel.isViewingArchivedGame && !viewModel.foundWords.contains("сон")
                            ? "сон".compactMap { viewModel.letters.firstIndex(of: $0) } : [])
                .frame(maxWidth: 500)
            AtlasFoundConstellations(words: viewModel.foundWords,
                                     traces: viewModel.gestureTraces,
                                     birthEvent: constellationBirthEvent,
                                     focusWord: requestedConstellationWord,
                                     focusToken: constellationRequestToken,
                                     highlightedWord: $highlightedConstellationWord,
                                     seedWord: viewModel.seedWord,
                                     seedWordFound: viewModel.seedWordFound,
                                     cellSide: max(88, min(112, (min(size.width - 40, 500) - 16) / 3)),
                                     usesPageScroll: true) {
                requestedDefinitionWord = $0
            }
            .frame(maxWidth: 500,
                   maxHeight: dynamicTypeSize.isAccessibilitySize ? nil : .infinity)
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .allowsHitTesting(!shouldShowWinFlow && !viewModel.isPreparing && !viewModel.preparationFailed && !showWordList && !confirmRestart && !confirmSurrender)
        .accessibilityHidden(shouldShowWinFlow || viewModel.isPreparing || viewModel.preparationFailed)
    }

    private var wordListButton: some View {
        Button { showWordList = true } label: {
            HStack(spacing: 8) {
                Image(systemName: "list.bullet")
                Text("\(viewModel.getFoundWordCount())/\(viewModel.getTotalValidWordCount())")
                    .monospacedDigit()
                if viewModel.pathMode != .tutorial {
                    Text("· до \(viewModel.maximumStars) ★").font(.caption).foregroundStyle(AtlasTheme.secondary)
                } else {
                    Text("· основные до \(viewModel.tutorialCoreMaximumStars) ★")
                        .font(.caption).foregroundStyle(AtlasTheme.secondary)
                }
            }
            .font(.subheadline.weight(.medium))
            .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Список слов. Найдено \(viewModel.getFoundWordCount()) из \(viewModel.getTotalValidWordCount())")
        .accessibilityHint("Открывает список слов уровня")
        .accessibilityIdentifier("atlas-word-list")
    }

    private var score: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "star.fill").foregroundStyle(AtlasTheme.gold)
                Text("\(viewModel.score)").monospacedDigit()
            }
            .font(.custom("CormorantGaramond-Regular", size: 23, relativeTo: .title2))
            Text(viewModel.showsDistinctWordVictoryGoal
                 ? (viewModel.hasAttainableVictoryThreshold
                    ? "\(min(viewModel.victoryProgressScore, viewModel.victoryThreshold))/\(viewModel.victoryThreshold) ★"
                    : "Цель недостижима")
                 : viewModel.scorePresentation.victoryProgressLabel)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(AtlasTheme.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
        }
        .frame(minWidth: 44, minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(viewModel.isGuidedTutorialStage || viewModel.pathMode == .tutorial
                            || viewModel.letters.count >= 7
                            || viewModel.scorePresentation.victoryProgressLabel == "Победа"
            ? "Очки: \(viewModel.score)"
            : "Заработано очков: \(viewModel.score). Очки к победе: \(viewModel.victoryProgressScore)")
        .accessibilityValue(viewModel.scorePresentation.victoryProgressLabel)
        .accessibilityIdentifier("atlas-score")
    }

    private func requestRestart() {
        if (viewModel.tutorialMission != nil && !viewModel.letters.isEmpty)
            || !viewModel.foundWords.isEmpty || viewModel.score != 0
            || viewModel.isSurrendered || viewModel.isLevelPassed {
            confirmRestart = true
        } else { clearTransientEffectsToken += 1; viewModel.resetGame() }
    }

    private func requestConstellationFocus(_ word: String) {
        requestedConstellationWord = word
        constellationRequestToken += 1
    }

    private func publishConstellationBirth(_ word: String) {
        requestConstellationFocus(word)
        constellationBirthToken += 1
        constellationBirthEvent = AtlasConstellationBirthEvent(id: constellationBirthToken, word: word)
    }

    private func constellationRowID(containing word: String, in words: [String]) -> String? {
        guard let index = words.firstIndex(of: word) else { return nil }
        let startIndex = (index / 3) * 3
        return "constellation-row-\(words[startIndex])"
    }
}

private struct AtlasFoundConstellations: View {
    let words: [String]
    let traces: [AtlasGestureTrace]
    let birthEvent: AtlasConstellationBirthEvent?
    let focusWord: String?
    let focusToken: Int
    @Binding var highlightedWord: String?
    let seedWord: String?
    let seedWordFound: Bool
    let cellSide: CGFloat
    let usesPageScroll: Bool
    let onSelect: (String) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var activeHighlightToken = 0
    @State private var highlightTask: Task<Void, Never>?
    @State private var activeBirthWord: String?
    @State private var activeBirthID: Int?
    @State private var birthTraceProgress: CGFloat = 1
    @State private var birthLabelOpacity = 1.0
    @State private var birthOpacity = 1.0
    @State private var birthTask: Task<Void, Never>?

    private var traceByWord: [String: AtlasGestureTrace] {
        Dictionary(traces.map { ($0.word, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private var rows: [AtlasConstellationRow] {
        guard !words.isEmpty else { return [] }
        var chronologicalRows: [AtlasConstellationRow] = []
        var startIndex = 0
        while startIndex < words.count {
            let endIndex = min(startIndex + 3, words.count)
            let group: [String?] = words[startIndex..<endIndex].map { Optional.some($0) }
            let padded = group + Array(repeating: nil, count: 3 - group.count)
            chronologicalRows.append(AtlasConstellationRow(firstWord: words[startIndex], words: padded))
            startIndex += 3
        }
        return Array(chronologicalRows.reversed())
    }

    private func constellationGrid(cellSide: CGFloat) -> some View {
        LazyVStack(spacing: 14) {
            ForEach(rows) { row in
                HStack(alignment: .top, spacing: 8) {
                    ForEach(0..<3, id: \.self) { column in
                        if let word = row.words[column] {
                            AtlasConstellationButton(
                                word: word,
                                trace: traceByWord[word],
                                isHighlighted: highlightedWord == word,
                                isSeedWordFound: seedWordFound && word == seedWord,
                                birthTraceProgress: activeBirthWord == word ? birthTraceProgress : 1,
                                birthLabelOpacity: activeBirthWord == word ? birthLabelOpacity : 1,
                                birthOpacity: activeBirthWord == word ? birthOpacity : 1,
                                cellSide: cellSide,
                                action: { onSelect(word) }
                            )
                        } else {
                            Color.clear
                                .frame(width: cellSide, height: cellSide + 30)
                                .accessibilityHidden(true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .top)
                .id(row.id)
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .padding(.vertical, 4)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Text("Созвездия")
                    .font(.custom("CormorantGaramond-Regular", size: 24, relativeTo: .title3))
                Text("\(words.count)")
                    .font(.caption.monospacedDigit()).foregroundStyle(AtlasTheme.secondary)
                Spacer(minLength: 0)
            }

            if words.isEmpty {
                Text("Первое созвездие появится здесь")
                    .font(.subheadline).foregroundStyle(AtlasTheme.secondary)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
            } else {
                if usesPageScroll {
                    constellationGrid(cellSide: cellSide)
                } else {
                    ScrollView(.vertical, showsIndicators: true) { constellationGrid(cellSide: cellSide) }
                        .frame(maxHeight: .infinity)
                }
            }
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(maxHeight: usesPageScroll ? nil : .infinity, alignment: .top)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: words)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: highlightedWord)
        .onChange(of: focusToken) { _ in
            guard let focusWord, words.contains(focusWord) else { return }
            highlightedWord = focusWord
            activeHighlightToken = focusToken
            highlightTask?.cancel()
            highlightTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 550_000_000)
                guard !Task.isCancelled, activeHighlightToken == focusToken else { return }
                highlightedWord = nil
                highlightTask = nil
            }
        }
        .onChange(of: birthEvent?.id) { _ in
            if let birthEvent {
                beginBirth(birthEvent)
            } else {
                finishBirth()
            }
        }
        .onChange(of: words.count) { _ in
            if words.isEmpty {
                highlightTask?.cancel()
                highlightTask = nil
                highlightedWord = nil
                finishBirth()
            }
        }
        .onDisappear {
            highlightTask?.cancel()
            highlightTask = nil
            highlightedWord = nil
            finishBirth()
        }
    }

    private func beginBirth(_ event: AtlasConstellationBirthEvent) {
        birthTask?.cancel()
        activeBirthID = event.id
        activeBirthWord = event.word
        birthTraceProgress = reduceMotion ? 1 : 0
        birthLabelOpacity = reduceMotion ? 1 : 0
        birthOpacity = reduceMotion ? 0 : 1

        if reduceMotion {
            withAnimation(.easeOut(duration: 0.12)) { birthOpacity = 1 }
            return
        }

        birthTask = Task { @MainActor in
            // Let SwiftUI commit the zero-progress state before animating to the end.
            try? await Task.sleep(nanoseconds: 33_000_000)
            guard !Task.isCancelled, activeBirthID == event.id else { return }
            withAnimation(.easeOut(duration: 0.54)) { birthTraceProgress = 1 }
            try? await Task.sleep(nanoseconds: 540_000_000)
            guard !Task.isCancelled, activeBirthID == event.id else { return }
            withAnimation(.easeOut(duration: 0.18)) { birthLabelOpacity = 1 }
            try? await Task.sleep(nanoseconds: 180_000_000)
            guard !Task.isCancelled, activeBirthID == event.id else { return }
            activeBirthWord = nil
            activeBirthID = nil
            birthTask = nil
        }
    }

    private func finishBirth() {
        birthTask?.cancel()
        birthTask = nil
        activeBirthWord = nil
        activeBirthID = nil
        birthTraceProgress = 1
        birthLabelOpacity = 1
        birthOpacity = 1
    }

}

private struct AtlasConstellationRow: Identifiable {
    let firstWord: String
    let words: [String?]
    var id: String { "constellation-row-\(firstWord)" }
}

private struct AtlasConstellationButton: View {
    let word: String
    let trace: AtlasGestureTrace?
    let isHighlighted: Bool
    let isSeedWordFound: Bool
    let birthTraceProgress: CGFloat
    let birthLabelOpacity: Double
    let birthOpacity: Double
    let cellSide: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 7) {
                if let trace {
                    AtlasTraceMiniature(trace: trace,
                                        isHighlighted: isHighlighted,
                                        birthProgress: birthTraceProgress)
                        .frame(width: cellSide, height: cellSide)
                } else {
                    Color.clear
                        .frame(width: cellSide, height: cellSide)
                }
                HStack(spacing: 4) {
                    Text(word)
                    if isSeedWordFound {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(AtlasTheme.gold)
                    }
                }
                .font(.caption).foregroundStyle(AtlasTheme.ivory)
                .fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.center)
                .opacity(birthLabelOpacity)
                if trace == nil {
                    Text("История пути не сохранена")
                        .font(.caption2).foregroundStyle(AtlasTheme.secondary)
                        .fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.center)
                }
            }
            .frame(width: cellSide)
            .frame(minHeight: 44, alignment: .top)
            .contentShape(Rectangle())
            .opacity(birthOpacity)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("atlas-constellation-\(word)")
        .accessibilityLabel(isSeedWordFound
                            ? "Исходное слово найдено: \(word). Открыть определение"
                            : (trace == nil ? "\(word), история пути не сохранена" : "Открыть определение: \(word)"))
    }
}

private struct AtlasTraceMiniature: View, Animatable {
    let trace: AtlasGestureTrace
    let isHighlighted: Bool
    var birthProgress: CGFloat = 1

    var animatableData: CGFloat {
        get { birthProgress }
        set { birthProgress = newValue }
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                Canvas { context, canvasSize in
                    let segments = trace.constellationSegments
                    if !segments.isEmpty {
                        var path = Path()
                        for segment in segments {
                            path.move(to: CGPoint(x: segment.start.x * canvasSize.width,
                                                  y: segment.start.y * canvasSize.height))
                            path.addLine(to: CGPoint(x: segment.end.x * canvasSize.width,
                                                     y: segment.end.y * canvasSize.height))
                        }
                        context.stroke(path.trimmedPath(from: 0, to: min(1, max(0, birthProgress))),
                                       with: .color(Color(red: 0.64, green: 0.82, blue: 1).opacity(0.72)),
                                       style: StrokeStyle(lineWidth: 0.7, lineCap: .round, lineJoin: .round))
                    }
                }
                let visited = trace.uniqueVisitedIndices
                ForEach(visited, id: \.self) { index in
                    if trace.letterPositions.indices.contains(index) {
                        let point = trace.letterPositions[index].point
                        let ordinal = visited.firstIndex(of: index) ?? 0
                        let starStart = CGFloat(ordinal) / CGFloat(max(1, visited.count)) * 0.55
                        let starProgress = min(1, max(0, (birthProgress - starStart) / 0.45))
                        Circle().fill(Color(red: 0.64, green: 0.82, blue: 1).opacity(isHighlighted ? 0.42 : 0.2))
                            .frame(width: isHighlighted ? 10 : 7, height: isHighlighted ? 10 : 7)
                            .blur(radius: isHighlighted ? 3 : 2)
                            .opacity(Double(starProgress))
                            .position(x: point.x * size.width, y: point.y * size.height)
                        Circle().fill(AtlasTheme.ivory.opacity(isHighlighted ? 1 : 0.9))
                            .frame(width: 2.6, height: 2.6)
                            .opacity(Double(starProgress))
                            .position(x: point.x * size.width, y: point.y * size.height)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}

private struct AtlasMeteorEffect: View {
    let token: Int
    let reduceMotion: Bool
    @State private var progress: CGFloat = 0
    @State private var opacity = 0.0

    var body: some View {
        GeometryReader { _ in
            Canvas { context, size in
                guard opacity > 0 else { return }
                let start = CGPoint(x: size.width * 0.72, y: size.height * 0.28)
                let finish = CGPoint(x: size.width * 0.37, y: size.height * 0.48)
                let head = CGPoint(x: start.x + (finish.x - start.x) * progress,
                                   y: start.y + (finish.y - start.y) * progress)
                let dx = finish.x - start.x, dy = finish.y - start.y
                let length = hypot(dx, dy)
                guard length > 0 else { return }
                let ux = dx / length, uy = dy / length
                let tailStart = CGPoint(x: head.x - ux * 22, y: head.y - uy * 22)
                var tail = Path()
                tail.move(to: tailStart)
                tail.addLine(to: CGPoint(x: head.x - uy * 0.35, y: head.y + ux * 0.35))
                tail.addLine(to: CGPoint(x: head.x + uy * 0.35, y: head.y - ux * 0.35))
                tail.closeSubpath()
                context.fill(tail, with: .linearGradient(
                    Gradient(colors: [Color.clear, Color(red: 0.82, green: 0.9, blue: 1).opacity(0.72)]),
                    startPoint: tailStart, endPoint: head
                ))
                let point = Path(ellipseIn: CGRect(x: head.x - 1.4, y: head.y - 1.4, width: 2.8, height: 2.8))
                context.fill(point, with: .color(AtlasTheme.ivory.opacity(0.95)))
            }
            .opacity(opacity)
            .task(id: token) {
                guard token > 0 else { opacity = 0; progress = 0; return }
                progress = 0
                opacity = 1
                if reduceMotion {
                    try? await Task.sleep(nanoseconds: 420_000_000)
                    guard !Task.isCancelled else { return }
                    withAnimation(.easeOut(duration: 0.12)) { opacity = 0 }
                } else {
                    withAnimation(.linear(duration: 0.48)) { progress = 1 }
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    guard !Task.isCancelled else { return }
                    withAnimation(.easeOut(duration: 0.08)) { opacity = 0 }
                }
            }
        }
    }
}
