import SwiftUI

struct StartView: View {
    @State private var saved: GameSnapshot?
    private var resumableGame: GameSnapshot? {
        let campaign = progressManager.loadProgress(pathMode: .tutorial)
        if let mission = tutorialProgressManager.openMission,
           campaign?.canResumeTutorial(mission) == true {
            return campaign
        }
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
                    VStack(spacing: 26) {
                        HStack {
                            Spacer()
                            Button { onNavigate(.settings) } label: { Image(systemName: "slider.horizontal.3").frame(width: 44, height: 44) }
                                .accessibilityLabel("Настройки").accessibilityIdentifier("atlas-settings")
                        }
                        VStack(spacing: 12) {
                            Text("Атлас слов")
                                .font(.custom("CormorantGaramond-Regular", size: 48, relativeTo: .largeTitle))
                                .multilineTextAlignment(.center)
                            Text("Находите слова.\nСобирайте своё созвездие.")
                                .font(.body).multilineTextAlignment(.center).foregroundStyle(AtlasTheme.secondary)
                        }
                        Spacer(minLength: 12)
                        VStack(spacing: 14) {
                            if let saved {
                                Button { onNavigate(.resumeGame(pathMode: saved.pathMode)) } label: {
                                    VStack(spacing: 5) {
                                        Text("Продолжить")
                                        Text(savedPathName(saved))
                                            .font(.caption.weight(.medium))
                                        Text("Найдено \(saved.foundWords.count) из \(saved.validWords.count)").font(.caption)
                                    }
                                    .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(AtlasContinueButtonStyle()).accessibilityIdentifier("atlas-continue")
                            }
                            Button { onNavigate(.tutorial) } label: {
                                VStack(spacing: 5) {
                                    Label("Путь созвездий", systemImage: "sparkles")
                                    Text("\(tutorialProgressManager.campaignCompletionCount) из 35 миссий")
                                        .font(.caption.weight(.medium))
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(AtlasButtonStyle())
                            .accessibilityIdentifier("atlas-journey")
                        }
                        .frame(maxWidth: 420)
                    }
                    .padding(24)
                    .padding(.bottom, 88)
                    .frame(minHeight: proxy.size.height)
                }
            }
        }
        .foregroundStyle(AtlasTheme.ivory)
        .tint(AtlasTheme.ivory)
        .onAppear { saved = resumableGame }
        .onChange(of: tutorialProgressManager.completedMissions) { _ in saved = resumableGame }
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

private struct AtlasContinueButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 8) {
            configuration.label
            Capsule()
                .fill(AtlasTheme.gold.opacity(0.66))
                .frame(width: 26, height: 2)
                .accessibilityHidden(true)
        }
        .font(.body.weight(.semibold))
        .multilineTextAlignment(.center)
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .frame(maxWidth: .infinity, minHeight: 48)
        .foregroundStyle(AtlasTheme.ivory)
        .background(AtlasTheme.surface.opacity(reduceTransparency ? 1 : 0.9), in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24)
            .strokeBorder(AtlasTheme.gold.opacity(0.68), lineWidth: 1.1))
        .opacity(configuration.isPressed ? 0.72 : 1)
    }
}

struct CampaignMissionsView: View {
    let chapter: Int
    let progressManager: GameProgressManager
    @ObservedObject var progress: TutorialProgressManager
    var onNavigate: (Screen) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Image("AtlasMapEngraving").resizable().scaledToFill().ignoresSafeArea()
            AtlasSky().opacity(0.55).ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Button { dismiss() } label: {
                        Label("К созвездиям", systemImage: "chevron.left").frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("atlas-tutorial-back")
                    campaignMissionList(chapter)
                }
                .padding(24)
                .frame(maxWidth: 620, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .foregroundStyle(AtlasTheme.ivory)
        .tint(AtlasTheme.ivory)
        .toolbar(.hidden, for: .navigationBar)
    }

    @ViewBuilder private func campaignMissionList(_ chapter: Int) -> some View {
        let count = AtlasJourney.chapterCounts[chapter - 1]
        Text(AtlasJourney.chapterTitle(count))
            .font(.custom("CormorantGaramond-Regular", size: 38, relativeTo: .largeTitle))
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("atlas-mission-list-title")
        Text("\(AtlasJourney.letterCountLabel(count)) · \(AtlasJourney.campaignMissions(inChapter: chapter).count) миссий")
            .font(.subheadline).tracking(1.1).foregroundStyle(AtlasTheme.secondary)
        if progress.isFreeFlightUnlocked(letterCount: count) {
            Button { onNavigate(.freeFlight(letterCount: count)) } label: {
                Label("Свободный полёт · \(AtlasJourney.letterCountLabel(count))", systemImage: "sparkle")
            }
            .buttonStyle(AtlasButtonStyle(primary: true))
            .accessibilityIdentifier("atlas-constellation-flight-\(count)")
        }
        ForEach(AtlasJourney.campaignMissions(inChapter: chapter), id: \.rawValue) { mission in
            missionCard(mission)
        }
    }

    @ViewBuilder private func missionCard(_ mission: AtlasTutorialMission) -> some View {
        let isOpen = progress.openMission == mission || progress.completedMissions.contains(mission.rawValue)
        let saved = progressManager.loadProgress(pathMode: .tutorial)
        let matchingBoard = saved?.matchesTutorialBoard(mission) == true
        let legacySavedParty = saved?.tutorialMission == mission && !matchingBoard
        let canResume = saved?.canResumeTutorial(mission) == true
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                AtlasGlowingGlyph(text: progress.completedMissions.contains(mission.rawValue) ? "✦" : "\(mission.rawValue)",
                                  font: .system(size: 21, weight: .light))
                    .frame(width: 36, height: 36)
                Text(missionTitle(mission)).font(.title3.weight(.medium))
                Spacer()
                if progress.completedMissions.contains(mission.rawValue) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(AtlasTheme.gold)
                } else if !isOpen {
                    Image(systemName: "lock.fill").foregroundStyle(AtlasTheme.secondary)
                }
            }
            Text(AtlasJourney.letterCountLabel(mission.chapterLetterCount))
                .font(.caption.weight(.medium)).tracking(3).foregroundStyle(AtlasTheme.gold)
            Text(mission.goalDescription).font(.body).fixedSize(horizontal: false, vertical: true)
            if legacySavedParty {
                Text("Старая партия сохранится отдельно перед началом этой загадки.")
                    .font(.caption).foregroundStyle(AtlasTheme.gold)
            }
            if isOpen && !progress.completedMissions.contains(mission.rawValue) {
                Button(canResume ? "Продолжить" : "Начать миссию") {
                    onNavigate(.tutorialGame(mission: mission.rawValue))
                }
                .buttonStyle(AtlasButtonStyle(primary: true))
                .accessibilityIdentifier(canResume ? "atlas-tutorial-resume-\(mission.rawValue)" : "atlas-tutorial-start-\(mission.rawValue)")
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AtlasTheme.night.opacity(0.72), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(AtlasTheme.ivory.opacity(0.2), lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("atlas-mission-card-\(mission.rawValue)")
    }

    private func missionTitle(_ mission: AtlasTutorialMission) -> String {
        switch mission {
        case .firstStars: "Первые слова"
        case .arch: "Загадка для гостей"
        default: mission.displayTitle
        }
    }
}

struct JourneyMapView: View {
    @StateObject private var progress: JourneyProgressManager
    @ObservedObject private var stats: StatsManager
    @ObservedObject private var campaign: TutorialProgressManager
    private let showsCampaign: Bool
    @State private var showsFreeFlightOptions = false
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
        .sheet(isPresented: $showsFreeFlightOptions, onDismiss: handleChapterSheetDismissal) {
            freeFlightOptions
        }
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

            if showsCampaign {
                if !campaign.freeFlightLetterCounts.isEmpty {
                    freeFlightButton.position(x: width * 0.5, y: height * 0.925)
                }
            } else {
                freeGameControl(width: width, height: height)
            }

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
                AtlasJourneyConstellation(color: starColor, isWarm: index == 0 && isOpen)
                    .frame(width: groupSize, height: groupSize)
                    .contentShape(Rectangle())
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
                        Text(AtlasJourney.chapterTitle(count))
                            .font(.custom("CormorantGaramond-Regular", size: width * 0.042, relativeTo: .title3))
                            .foregroundStyle(showsCampaign && !isOpen ? AtlasTheme.secondary : starColor.opacity(isOpen ? 0.98 : 0.60))
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.vertical, showsCampaign ? 11 : 0)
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
                Text(AtlasJourney.letterCountLabel(count))
                    .font(.custom("CormorantGaramond-Regular", size: width * 0.023, relativeTo: .caption))
                    .tracking(1.5)
                    .foregroundStyle(AtlasTheme.secondary.opacity(isOpen || showsCampaign ? 0.95 : 0.58))
                    .accessibilityIdentifier("atlas-journey-count-\(count)")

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
                Text("Путь созвездий").font(.largeTitle)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("atlas-campaign-title")
                Text("\(campaign.campaignCompletionCount) из 35 миссий")
                ForEach(Array(AtlasJourney.chapterCounts.enumerated()), id: \.element) { index, count in
                    Button {
                        onNavigate(.campaignMissions(chapter: index + 1))
                    } label: {
                        Label(AtlasJourney.chapterLabel(count), systemImage: "sparkles")
                            .frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("atlas-tutorial-chapter-\(index + 1)")
                }
                if !campaign.freeFlightLetterCounts.isEmpty { freeFlightButton }
            }
            .buttonStyle(.plain)
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var freeFlightButton: some View {
        Button { showsFreeFlightOptions = true } label: {
            Label("Свободный полёт", systemImage: "sparkle")
                .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("atlas-tutorial-free-flight")
    }

    private var freeFlightOptions: some View {
        NavigationStack {
            List {
                ForEach(campaign.freeFlightLetterCounts, id: \.self) { count in
                    Button(AtlasJourney.letterCountLabel(count)) {
                        pendingLaunch = .flight(count)
                        showsFreeFlightOptions = false
                    }
                    .accessibilityIdentifier("atlas-free-flight-\(count)")
                }
                ForEach([GamePathMode.free, .freeThree], id: \.self) { mode in
                    if let saved = gameProgressManager.loadProgress(pathMode: mode),
                       saved.isUnfinished, saved.pathMode != .journey {
                        Button("Продолжить · \(AtlasJourney.letterCountLabel(saved.letters.count))") {
                            pendingLaunch = .resumeFlight(mode)
                            showsFreeFlightOptions = false
                        }
                        .accessibilityIdentifier("atlas-free-flight-resume-\(mode.rawValue)")
                    }
                }
            }
            .navigationTitle("Свободный полёт")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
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
        switch pendingLaunch {
        case .resumeFlight, .flight:
            confirmLaunch()
        default:
            if savedSnapshot != nil { confirmReplacement = true }
            else { confirmLaunch() }
        }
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
        case .flight(let count):
            onNavigate(.freeFlight(letterCount: count))
        case .resumeFlight(let mode):
            onNavigate(.resumeGame(pathMode: mode))
        }
        self.pendingLaunch = nil
    }
}

private enum JourneyLaunch {
    case chapter(Int)
    case free
    case flight(Int)
    case resumeFlight(GamePathMode)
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
                section("Свободный полёт", "Каждый размер открывается на карте после всех миссий своего созвездия. Для 3 букв нужно пройти 5 миссий, для 5, 7 и 9 букв — по 10. Для победы на поле из 7 букв нужно набрать 200 ★ и найти не меньше 7 разных допустимых слов. На поле из 9 букв — 350 ★ и 9 слов. Для 3 и 5 букв действует показанный порог уровня.")
                section("Путь созвездий", "На карте четыре созвездия и 35 миссий. В первом уроке соберите СОН по подсказке, затем найдите слово самостоятельно и наберите 10 ★. В остальных миссиях решите загадку и найдите нужное число разных слов. Пороги для 3, 5, 7 и 9 букв — 20, 45, 90 и 125 ★ соответственно.")
                section("Очки", "За слово из 2–3 букв начисляется 5 очков, за 4 буквы — 10, за 5 — 20, за 6 — 30, за 7 — 50. За каждую следующую букву после семи начисляется ещё 10 очков. В свободной игре и прежних главах полный набор даёт ещё 5 очков за каждое допустимое слово.")
                section("После победы", "Если остались допустимые слова, можно доиграть партию и получить обычные очки за новые ответы. Когда найдены все слова, бонус полного набора начисляется один раз. Команда «Сдаюсь» раскрывает ответы и отключает ввод; статьи слов доступны из списка.")
            }
            .padding(24)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(AtlasTheme.paper.ignoresSafeArea())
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

struct AtlasHelpView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                NavigationLink {
                    AtlasRulesView()
                } label: {
                    helpRow("Правила", detail: "Как находить слова и проходить главы", symbol: "text.book.closed")
                }
                .accessibilityIdentifier("atlas-help-rules")

                NavigationLink {
                    AtlasProjectView()
                } label: {
                    helpRow("О проекте", detail: "Игра и словарные источники", symbol: "sparkles")
                }
                .accessibilityIdentifier("atlas-help-project")
            }
            .padding(20)
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(AtlasTheme.paper.ignoresSafeArea())
        .navigationTitle("Справка")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(AtlasTheme.paper, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.light, for: .navigationBar)
        .tint(AtlasTheme.ink)
    }

    private func helpRow(_ title: String, detail: String, symbol: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(AtlasTheme.paperSecondary)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.body.weight(.semibold)).foregroundStyle(AtlasTheme.ink)
                Text(detail).font(.subheadline).foregroundStyle(AtlasTheme.paperSecondary)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(AtlasTheme.paperSecondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
        .background(AtlasTheme.paperCard, in: RoundedRectangle(cornerRadius: 16))
        .contentShape(RoundedRectangle(cornerRadius: 16))
    }
}

private struct AtlasProjectView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                section("Атлас слов", "Составляйте слова, проводя пальцем по буквам, открывайте найденные статьи и собирайте созвездия в учебном пути.")
                section("Толковый словарь", "В текущих данных указаны С. И. Ожегов, А. П. Евгеньева и В. И. Даль. Часть слов поступает из отдельного GitHub-словаря без толкований; в описании архива происхождение и лицензия корпуса не указаны.")
            }
            .padding(24)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .background(AtlasTheme.paper.ignoresSafeArea())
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
