import SwiftUI

struct StartView: View {
    @State private var saved: GameSnapshot?
    private var resumableCampaign: GameSnapshot? {
        guard let mission = tutorialProgressManager.openMission,
              let campaign = progressManager.loadProgress(pathMode: .tutorial),
              campaign.canResumeTutorial(mission) else { return nil }
        return campaign
    }
    private var resumableFreeFlight: GameSnapshot? {
        guard let flight = progressManager.loadProgress(), flight.isUnfinished,
              flight.pathMode == nil || flight.pathMode == .free else { return nil }
        return flight
    }
    private var resumableGame: GameSnapshot? {
        if let campaign = resumableCampaign { return campaign }
        return [progressManager.loadProgress(), progressManager.loadProgress(pathMode: .freeThree)]
            .compactMap { $0 }.first(where: \.isUnfinished)
    }
    var progressManager: GameProgressManager = .shared
    @ObservedObject var tutorialProgressManager: TutorialProgressManager = .shared
    var onNavigate: (Screen) -> Void

    var body: some View {
        ZStack {
            AtlasSky()
            GeometryReader { proxy in
                ScrollView {
                    VStack(spacing: 0) {
                        Text("Атлас слов")
                            .font(.custom("CormorantGaramond-Regular", size: 52, relativeTo: .largeTitle))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        Spacer(minLength: 26)
                        if let campaign = resumableCampaign, let flight = resumableFreeFlight {
                            resumeButton("Продолжить кампанию", pathMode: .tutorial,
                                         hint: savedPathName(campaign), id: "atlas-continue-campaign")
                            resumeButton("Продолжить свободный полёт", pathMode: flight.pathMode,
                                         hint: savedPathName(flight), id: "atlas-continue-flight")
                        } else if let saved {
                            Button { onNavigate(.resumeGame(pathMode: saved.pathMode)) } label: {
                                Text("Продолжить")
                                    .font(.custom("CormorantGaramond-Regular", size: 25, relativeTo: .title2))
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .padding(.horizontal, 12)
                                    .overlay(Capsule().strokeBorder(AtlasTheme.gold.opacity(0.82)))
                                    .background(AtlasTheme.night.opacity(0.64), in: Capsule())
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint(savedPathName(saved))
                            .accessibilityIdentifier("atlas-continue")
                            .padding(.bottom, 16)
                        }
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 9), GridItem(.flexible())], spacing: 9) {
                            homeTile("Созвездия", icon: .constellation, screen: .tutorial, id: "atlas-journey")
                            homeTile("Мои слова", icon: .book, screen: .foundWords, id: "atlas-home-words")
                            homeTile("Пройденные партии", icon: .archive, screen: .wonGames, id: "atlas-home-archive")
                            homeTile("Настройки", icon: .settings, screen: .settings, id: "atlas-settings")
                        }
                    }
                    .frame(maxWidth: 420)
                    .padding(.horizontal, 20)
                    .padding(.top, 24)
                    .padding(.bottom, 16)
                    .frame(minHeight: proxy.size.height)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
            }
        }
        .foregroundStyle(AtlasTheme.ivory)
        .tint(AtlasTheme.ivory)
        .preferredColorScheme(.dark)
        .onAppear { saved = resumableGame }
        .onChange(of: tutorialProgressManager.completedMissions) { _ in saved = resumableGame }
        .onReceive(progressManager.$wonGames) { _ in saved = resumableGame }
    }

    private func homeTile(_ title: String, icon: AtlasHomeIcon, screen: Screen, id: String) -> some View {
        Button { onNavigate(screen) } label: {
            VStack(spacing: 4) {
                icon.frame(width: 65, height: 45).accessibilityHidden(true)
                Text(title)
                    .font(.custom("CormorantGaramond-Regular", size: 23, relativeTo: .title3))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 122)
            .background(AtlasTheme.surface.opacity(0.70), in: RoundedRectangle(cornerRadius: 19))
            .overlay(RoundedRectangle(cornerRadius: 19).strokeBorder(AtlasTheme.secondary.opacity(0.65)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private func resumeButton(_ title: String, pathMode: GamePathMode?, hint: String, id: String) -> some View {
        Button { onNavigate(.resumeGame(pathMode: pathMode)) } label: {
            Text(title)
                .font(.custom("CormorantGaramond-Regular", size: 21, relativeTo: .title2))
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.horizontal, 12)
                .overlay(Capsule().strokeBorder(AtlasTheme.gold.opacity(0.82)))
                .background(AtlasTheme.night.opacity(0.64), in: Capsule())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(hint)
        .accessibilityIdentifier(id)
        .padding(.bottom, 8)
    }

    private func savedPathName(_ snapshot: GameSnapshot) -> String {
        if let mission = snapshot.tutorialMission {
            return "Миссия \(mission.rawValue) · \(AtlasJourney.letterCountLabel(mission.chapterLetterCount))"
        }
        guard snapshot.pathMode == .journey,
              let count = snapshot.chapterLetterCount,
              AtlasJourney.chapterCounts.contains(count) else { return "Свободная игра · \(AtlasJourney.letterCountLabel(snapshot.letters.count))" }
        return AtlasJourney.chapterTitle(count)
    }
}

struct CampaignMissionsView: View {
    let chapter: Int
    let progressManager: GameProgressManager
    @ObservedObject var progress: TutorialProgressManager
    var onNavigate: (Screen) -> Void

    var body: some View {
        let count = AtlasJourney.chapterCounts[chapter - 1]
        let missions = AtlasJourney.campaignMissions(inChapter: chapter)
        let saved = progressManager.loadProgress(pathMode: .tutorial)
        AtlasNightPage(title: AtlasJourney.chapterTitle(count), backID: "atlas-tutorial-back") {
            Text(AtlasJourney.letterCountLabel(count))
                .font(.subheadline)
                .foregroundStyle(AtlasTheme.secondary)
                .accessibilityIdentifier("atlas-mission-list-title")
            VStack(spacing: 0) {
                ForEach(Array(missions.enumerated()), id: \.element.rawValue) { index, mission in
                    missionRow(mission, number: index + 1, saved: saved)
                    AtlasNightDivider()
                }
                if progress.isFreeFlightUnlocked(letterCount: count) {
                    let savedFlight = progressManager.loadProgress().flatMap { snapshot in
                        snapshot.isUnfinished && (snapshot.pathMode == nil || snapshot.pathMode == .free)
                            && snapshot.letters.count == count ? snapshot : nil
                    }
                    Button {
                        if let savedFlight { onNavigate(.resumeGame(pathMode: savedFlight.pathMode)) }
                        else { onNavigate(.freeFlight(letterCount: count)) }
                    } label: {
                        AtlasNightRow(title: savedFlight == nil ? "Свободный полёт" : "Продолжить свободный полёт")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(savedFlight == nil
                                             ? "atlas-constellation-flight-\(count)"
                                             : "atlas-constellation-flight-resume-\(count)")
                } else {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Свободный полёт").font(.body)
                            Text("После \(missions.count) миссий").font(.subheadline)
                        }
                    } icon: {
                        Image(systemName: "lock").accessibilityHidden(true)
                    }
                    .foregroundStyle(AtlasTheme.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity, minHeight: 49, alignment: .leading)
                }
                AtlasNightDivider()
            }
        }
    }

    @ViewBuilder private func missionRow(_ mission: AtlasTutorialMission, number: Int, saved: GameSnapshot?) -> some View {
        let completed = progress.completedMissions.contains(mission.rawValue)
        if progress.openMission == mission {
            let canResume = saved?.canResumeTutorial(mission) == true
            VStack(alignment: .leading, spacing: 6) {
                Button { onNavigate(.tutorialGame(mission: mission.rawValue)) } label: {
                    missionLabel(number, symbol: "chevron.right", color: AtlasTheme.gold)
                        .background(AtlasTheme.surface.opacity(0.62), in: RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(AtlasTheme.gold.opacity(0.82)))
                }
                .buttonStyle(.plain)
                .accessibilityHint(canResume ? "Продолжить миссию" : "Начать миссию")
                .accessibilityIdentifier(canResume ? "atlas-tutorial-resume-\(mission.rawValue)" : "atlas-tutorial-start-\(mission.rawValue)")
                if saved?.tutorialMission == mission, saved?.matchesTutorialBoard(mission) == false {
                    Text("Старая партия сохранится отдельно.")
                        .font(.caption)
                        .foregroundStyle(AtlasTheme.gold)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("atlas-mission-card-\(mission.rawValue)")
        } else {
            missionLabel(number, symbol: completed ? "checkmark" : "lock",
                         color: completed ? AtlasTheme.gold : AtlasTheme.secondary)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Миссия \(number), \(completed ? "пройдена" : "закрыта")")
                .accessibilityIdentifier("atlas-mission-card-\(mission.rawValue)")
        }
    }

    private func missionLabel(_ number: Int, symbol: String, color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "sparkle").foregroundStyle(color).accessibilityHidden(true)
            Text("Миссия \(number)")
                .font(.custom("CormorantGaramond-Regular", size: 25, relativeTo: .title2))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Image(systemName: symbol).foregroundStyle(color).accessibilityHidden(true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }
}

struct JourneyMapView: View {
    @StateObject private var progress: JourneyProgressManager
    @ObservedObject private var stats: StatsManager
    @ObservedObject private var campaign: TutorialProgressManager
    private let showsCampaign: Bool
    @State private var pendingLaunch: JourneyLaunch?
    @State private var confirmReplacement = false
    @State private var savedSnapshot: GameSnapshot?
    @State private var selectedChapter: JourneyChapterSelection?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    private let gameProgressManager: GameProgressManager
    @Environment(\.dismiss) private var dismiss
    var onNavigate: (Screen) -> Void

    init(gameProgressManager: GameProgressManager = .shared,
         journeyProgressManager: JourneyProgressManager = .shared,
         statsManager: StatsManager = .shared,
         campaign: TutorialProgressManager? = nil,
         onNavigate: @escaping (Screen) -> Void) {
        self.gameProgressManager = gameProgressManager
        _progress = StateObject(wrappedValue: journeyProgressManager)
        _stats = ObservedObject(wrappedValue: statsManager)
        _campaign = ObservedObject(wrappedValue: campaign ?? .shared)
        showsCampaign = campaign != nil
        self.onNavigate = onNavigate
    }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = max(proxy.size.height, width * 1.78)
            let backgroundHeight = proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom
            ZStack {
                Image("AtlasMapEngraving")
                    .resizable().scaledToFill()
                    .frame(width: proxy.size.width, height: backgroundHeight)
                    .clipped()
                    .offset(y: -proxy.safeAreaInsets.top)
                    .accessibilityHidden(true)
                Group {
                    if dynamicTypeSize.isAccessibilitySize && showsCampaign {
                        accessibleCampaignMap
                    } else if dynamicTypeSize.isAccessibilitySize {
                        accessibleMap(width: width)
                    } else {
                        ScrollView(.vertical) {
                            mapScene(width: width, height: height)
                        }
                        .scrollIndicators(.hidden)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .foregroundStyle(AtlasTheme.ivory)
        .tint(AtlasTheme.ivory)
        .toolbar(.hidden, for: .navigationBar)
        .preferredColorScheme(.dark)
        .onAppear { savedSnapshot = gameProgressManager.loadProgress() }
        .sheet(item: $selectedChapter, onDismiss: handleChapterSheetDismissal) { selection in
            chapterSheet(selection.count)
        }
        .alert("Заменить сохранённую партию?", isPresented: $confirmReplacement) {
            Button("Заменить", role: .destructive) { confirmLaunch() }
            Button("Отмена", role: .cancel) { pendingLaunch = nil }
        } message: {
            Text("Сначала будет подобран новый набор. Если поиск отменить или он не найдёт подходящий набор, текущая партия сохранится.")
        }
    }

    private func mapScene(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            AtlasMapTrail()
                .stroke(AtlasTheme.ivory.opacity(0.62), style: StrokeStyle(lineWidth: 0.65, lineCap: .round, dash: [1.1, 3.8]))
                .frame(width: width, height: height)
                .accessibilityHidden(true)

            AtlasMapWayfindingStars()
                .frame(width: width, height: height)
                .accessibilityHidden(true)

            Text("Путь созвездий")
                .font(.custom("CormorantGaramond-Regular", size: width * 0.09, relativeTo: .largeTitle))
                .lineLimit(1)
                .minimumScaleFactor(0.82)
                .frame(width: width * 0.90)
                .position(x: width * 0.50, y: height * 0.155)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(showsCampaign ? "atlas-campaign-title" : "atlas-journey-title")

            Text(showsCampaign ? "\(campaign.campaignCompletionCount) из 35 миссий" : "От первых звёзд к дальнему свету")
                .font(.custom("CormorantGaramond-Regular", size: width * 0.025, relativeTo: .caption))
                .tracking(1.7)
                .foregroundStyle(AtlasTheme.ivory.opacity(0.88))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: width * 0.90)
                .position(x: width * 0.50, y: height * 0.204)

            ForEach(Array(AtlasJourney.chapterCounts.enumerated()), id: \.element) { index, count in
                mapChapter(count, index: index, width: width, height: height)
            }

            if !showsCampaign { freeGameControl(width: width, height: height) }

            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .medium))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Назад")
            .accessibilityIdentifier("atlas-journey-back")
            .position(x: 30, y: 26)
        }
        .frame(width: width, height: height)
        .clipped()
    }

    private func mapChapter(_ count: Int, index: Int, width: CGFloat, height: CGFloat) -> some View {
        let starCenters: [(CGFloat, CGFloat)] = [(0.26, 0.305), (0.50, 0.465), (0.40, 0.645), (0.55, 0.795)]
        let labelOrigins: [(CGFloat, CGFloat)] = [(0.365, 0.282), (0.61, 0.45), (0.50, 0.64), (0.64, 0.79)]
        let center = starCenters[index]
        let origin = labelOrigins[index]
        let missions = AtlasJourney.campaignMissions(inChapter: index + 1)
        let done = missions.filter { campaign.completedMissions.contains($0.rawValue) }.count
        let chapterAvailable = missions.contains { $0 == campaign.openMission }
        let isOpen = showsCampaign ? chapterAvailable || done > 0 : progress.openChapters.contains(count)
        let isCompleted = showsCampaign ? done == missions.count : (stats.journeyGameStats[count]?.wins ?? 0) > 0
        let hasMatchingSave = savedSnapshot.map { isJourneySnapshot($0) && $0.chapterLetterCount == count } ?? false
        let starColor = chapterColor(index: index, isOpen: isOpen)
        let groupSize = width * 0.14
        let labelWidth = width * (0.96 - origin.0)
        let titleY = height * origin.1
        let labelHeight = width * (!showsCampaign && isOpen ? 0.19 : 0.11)
        let action = {
            if showsCampaign { onNavigate(.campaignMissions(chapter: index + 1)) }
            else { selectedChapter = JourneyChapterSelection(count: count) }
        }

        return ZStack(alignment: .topLeading) {
            Button(action: action) {
                if showsCampaign {
                    AtlasMapObject(chapter: index + 1)
                        .frame(width: width * 0.23, height: width * 0.20)
                        .contentShape(Rectangle())
                } else {
                    AtlasJourneyConstellation(color: starColor, isWarm: index == 0 && isOpen)
                        .frame(width: groupSize, height: groupSize)
                        .contentShape(Rectangle())
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(showsCampaign
                                ? "\(AtlasJourney.chapterTitle(count)), \(done) из \(missions.count) миссий"
                                : chapterAccessibilityLabel(count: count, isOpen: isOpen))
            .accessibilityIdentifier(showsCampaign ? "atlas-tutorial-chapter-\(index + 1)"
                                     : (isOpen ? "atlas-journey-info-\(count)" : "atlas-journey-locked-\(count)"))
            .position(x: width * center.0, y: height * center.1)

            VStack(alignment: .leading, spacing: 2) {
                if !isOpen && !showsCampaign {
                    Image(systemName: "lock.fill")
                        .font(.system(size: width * 0.026, weight: .regular))
                        .foregroundStyle(AtlasTheme.secondary.opacity(0.76))
                        .accessibilityHidden(true)
                }
                HStack(spacing: 5) {
                    Button(action: action) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(AtlasJourney.chapterTitle(count))
                                .font(.custom("CormorantGaramond-Regular", size: width * 0.042, relativeTo: .title3))
                                .foregroundStyle(showsCampaign && !isOpen ? AtlasTheme.secondary : starColor.opacity(isOpen ? 0.98 : 0.60))
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                            if showsCampaign {
                                Text(AtlasJourney.letterCountLabel(count))
                                    .font(.caption2)
                                    .tracking(1)
                                    .foregroundStyle(AtlasTheme.secondary)
                            }
                        }
                        .padding(.vertical, showsCampaign ? 6 : 0)
                        .frame(minHeight: showsCampaign ? 44 : nil, alignment: .center)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier(showsCampaign ? "atlas-campaign-label-\(count)"
                                             : (isOpen ? "atlas-journey-title-\(count)" : "atlas-journey-title-locked-\(count)"))
                    if isCompleted {
                        Image(systemName: "checkmark")
                            .font(.system(size: width * 0.024, weight: .semibold))
                            .foregroundStyle(AtlasTheme.gold)
                            .accessibilityLabel("Пройдено")
                    }
                }
                if !showsCampaign {
                    Text(AtlasJourney.letterCountLabel(count))
                        .font(.custom("CormorantGaramond-Regular", size: width * 0.023, relativeTo: .caption))
                        .tracking(1.5)
                        .foregroundStyle(AtlasTheme.secondary.opacity(isOpen ? 0.95 : 0.58))
                        .accessibilityIdentifier("atlas-journey-count-\(count)")
                }

                if isOpen && !showsCampaign {
                    Button(hasMatchingSave ? "Продолжить →" : "Начать →") {
                        if hasMatchingSave {
                            onNavigate(.game(forceNewGame: false))
                        } else {
                            requestLaunch(.chapter(count))
                        }
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(index == 0 ? AtlasTheme.gold : AtlasTheme.ivory.opacity(0.90))
                    .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(hasMatchingSave ? "atlas-journey-resume-\(count)" : "atlas-journey-start-\(count)")
                }
            }
            .frame(width: labelWidth, alignment: .leading)
            .position(x: width * origin.0 + labelWidth / 2,
                      y: titleY + labelHeight / 2)
        }
        .frame(width: width, height: height)
        .accessibilityElement(children: .contain)
    }

    private var accessibleCampaignMap: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Button { dismiss() } label: {
                    Label("Назад", systemImage: "chevron.left").frame(minHeight: 44)
                }
                .accessibilityIdentifier("atlas-journey-back")
                Text("Путь созвездий")
                    .font(.custom("CormorantGaramond-Regular", size: 38, relativeTo: .largeTitle))
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("atlas-campaign-title")
                Text("\(campaign.campaignCompletionCount) из 35 миссий")
                VStack(alignment: .leading, spacing: 26) {
                    ForEach(Array(AtlasJourney.chapterCounts.enumerated()), id: \.element) { index, count in
                        let open = { onNavigate(.campaignMissions(chapter: index + 1)) }
                        HStack(spacing: 12) {
                            Button(action: open) {
                                AtlasMapObject(chapter: index + 1)
                                    .frame(width: 64, height: 56)
                                    .contentShape(Rectangle())
                            }
                            .accessibilityLabel(AtlasJourney.chapterTitle(count))
                            .accessibilityIdentifier("atlas-tutorial-chapter-\(index + 1)")
                            Button(action: open) {
                                Text(AtlasJourney.chapterLabel(count))
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(minHeight: 44, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .accessibilityIdentifier("atlas-campaign-label-\(count)")
                        }
                    }
                }
                .background(alignment: .leading) {
                    AtlasMapTrail()
                        .stroke(AtlasTheme.ivory.opacity(0.55), style: StrokeStyle(lineWidth: 0.8, dash: [1, 4]))
                        .frame(width: 75)
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(.plain)
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func freeGameControl(width: CGFloat, height: CGFloat) -> some View {
        let hasFreeSave = savedSnapshot.map { !isJourneySnapshot($0) } ?? false
        return HStack(spacing: 0) {
            Button {
                if hasFreeSave { onNavigate(.game(forceNewGame: false)) }
                else { requestLaunch(.free) }
            } label: {
                VStack(spacing: 4) {
                    Text(hasFreeSave ? "Продолжить игру" : "Свободная игра")
                        .font(.custom("CormorantGaramond-Regular", size: width * 0.035, relativeTo: .body))
                        .tracking(1.6)
                    Capsule().fill(AtlasTheme.ivory.opacity(0.65)).frame(width: width * 0.11, height: 0.7)
                }
                .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(hasFreeSave ? "Продолжить свободную игру" : "Свободная игра")
            .accessibilityIdentifier(hasFreeSave ? "atlas-continue-free-game" : "atlas-free-game")

            if hasFreeSave {
                Menu {
                    Button("Новая свободная игра", role: .destructive) { requestLaunch(.free) }
                        .accessibilityIdentifier("atlas-new-free-game")
                } label: {
                    Image(systemName: "ellipsis")
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Новая свободная игра")
                .accessibilityIdentifier("atlas-free-game-menu")
            }
        }
        .foregroundStyle(AtlasTheme.ivory.opacity(0.9))
        .position(x: width * 0.5, y: height * 0.96)
    }

    private func accessibleMap(width: CGFloat) -> some View {
        ZStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Button { dismiss() } label: {
                        Label("Назад", systemImage: "chevron.left")
                            .frame(minHeight: 44, alignment: .leading)
                    }
                    .accessibilityIdentifier("atlas-journey-back")
                    Text("Путь созвездий")
                        .font(.custom("CormorantGaramond-Regular", size: 40, relativeTo: .largeTitle))
                        .accessibilityAddTraits(.isHeader)
                    Text("От первых звёзд к дальнему свету")
                        .font(.title3).foregroundStyle(AtlasTheme.secondary)
                    ForEach(Array(AtlasJourney.chapterCounts.enumerated()), id: \.element) { index, count in
                        accessibleChapter(count, index: index)
                    }
                    let hasFreeSave = savedSnapshot.map { !isJourneySnapshot($0) } ?? false
                    HStack {
                        Button(hasFreeSave ? "Продолжить свободную игру" : "Свободная игра") {
                            if hasFreeSave { onNavigate(.game(forceNewGame: false)) }
                            else { requestLaunch(.free) }
                        }
                        .font(.title3).frame(minHeight: 52)
                        .accessibilityIdentifier(hasFreeSave ? "atlas-continue-free-game" : "atlas-free-game")
                        if hasFreeSave {
                            Menu {
                                Button("Новая свободная игра", role: .destructive) { requestLaunch(.free) }
                                    .accessibilityIdentifier("atlas-new-free-game")
                            } label: {
                                Image(systemName: "ellipsis").frame(width: 44, height: 44)
                            }
                            .accessibilityLabel("Новая свободная игра")
                        }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 36)
                .padding(.bottom, 40)
                .frame(maxWidth: 620, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func accessibleChapter(_ count: Int, index: Int) -> some View {
        let isOpen = progress.openChapters.contains(count)
        let hasMatchingSave = savedSnapshot.map { isJourneySnapshot($0) && $0.chapterLetterCount == count } ?? false
        let isCompleted = (stats.journeyGameStats[count]?.wins ?? 0) > 0
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                AtlasJourneyConstellation(color: chapterColor(index: index, isOpen: isOpen), isWarm: index == 0 && isOpen)
                    .frame(width: 60, height: 60)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(AtlasJourney.chapterTitle(count)).font(.title2)
                    Text(AtlasJourney.letterCountLabel(count)).font(.body).tracking(1.5).foregroundStyle(AtlasTheme.secondary)
                }
            }
            if isCompleted {
                Text("Пройдено")
                    .font(.body.weight(.medium))
                    .foregroundStyle(AtlasTheme.gold)
                    .accessibilityIdentifier("atlas-journey-completed-\(count)")
            }
            if isOpen {
                Button(hasMatchingSave ? "Продолжить" : "Начать") {
                    if hasMatchingSave { onNavigate(.game(forceNewGame: false)) }
                    else { requestLaunch(.chapter(count)) }
                }
                .font(.title3).frame(minHeight: 50)
                .accessibilityIdentifier(hasMatchingSave ? "atlas-journey-resume-\(count)" : "atlas-journey-start-\(count)")
                Button("Условия и новый набор") { selectedChapter = JourneyChapterSelection(count: count) }
                    .font(.body).frame(minHeight: 44)
            } else {
                Label {
                    Text("Откроется после победы в предыдущей главе. Выполните цель главы.")
                        .accessibilityIdentifier("atlas-journey-locked-\(count)")
                } icon: {
                    Image(systemName: "lock.fill").accessibilityHidden(true)
                }
                .font(.body).foregroundStyle(AtlasTheme.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
        .accessibilityElement(children: .contain)
    }

    private func chapterSheet(_ count: Int) -> some View {
        let isOpen = progress.openChapters.contains(count)
        let hasMatchingSave = savedSnapshot.map { isJourneySnapshot($0) && $0.chapterLetterCount == count } ?? false
        return NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(AtlasJourney.chapterTitle(count))
                        .font(.custom("CormorantGaramond-Regular", size: 34, relativeTo: .largeTitle))
                        .accessibilityAddTraits(.isHeader)
                    Text(AtlasJourney.letterCountLabel(count))
                        .font(.subheadline).tracking(1.5).foregroundStyle(AtlasTheme.secondary)
                    Text("Найдите не меньше \(count) разных слов и наберите порог главы.")
                        .font(.body).fixedSize(horizontal: false, vertical: true)
                    if !isOpen {
                        Label("Откроется после победы в предыдущей главе.", systemImage: "lock.fill")
                            .font(.body).foregroundStyle(AtlasTheme.secondary)
                            .accessibilityIdentifier("atlas-journey-locked-\(count)")
                    } else if hasMatchingSave {
                        Button("Продолжить") { selectedChapter = nil; onNavigate(.game(forceNewGame: false)) }
                            .buttonStyle(AtlasButtonStyle(primary: true))
                            .accessibilityIdentifier("atlas-journey-resume-\(count)")
                        Button("Новый набор") {
                            pendingLaunch = .chapter(count)
                            selectedChapter = nil
                        }
                        .buttonStyle(AtlasButtonStyle())
                        .accessibilityIdentifier("atlas-journey-new-\(count)")
                    } else {
                        Button("Начать главу") {
                            pendingLaunch = .chapter(count)
                            selectedChapter = nil
                        }
                        .buttonStyle(AtlasButtonStyle(primary: true))
                        .accessibilityIdentifier("atlas-journey-start-\(count)")
                    }
                    Spacer(minLength: 0)
                }
                .padding(24)
                .frame(maxWidth: 520, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .background(AtlasTheme.night.ignoresSafeArea())
            .foregroundStyle(AtlasTheme.ivory)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { selectedChapter = nil }
                        .frame(minHeight: 44)
                }
            }
        }
        .tint(AtlasTheme.ivory)
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.medium, .large] : [.height(isOpen ? 360 : 300), .medium])
        .presentationDragIndicator(.visible)
    }

    private func chapterColor(index: Int, isOpen: Bool) -> Color {
        guard isOpen else { return AtlasTheme.secondary.opacity(0.65) }
        return index == 0 ? AtlasTheme.ivory : Color(red: 0.78, green: 0.88, blue: 1.0)
    }

    private func chapterAccessibilityLabel(count: Int, isOpen: Bool) -> String {
        if isOpen { return "\(AtlasJourney.chapterTitle(count)), \(AtlasJourney.letterCountLabel(count)). Условия и новый набор." }
        return "\(AtlasJourney.chapterTitle(count)), закрыта. Откроется после победы в предыдущей главе. Требование: не меньше \(count) разных слов и порог главы."
    }

    private func handleChapterSheetDismissal() {
        guard pendingLaunch != nil else { return }
        if savedSnapshot != nil { confirmReplacement = true }
        else { confirmLaunch() }
    }

    private func isJourneySnapshot(_ snapshot: GameSnapshot) -> Bool {
        snapshot.pathMode == .journey
            && snapshot.chapterLetterCount.map(AtlasJourney.chapterCounts.contains) == true
    }

    private func requestLaunch(_ launch: JourneyLaunch) {
        pendingLaunch = launch
        if savedSnapshot != nil {
            confirmReplacement = true
        } else {
            confirmLaunch()
        }
    }

    private func confirmLaunch() {
        guard let pendingLaunch else { return }
        switch pendingLaunch {
        case .chapter(let count):
            onNavigate(.journeyGame(chapterLetterCount: count))
        case .free:
            onNavigate(.game(forceNewGame: true))
        }
        self.pendingLaunch = nil
    }
}

private enum JourneyLaunch {
    case chapter(Int)
    case free
}

private struct JourneyChapterSelection: Identifiable {
    let count: Int
    var id: Int { count }
}

private struct AtlasJourneyConstellation: View {
    let color: Color
    let isWarm: Bool

    private let stars: [(CGFloat, CGFloat, CGFloat, Bool)] = [
        (0.16, 0.25, 5.4, true), (0.37, 0.12, 3.8, false), (0.54, 0.31, 7.2, true),
        (0.78, 0.18, 4.1, false), (0.84, 0.55, 5.2, true), (0.67, 0.82, 3.5, false),
        (0.38, 0.68, 6.0, true), (0.12, 0.79, 3.6, false), (0.48, 0.43, 4.1, false)
    ]

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                ForEach(stars.indices, id: \.self) { index in
                    let star = stars[index]
                    ZStack {
                        Circle()
                            .fill(color.opacity(isWarm ? 0.46 : 0.34))
                            .frame(width: star.2 * 2.8, height: star.2 * 2.8)
                            .blur(radius: star.2 * 1.5)
                        if star.3 {
                            Rectangle().fill(color.opacity(0.78)).frame(width: 0.55, height: star.2 * 3.0)
                            Rectangle().fill(color.opacity(0.78)).frame(width: star.2 * 3.0, height: 0.55)
                        }
                        Circle().fill(.white).frame(width: star.2 * 0.72, height: star.2 * 0.72)
                            .shadow(color: color.opacity(isWarm ? 0.9 : 0.75), radius: star.2 * 2.3)
                    }
                        .position(x: proxy.size.width * star.0, y: proxy.size.height * star.1)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

private struct AtlasMapTrail: Shape {
    func path(in rect: CGRect) -> Path {
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.width * x, y: rect.height * y)
        }
        var path = Path()
        path.move(to: point(0.27, 0.335))
        path.addCurve(to: point(0.485, 0.445),
                      control1: point(0.29, 0.38), control2: point(0.37, 0.405))
        path.addCurve(to: point(0.415, 0.625),
                      control1: point(0.55, 0.505), control2: point(0.36, 0.55))
        path.addCurve(to: point(0.55, 0.775),
                      control1: point(0.43, 0.69), control2: point(0.52, 0.72))
        return path
    }
}

private struct AtlasMapWayfindingStars: View {
    private let points: [(CGFloat, CGFloat, CGFloat)] = [
        (0.39, 0.375, 1.3), (0.54, 0.545, 1.1), (0.33, 0.57, 1.4),
        (0.61, 0.70, 1.1), (0.47, 0.735, 1.25), (0.29, 0.43, 0.9)
    ]

    var body: some View {
        Canvas { context, size in
            for point in points {
                let center = CGPoint(x: size.width * point.0, y: size.height * point.1)
                var ray = Path()
                ray.move(to: CGPoint(x: center.x - point.2 * 3.2, y: center.y))
                ray.addLine(to: CGPoint(x: center.x + point.2 * 3.2, y: center.y))
                ray.move(to: CGPoint(x: center.x, y: center.y - point.2 * 3.2))
                ray.addLine(to: CGPoint(x: center.x, y: center.y + point.2 * 3.2))
                context.stroke(ray, with: .color(AtlasTheme.ivory.opacity(0.42)), lineWidth: 0.45)
                let dot = CGRect(x: center.x - point.2 * 0.7, y: center.y - point.2 * 0.7,
                                 width: point.2 * 1.4, height: point.2 * 1.4)
                context.fill(Path(ellipseIn: dot), with: .color(AtlasTheme.ivory.opacity(0.78)))
            }
        }
        .accessibilityHidden(true)
    }
}

private struct AtlasNightTextButtonStyle: ButtonStyle {
    var primary = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(primary ? .semibold : .medium))
            .foregroundStyle(primary ? AtlasTheme.ivory : AtlasTheme.secondary)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct AtlasRulesView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                section("Составляйте слова", "Проведите пальцем по буквам, не отпуская экран. Повторно выбрать букву можно, если отвести палец от её зоны и вернуться к ней. Принимаются слова из набора текущего уровня.")
                section("Список слов", "Откройте список кнопкой в верхней части игрового экрана. Найденные слова видны, остальные ответы скрыты. После сдачи раскрывается весь список. Нажмите на открытое слово, чтобы прочитать статью из выбранных словарей.")
                section("Свободный полёт", "Каждый размер открывается в своём созвездии после всех его миссий. Для 3 букв нужно пройти 5 миссий, для 5, 7 и 9 букв — по 10. Для победы на поле из 7 букв нужно набрать 200 ★ и найти не меньше 7 разных допустимых слов. На поле из 9 букв — 350 ★ и 9 слов. Для 3 и 5 букв действует показанный порог уровня.")
                section("Путь созвездий", "На карте четыре созвездия и 35 миссий. В первом уроке соберите СОН по подсказке, затем найдите слово самостоятельно и наберите 10 ★. В остальных миссиях решите загадку и найдите нужное число разных слов. Пороги для 3, 5, 7 и 9 букв — 20, 45, 90 и 125 ★ соответственно.")
                section("Очки", "За слово из 2–3 букв начисляется 5 очков, за 4 буквы — 10, за 5 — 20, за 6 — 30, за 7 — 50. За каждую следующую букву после семи начисляется ещё 10 очков. В свободной игре и прежних главах полный набор даёт ещё 5 очков за каждое допустимое слово.")
                section("После победы", "Если остались допустимые слова, можно доиграть партию и получить обычные очки за новые ответы. Когда найдены все слова, бонус полного набора начисляется один раз. Команда «Сдаюсь» раскрывает ответы и отключает ввод; статьи слов доступны из списка.")
            }
            .padding(24)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(AtlasTheme.paper.ignoresSafeArea())
        .toolbar(.visible, for: .navigationBar)
        .navigationTitle("Правила")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(AtlasTheme.paper, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.light, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Готово") { dismiss() }
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("atlas-rules-close")
            }
        }
        .tint(AtlasTheme.ink)
    }

    private func section(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title)
                .font(.custom("CormorantGaramond-Regular", size: 26, relativeTo: .title3).weight(.semibold))
                .foregroundStyle(AtlasTheme.ink)
                .accessibilityAddTraits(.isHeader)
            Text(body)
                .font(.body)
                .foregroundStyle(AtlasTheme.ink)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct AtlasProjectView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                section("Атлас слов", "Составляйте слова, проводя пальцем по буквам, открывайте найденные статьи и собирайте созвездия в учебном пути.")
                section("Толковый словарь", "В текущем словаре используются толкования С. И. Ожегова, А. П. Евгеньевой и В. И. Даля.")
            }
            .padding(24)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(AtlasTheme.paper.ignoresSafeArea())
        .toolbar(.visible, for: .navigationBar)
        .navigationTitle("О проекте")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(AtlasTheme.paper, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.light, for: .navigationBar)
        .tint(AtlasTheme.ink)
    }

    private func section(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title)
                .font(.custom("CormorantGaramond-Regular", size: 26, relativeTo: .title3).weight(.semibold))
                .foregroundStyle(AtlasTheme.ink)
                .accessibilityAddTraits(.isHeader)
            Text(body)
                .font(.body)
                .foregroundStyle(AtlasTheme.ink)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
