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
    case tutorialGame(mission: Int)
    case guidedFiveGame
    case freeThreeGame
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
    @State private var tutorialStage: Screen?
    @State private var automaticTutorialStage: Screen?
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
                            TutorialMapView(progressManager: progressManager,
                                            tutorialProgressManager: tutorialProgressManager) { navigate(to: $0) }
                                .toolbar(.hidden, for: .tabBar)
                        case .tutorialGame, .guidedFiveGame:
                            let stage = tutorialStage ?? screen
                            tutorialStageView(stage)
                                .id(stage)
                                .toolbar(.hidden, for: .tabBar)
                        case .freeThreeGame:
                            let savedFreeThree = progressManager.loadProgress(pathMode: .freeThree)
                            let shouldResume = savedFreeThree?.isLevelPassed != true && savedFreeThree != nil
                            GameScreenView(forceNewGame: !shouldResume, freeLetterCount: 3,
                                           progressManager: progressManager,
                                           statsManager: statsManager,
                                           journeyProgressManager: journeyProgressManager,
                                           tutorialProgressManager: tutorialProgressManager,
                                           dictionaryManager: dictionaryManager,
                                           onShowJourneyMap: { showJourneyMap() })
                                .toolbar(.hidden, for: .tabBar)
                        case .archivedGame(let id):
                            if let snapshot = progressManager.wonGame(id: id) {
                                GameScreenView(forceNewGame: false,
                                               journeyChapterLetterCount: snapshot.pathMode == .journey ? snapshot.chapterLetterCount : nil,
                                               freeLetterCount: snapshot.pathMode == .freeThree ? 3 : nil,
                                               progressManager: progressManager,
                                               statsManager: statsManager,
                                               journeyProgressManager: journeyProgressManager,
                                               tutorialProgressManager: tutorialProgressManager,
                                               dictionaryManager: dictionaryManager,
                                               archivedSnapshot: snapshot,
                                               onShowJourneyMap: { showJourneyMap() })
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
            let shouldResume = selectedMission.map { savedTutorial?.matchesTutorialBoard($0) == true } == true
            GameScreenView(forceNewGame: !shouldResume, tutorialMission: selectedMission,
                           progressManager: progressManager,
                           statsManager: statsManager,
                           journeyProgressManager: journeyProgressManager,
                           tutorialProgressManager: tutorialProgressManager,
                           dictionaryManager: dictionaryManager,
                           onShowJourneyMap: { showJourneyMap() },
                           onFinishTutorialStage: { advanceTutorialStage(from: screen) },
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
                           onFinishTutorialStage: { advanceTutorialStage(from: screen) },
                           onSkipTutorial: { skipTutorial() },
                           onExitTutorialToHome: { exitTutorialToHome() })
                .toolbar(.hidden, for: .tabBar)
        case .tutorial:
            TutorialMapView(progressManager: progressManager,
                            tutorialProgressManager: tutorialProgressManager,
                            onBack: { exitTutorialToHome() }) { navigate(to: $0) }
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
            tutorialStage = nil
            gamePath.append(screen)
        case .guidedFiveGame:
            tutorialStage = nil
            gamePath.append(screen)
        case .game, .journey, .journeyGame, .tutorial, .freeThreeGame, .archivedGame, .settings:
            gamePath.append(screen)
        }
    }

    private func showJourneyMap() {
        if gamePath.isEmpty && automaticTutorialStage != nil {
            automaticTutorialStage = .tutorial
        } else if gamePath == [.freeThreeGame] && automaticTutorialStage == .tutorial {
            gamePath.removeLast()
        } else if let last = gamePath.last, case .tutorialGame(_) = last {
            showTutorialMap(from: gamePath.count - 1)
        } else if let last = gamePath.last, case .freeThreeGame = last {
            showTutorialMap(from: gamePath.count - 1)
        } else if let last = gamePath.last, case .journeyGame(_) = last {
            gamePath.removeLast()
        } else {
            gamePath = [.journey]
        }
    }

    private func showTutorialMap(from gameIndex: Int) {
        if automaticTutorialStage == .tutorial, gameIndex == 0 {
            gamePath.removeAll()
            return
        }
        if gameIndex > 0, tutorialStage == .tutorial, isTutorialGame(gamePath[gameIndex - 1]) {
            gamePath.removeLast()
        } else if let mapIndex = gamePath[..<gameIndex].lastIndex(where: { $0 == .tutorial }) {
            gamePath.removeSubrange((mapIndex + 1)..<gamePath.count)
        } else {
            gamePath.removeSubrange(gameIndex..<gamePath.count)
            gamePath.append(.tutorial)
        }
    }

    private func isTutorialGame(_ screen: Screen) -> Bool {
        switch screen {
        case .tutorialGame, .guidedFiveGame: true
        default: false
        }
    }

    private func advanceTutorialStage(from source: Screen) {
        guard isTutorialGame(source) else { return }
        let isAutomaticRoot = gamePath.isEmpty && automaticTutorialStage == source
        let activeDestination = gamePath.last.flatMap { isTutorialGame($0) ? (tutorialStage ?? $0) : nil }
        guard isAutomaticRoot || activeDestination == source else { return }
        if case .tutorialGame(let mission) = source {
            guard tutorialProgressManager.completedMissions.contains(mission) else { return }
        }

        let next = tutorialProgressManager.openMission.map { Screen.tutorialGame(mission: $0.rawValue) } ?? .tutorial
        if isAutomaticRoot {
            automaticTutorialStage = next
        } else {
            // Keep the destination alive so a second tap cannot pop a newer board.
            tutorialStage = next
        }
    }

    private func skipTutorial() {
        tutorialProgressManager.skipTraining()
        exitTutorialToHome()
    }

    private func exitTutorialToHome() {
        gamePath.removeAll()
        tutorialStage = nil
        automaticTutorialStage = nil
        selectedTab = .game
    }
}
