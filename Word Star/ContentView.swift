//
//  ContentView.swift
//  Word Star
//
//  Created by Евгений Зотчик on 28.05.2025.
//

import SwiftUI

// 📍 Навигационные маршруты
enum Screen: Hashable {
    case start
    case game(forceNewGame: Bool)
    case journey
    case journeyGame(chapterLetterCount: Int)
    case tutorial
    case campaignMissions(chapter: Int)
    case tutorialGame(mission: Int)
    case guidedFiveGame
    case resumeGame(pathMode: GamePathMode?)
    case freeFlight(letterCount: Int)
    case archivedGame(id: UUID)
    case settings
    case stats
    case foundWords
}

private enum AtlasRootTab: Hashable {
    case game
    case words
    case help
}

struct ContentView: View {
    @State private var gamePath: [Screen] = []
    @State private var selectedTab: AtlasRootTab = .game
    @State private var automaticTutorialStage: Screen?
    @State private var pendingFreeFlightCount: Int?
    @State private var confirmFreeFlightReplacement = false
    @StateObject private var fontManager: FontManager
    @StateObject private var settingsManager: SettingsManager
    @StateObject private var statsManager: StatsManager
    @StateObject private var progressManager: GameProgressManager
    @StateObject private var journeyProgressManager: JourneyProgressManager
    @StateObject private var tutorialProgressManager: TutorialProgressManager
    @StateObject private var dictionaryManager: DictionaryManager

    init(progressManager: GameProgressManager = .shared,
         settingsManager: SettingsManager = .shared,
         statsManager: StatsManager = .shared,
         journeyProgressManager: JourneyProgressManager = .shared,
         tutorialProgressManager: TutorialProgressManager = .shared,
         dictionaryManager: DictionaryManager? = nil,
         initialPath: [Screen] = [],
         showProgressTab: Bool = false) {
        _progressManager = StateObject(wrappedValue: progressManager)
        _settingsManager = StateObject(wrappedValue: settingsManager)
        _statsManager = StateObject(wrappedValue: statsManager)
        _journeyProgressManager = StateObject(wrappedValue: journeyProgressManager)
        _tutorialProgressManager = StateObject(wrappedValue: tutorialProgressManager)
        let resolvedDictionary = dictionaryManager ?? (settingsManager === SettingsManager.shared
            ? DictionaryManager.shared
            : DictionaryManager(settings: settingsManager))
        _dictionaryManager = StateObject(wrappedValue: resolvedDictionary)
        _fontManager = StateObject(wrappedValue: .shared)
        _gamePath = State(initialValue: initialPath)
        let startingMission = initialPath.isEmpty && !showProgressTab && tutorialProgressManager.hasPendingAutomaticStart
            ? tutorialProgressManager.openMission : nil
        _automaticTutorialStage = State(initialValue: startingMission.map { .tutorialGame(mission: $0.rawValue) })
        _selectedTab = State(initialValue: showProgressTab ? .words : .game)
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack(path: $gamePath) {
                gameRoot
                    .toolbar(.hidden, for: .navigationBar)
                    .navigationDestination(for: Screen.self) { screen in
                        switch screen {
                        case .start:
                            StartView(progressManager: progressManager, tutorialProgressManager: tutorialProgressManager) { navigate(to: $0) }
                                .toolbar(.hidden, for: .navigationBar)
                        case .game(let forceNewGame):
                            GameScreenView(forceNewGame: forceNewGame,
                                           progressManager: progressManager,
                                           statsManager: statsManager,
                                           journeyProgressManager: journeyProgressManager,
                                           tutorialProgressManager: tutorialProgressManager,
                                           dictionaryManager: dictionaryManager,
                                           onShowJourneyMap: { showJourneyMap() })
                                .toolbar(.hidden, for: .tabBar)
                        case .journey:
                            JourneyMapView(gameProgressManager: progressManager,
                                           journeyProgressManager: journeyProgressManager,
                                           statsManager: statsManager) { navigate(to: $0) }
                                .toolbar(.hidden, for: .tabBar)
                        case .journeyGame(let chapterLetterCount):
                            GameScreenView(forceNewGame: true, journeyChapterLetterCount: chapterLetterCount,
                                           progressManager: progressManager,
                                           statsManager: statsManager,
                                           journeyProgressManager: journeyProgressManager,
                                           dictionaryManager: dictionaryManager,
                                           onShowJourneyMap: { showJourneyMap() })
                                .toolbar(.hidden, for: .tabBar)
                        case .tutorial:
                            JourneyMapView(gameProgressManager: progressManager,
                                           journeyProgressManager: journeyProgressManager,
                                           statsManager: statsManager,
                                           campaign: tutorialProgressManager) { navigate(to: $0) }
                                .toolbar(.hidden, for: .tabBar)
                        case .campaignMissions(let chapter):
                            CampaignMissionsView(chapter: chapter, progressManager: progressManager,
                                                 progress: tutorialProgressManager) { navigate(to: $0) }
                                .toolbar(.hidden, for: .tabBar)
                        case .tutorialGame, .guidedFiveGame:
                            tutorialStageView(screen)
                                .toolbar(.hidden, for: .tabBar)
                        case .resumeGame(let pathMode):
                            GameScreenView(forceNewGame: false, progressManager: progressManager,
                                           statsManager: statsManager, journeyProgressManager: journeyProgressManager,
                                           tutorialProgressManager: tutorialProgressManager,
                                           dictionaryManager: dictionaryManager,
                                           resumeLegacyFreeThree: pathMode == .freeThree,
                                           onShowJourneyMap: { showJourneyMap() })
                                .toolbar(.hidden, for: .tabBar)
                        case .freeFlight(let count):
                            if tutorialProgressManager.isFreeFlightUnlocked(letterCount: count) {
                                GameScreenView(forceNewGame: true, freeLetterCount: count,
                                               progressManager: progressManager, statsManager: statsManager,
                                               journeyProgressManager: journeyProgressManager,
                                               tutorialProgressManager: tutorialProgressManager,
                                               dictionaryManager: dictionaryManager,
                                               onShowJourneyMap: { showJourneyMap() })
                                    .toolbar(.hidden, for: .tabBar)
                            }
                        case .archivedGame(let id):
                            if let snapshot = progressManager.wonGame(id: id) {
                                GameScreenView(forceNewGame: false,
                                               progressManager: progressManager,
                                               statsManager: statsManager,
                                               journeyProgressManager: journeyProgressManager,
                                               tutorialProgressManager: tutorialProgressManager,
                                               dictionaryManager: dictionaryManager,
                                               archivedSnapshot: snapshot,
                                               onShowJourneyMap: { showJourneyMap() },
                                               onExitArchive: { exitArchive() })
                                    .toolbar(.hidden, for: .tabBar)
                            } else {
                                EmptyView()
                            }
                        case .settings:
                            SettingsView()
                                .toolbar(.visible, for: .navigationBar)
                                .toolbar(.hidden, for: .tabBar)
                        case .stats:
                            StatsView()
                                .toolbar(.visible, for: .navigationBar)
                        case .foundWords:
                            FoundWordsView()
                                .toolbar(.visible, for: .navigationBar)
                        }
                    }
            }
            .alert("Заменить сохранённую партию?", isPresented: $confirmFreeFlightReplacement,
                   presenting: pendingFreeFlightCount) { count in
                Button("Заменить", role: .destructive) {
                    pendingFreeFlightCount = nil
                    openFreeFlight(count)
                }
                Button("Отмена", role: .cancel) { pendingFreeFlightCount = nil }
            } message: { _ in
                Text("Сначала будет подобран новый набор. Если поиск отменить или он не найдёт подходящий набор, текущая партия сохранится.")
            }
            .toolbarBackground(AtlasTheme.night, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
            .toolbarColorScheme(.dark, for: .tabBar)
            .tint(AtlasTheme.ivory)
            .tabItem { Label("Игра", systemImage: "sparkles") }
            .tag(AtlasRootTab.game)

            NavigationStack {
                StatsView(progressManager: progressManager) { game in
                    guard let id = game.activeGameID else { return }
                    gamePath = [.archivedGame(id: id)]
                    selectedTab = .game
                }
            }
            .toolbarBackground(AtlasTheme.paper, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
            .toolbarColorScheme(.light, for: .tabBar)
            .tint(AtlasTheme.ink)
            .tabItem { Label("Мои слова", systemImage: "text.book.closed") }
            .tag(AtlasRootTab.words)

            NavigationStack {
                AtlasHelpView()
            }
            .toolbarBackground(AtlasTheme.paper, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
            .toolbarColorScheme(.light, for: .tabBar)
            .tint(AtlasTheme.ink)
            .tabItem { Label("Справка", systemImage: "questionmark.circle") }
            .tag(AtlasRootTab.help)
        }
        .environmentObject(fontManager)
        .environmentObject(settingsManager)
        .environmentObject(statsManager)
        .onAppear {
            progressManager.migrateCampaignWins(campaign: tutorialProgressManager, journey: journeyProgressManager)
        }
    }

    @ViewBuilder private var gameRoot: some View {
        if let stage = automaticTutorialStage {
            // A stack can reconcile its path back to empty while mounting.
            // The automatic first board is the game tab's root until exit.
            tutorialStageView(stage)
                .id(stage)
                .toolbar(.hidden, for: .tabBar)
                .onAppear { _ = tutorialProgressManager.consumeAutomaticStart() }
        } else {
            StartView(progressManager: progressManager, tutorialProgressManager: tutorialProgressManager) { navigate(to: $0) }
        }
    }

    @ViewBuilder private func tutorialStageView(_ screen: Screen) -> some View {
        switch screen {
        case .tutorialGame(let mission):
            let selectedMission = AtlasTutorialMission(rawValue: mission)
            let savedTutorial = progressManager.loadProgress(pathMode: .tutorial)
            let shouldResume = selectedMission.map { savedTutorial?.canResumeTutorial($0) == true } == true
            GameScreenView(forceNewGame: !shouldResume, tutorialMission: selectedMission,
                           progressManager: progressManager,
                           statsManager: statsManager,
                           journeyProgressManager: journeyProgressManager,
                           tutorialProgressManager: tutorialProgressManager,
                           dictionaryManager: dictionaryManager,
                           onShowJourneyMap: { showJourneyMap() },
                           onFinishTutorialStage: { returnFromMission(selectedMission) },
                           onSkipTutorial: { skipTutorial() },
                           onExitTutorialToHome: { exitTutorialToHome() })
                .toolbar(.hidden, for: .tabBar)
        case .guidedFiveGame:
            let savedIntro = progressManager.loadProgress(pathMode: .guidedFive)
            GameScreenView(forceNewGame: savedIntro?.isLevelPassed == true,
                           guidedFiveIntroduction: true,
                           progressManager: progressManager,
                           statsManager: statsManager,
                           journeyProgressManager: journeyProgressManager,
                           tutorialProgressManager: tutorialProgressManager,
                           dictionaryManager: dictionaryManager,
                           onShowJourneyMap: { showJourneyMap() },
                           onFinishTutorialStage: { showJourneyMap() },
                           onSkipTutorial: { skipTutorial() },
                           onExitTutorialToHome: { exitTutorialToHome() })
                .toolbar(.hidden, for: .tabBar)
        default:
            EmptyView()
        }
    }

    private func navigate(to screen: Screen) {
        switch screen {
        case .start:
            exitTutorialToHome()
        case .stats:
            selectedTab = .words
        case .foundWords:
            selectedTab = .words
        case .tutorialGame(let mission):
            guard let selected = AtlasTutorialMission(rawValue: mission),
                  tutorialProgressManager.openMission == selected else { return }
            if let saved = progressManager.loadProgress(pathMode: .tutorial),
               saved.tutorialMission == selected,
               !saved.matchesTutorialBoard(selected) {
                progressManager.archiveTutorialPartyBeforeReplacing()
            }
            tutorialProgressManager.beginTraining()
            gamePath.append(screen)
        case .resumeGame(.some(.tutorial)):
            guard let mission = tutorialProgressManager.openMission,
                  progressManager.loadProgress(pathMode: .tutorial)?.canResumeTutorial(mission) == true else { return }
            gamePath = [.tutorial, .campaignMissions(chapter: mission.chapterIndex),
                        .tutorialGame(mission: mission.rawValue)]
        case .freeFlight(let count):
            guard tutorialProgressManager.isFreeFlightUnlocked(letterCount: count) else { return }
            if progressManager.loadProgress()?.isUnfinished == true {
                pendingFreeFlightCount = count
                confirmFreeFlightReplacement = true
            } else {
                openFreeFlight(count)
            }
        default:
            gamePath.append(screen)
        }
    }

    private func openFreeFlight(_ count: Int) {
        guard tutorialProgressManager.isFreeFlightUnlocked(letterCount: count) else { return }
        gamePath.append(.freeFlight(letterCount: count))
    }

    private func showJourneyMap() {
        switch gamePath.last ?? automaticTutorialStage {
        case .tutorialGame(let id):
            returnFromMission(AtlasTutorialMission(rawValue: id))
        case .freeFlight, .journeyGame:
            gamePath.removeLast()
        case .resumeGame where gamePath.dropLast().last == .tutorial:
            gamePath.removeLast()
        default:
            automaticTutorialStage = nil
            gamePath = [.tutorial]
        }
    }

    private func returnFromMission(_ mission: AtlasTutorialMission?) {
        guard let mission else { return }
        automaticTutorialStage = nil
        let chapter = Screen.campaignMissions(chapter: mission.chapterIndex)
        if gamePath.dropLast().last == chapter {
            gamePath.removeLast()
        } else {
            gamePath = [.tutorial, chapter]
        }
    }

    private func exitArchive() {
        gamePath.removeAll()
        selectedTab = .words
    }

    private func skipTutorial() {
        tutorialProgressManager.skipTraining()
        exitTutorialToHome()
    }

    private func exitTutorialToHome() {
        gamePath.removeAll()
        automaticTutorialStage = nil
        selectedTab = .game
    }
}
