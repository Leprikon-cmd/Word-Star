import SwiftUI

struct StatsView: View {
    @EnvironmentObject private var stats: StatsManager
    @ObservedObject var progressManager: GameProgressManager = .shared
    var onResumeGame: (GameSnapshot) -> Void = { _ in }
    @State private var selectedBoardSize = 5

    private var registeredFinds: Int {
        stats.foundWords.values.reduce(0, +)
    }

    private var sortedLevels: [String] {
        stats.gameStats.keys.sorted { lhs, rhs in
            if let left = Int(lhs), let right = Int(rhs), left != right { return left < right }
            return lhs.localizedStandardCompare(rhs) == .orderedAscending
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                wonGamesSection
                summarySection
                gamesSection
                journeySection
            }
            .padding(20)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .background(AtlasTheme.paper.ignoresSafeArea())
        .toolbar(.visible, for: .navigationBar)
        .navigationTitle("Мои слова")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(AtlasTheme.paper, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbarColorScheme(.light, for: .navigationBar)
        .tint(AtlasTheme.ink)
    }

    private var selectedWonGames: [GameSnapshot] {
        progressManager.wonGames.filter { $0.letters.count == selectedBoardSize }
    }

    private var solvedWonGames: [GameSnapshot] {
        selectedWonGames.filter { $0.seedWordFound == true && $0.seedWord != nil }
            .sorted { ($0.seedWord ?? "").localizedStandardCompare($1.seedWord ?? "") == .orderedAscending }
    }

    private var unsolvedWonGames: [GameSnapshot] {
        selectedWonGames.filter { $0.seedWordFound != true || $0.seedWord == nil }
            .sorted { $0.score == $1.score ? ($0.activeGameID?.uuidString ?? "") < ($1.activeGameID?.uuidString ?? "") : $0.score > $1.score }
    }

    private var wonGamesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Пройденные партии")
            Picker("Букв в наборе", selection: $selectedBoardSize) {
                ForEach([3, 5, 7, 9], id: \.self) { count in Text("\(count)").tag(count) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("atlas-won-game-filter")

            if selectedWonGames.isEmpty {
                Text("Здесь появятся выигранные партии.")
                    .font(.body).foregroundStyle(AtlasTheme.paperSecondary)
                    .accessibilityIdentifier("atlas-won-games-empty")
            } else {
                ForEach(Dictionary(grouping: solvedWonGames, by: { String(($0.seedWord ?? "").prefix(1)).uppercased() })
                    .keys.sorted(), id: \.self) { initial in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(initial)
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(AtlasTheme.paperSecondary)
                        ForEach(solvedWonGames.filter { String(($0.seedWord ?? "").prefix(1)).uppercased() == initial }, id: \.activeGameID) { game in
                            wonGameRow(game)
                        }
                    }
                }

                if !unsolvedWonGames.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Не разгаданы")
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(AtlasTheme.paperSecondary)
                        ForEach(unsolvedWonGames, id: \.activeGameID) { game in
                            wonGameRow(game)
                        }
                    }
                }
            }
        }
        .atlasPaperCard()
    }

    private func wonGameRow(_ game: GameSnapshot) -> some View {
        let puzzleLength = game.letters.count
        let stars = String(repeating: "★", count: puzzleLength)
        let wordPart = game.seedWordFound == true ? " · \(game.seedWord?.uppercased() ?? "")" : ""
        return Button { onResumeGame(game) } label: {
            HStack(spacing: 8) {
                Text("\(stars)\(wordPart) · \(game.score) из \(game.boardMaximumStars) очков")
                    .font(.body.monospacedDigit())
                    .foregroundStyle(AtlasTheme.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.78)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AtlasTheme.ink.opacity(0.45))
            }
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("atlas-won-game-\(game.activeGameID?.uuidString ?? "missing")")
        .accessibilityLabel("\(stars)\(wordPart) · \(game.score) из \(game.boardMaximumStars) очков")
        .accessibilityHint(game.isSurrendered ? "Открывает сохранённый список слов для чтения" : "Возвращает к этой партии")
    }

    private var summarySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Слова")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 12) {
                metricCard(title: "Уникальных слов", value: stats.foundWords.count)
                metricCard(title: "Зарегистрировано находок", value: registeredFinds)
            }
            NavigationLink {
                FoundWordsView()
            } label: {
                Label("Открыть коллекцию слов", systemImage: "text.book.closed")
                    .font(.body.weight(.medium))
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.bordered)
            .tint(AtlasTheme.ink)
            .accessibilityLabel("Открыть коллекцию найденных слов")
            .accessibilityHint("Показывает слова и определения из выбранных словарей")
            .accessibilityIdentifier("atlas-found-words")
        }
        .atlasPaperCard()
    }

    private var gamesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Игры по уровням")
            if sortedLevels.isEmpty {
                Text("Пока нет зарегистрированных побед.")
                    .font(.body)
                    .foregroundStyle(AtlasTheme.paperSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ForEach(sortedLevels, id: \.self) { level in
                    levelCard(level)
                }
                Text("Текущая логика записывает победы обычного режима. Другие завершения и партии без победы в этой сводке не учитываются.")
                    .font(.footnote)
                    .foregroundStyle(AtlasTheme.paperSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .atlasPaperCard()
    }

    private var journeySection: some View {
        let chapters = AtlasJourney.chapterCounts.filter { stats.journeyGameStats[$0] != nil }
        return VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Путь созвездий")
            if chapters.isEmpty {
                Text("Пока нет зарегистрированных побед в главах.")
                    .font(.body).foregroundStyle(AtlasTheme.paperSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ForEach(chapters, id: \.self) { count in
                    if let record = stats.journeyGameStats[count] {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(AtlasJourney.chapterLabel(count))
                                .font(.custom("CormorantGaramond-Regular", size: 24, relativeTo: .title3).weight(.semibold))
                                .foregroundStyle(AtlasTheme.ink)
                            Text("Побед: \(record.wins)")
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(AtlasTheme.paperSecondary)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(AtlasTheme.paper, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(AtlasTheme.ink.opacity(0.1), lineWidth: 0.7))
                    }
                }
                Text("Победа учитывается один раз при выполнении цели в обычном режиме. Историческая статистика свободной игры хранится отдельно.")
                    .font(.footnote).foregroundStyle(AtlasTheme.paperSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .atlasPaperCard()
    }

    private func levelCard(_ level: String) -> some View {
        let modes = stats.gameStats[level] ?? [:]
        return VStack(alignment: .leading, spacing: 10) {
            Text("Уровень \(level)")
                .font(.custom("CormorantGaramond-Regular", size: 24, relativeTo: .title3).weight(.semibold))
                .foregroundStyle(AtlasTheme.ink)
            ForEach(PostWinMode.allCases, id: \.self) { mode in
                if let result = modes[mode] {
                    HStack(alignment: .firstTextBaseline) {
                        Text(mode.label)
                            .font(.body)
                            .foregroundStyle(AtlasTheme.ink)
                        Spacer(minLength: 12)
                        Text("Учтено игр: \(result.total) · побед: \(result.wins)")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(AtlasTheme.paperSecondary)
                            .multilineTextAlignment(.trailing)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AtlasTheme.paper, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(AtlasTheme.ink.opacity(0.1), lineWidth: 0.7))
    }

    private func metricCard(title: String, value: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(value.formatted())
                .font(.title2.monospacedDigit().weight(.semibold))
                .foregroundStyle(AtlasTheme.ink)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(AtlasTheme.paperSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 88, alignment: .leading)
        .padding(14)
        .background(AtlasTheme.paper, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(AtlasTheme.ink.opacity(0.1), lineWidth: 0.7))
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.custom("CormorantGaramond-Regular", size: 28, relativeTo: .title2))
            .foregroundStyle(AtlasTheme.ink)
            .accessibilityAddTraits(.isHeader)
    }
}

extension PostWinMode {
    var label: String {
        switch self {
        case .normal: return "Обычный"
        case .explorer: return "Исследователь"
        case .challenge: return "Вызов"
        }
    }
}
