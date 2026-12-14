import SwiftUI

struct WonGamesView: View {
    @ObservedObject var progressManager: GameProgressManager
    var onOpen: (UUID) -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var selectedSize = 0

    private var games: [GameSnapshot] {
        progressManager.wonGames
            .filter { selectedSize == 0 || $0.letters.count == selectedSize }
            .sorted { lhs, rhs in
                switch (lhs.archiveDisplaySourceWord, rhs.archiveDisplaySourceWord) {
                case let (left?, right?) where left != right:
                    return left.localizedStandardCompare(right) == .orderedAscending
                case (_?, nil): return true
                case (nil, _?): return false
                default:
                    if lhs.score != rhs.score { return lhs.score > rhs.score }
                    return (lhs.activeGameID?.uuidString ?? "") < (rhs.activeGameID?.uuidString ?? "")
                }
            }
    }

    var body: some View {
        AtlasNightPage(title: "Пройденные партии", backID: "atlas-archive-back") {
            filter
            if progressManager.wonGames.isEmpty {
                emptyMessage("Здесь появятся выигранные партии.", id: "atlas-won-games-empty")
            } else if games.isEmpty {
                emptyMessage("Нет выигранных партий на \(AtlasJourney.letterCountLabel(selectedSize).lowercased()).",
                             id: "atlas-won-games-empty-filter")
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(games, id: \.activeGameID) { game in
                        if let id = game.activeGameID {
                            row(game, id: id)
                            AtlasNightDivider()
                        }
                    }
                }
            }
        }
    }

    private var filter: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 7), count: dynamicTypeSize.isAccessibilitySize ? 3 : 5)
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach([0] + AtlasJourney.chapterCounts, id: \.self) { size in
                let selected = selectedSize == size
                Button { selectedSize = size } label: {
                    Text(size == 0 ? "Все" : "\(size)")
                        .font(.custom("CormorantGaramond-Regular", size: 22, relativeTo: .body))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(AtlasTheme.night.opacity(0.64), in: Capsule())
                        .overlay(Capsule().strokeBorder(selected ? AtlasTheme.gold : AtlasTheme.secondary.opacity(0.62)))
                        .foregroundStyle(selected ? AtlasTheme.gold : AtlasTheme.ivory)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("atlas-archive-size-\(size)")
            }
        }
    }

    private func row(_ game: GameSnapshot, id: UUID) -> some View {
        let length = game.letters.count
        let title = game.archiveDisplaySourceWord?.uppercased()
        let score = game.scorePresentation
        let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 5))
            : AnyLayout(HStackLayout(spacing: 8))
        return Button { onOpen(id) } label: {
            HStack(spacing: 8) {
                layout {
                    if title == nil {
                        Text(String(repeating: "✦", count: length))
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(AtlasTheme.gold)
                            .accessibilityHidden(true)
                    }
                    if let title {
                        Text(title).font(.custom("CormorantGaramond-Regular", size: 21, relativeTo: .body))
                            .fixedSize(horizontal: false, vertical: true)
                            .layoutPriority(1)
                    }
                    if game.isSurrendered || game.hasFoundAllWordsAchievement {
                        Text(game.isSurrendered ? "Ответы раскрыты" : "✦ Все слова")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AtlasTheme.gold)
                            .accessibilityLabel(game.isSurrendered ? "Ответы раскрыты" : "Все слова найдены")
                            .accessibilityIdentifier(game.isSurrendered ? "atlas-archive-revealed" : "atlas-archive-all-words")
                    }
                    if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 0) }
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(score.earnedLabel).font(.subheadline.monospacedDigit())
                        Text(score.victoryProgressLabel)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(AtlasTheme.secondary)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.caption)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 9)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("atlas-won-game-\(id.uuidString)")
        .accessibilityLabel("\(AtlasJourney.letterCountLabel(length)), \(title.map { "\($0), " } ?? "")\(game.isSurrendered ? "Ответы раскрыты, " : (game.hasFoundAllWordsAchievement ? "Все слова найдены, " : ""))\(score.earnedLabel). \(score.maximumLabel). \(score.victoryProgressLabel)")
        .accessibilityHint(game.isSurrendered ? "Открывает раскрытые ответы" : "Открывает сохранённую партию")
    }

    private func emptyMessage(_ text: String, id: String) -> some View {
        Text(text)
            .font(.body)
            .foregroundStyle(AtlasTheme.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier(id)
    }
}
